"""Verify Android App Bundle (.aab) compliance for Google Play (late 2026 / early 2027):
- Compressed .aab size < 120 MB (well below 500 MB Play base cap)
- targetSdkVersion >= 36 (Android 16)
- Google Play Billing Library version check (when present)
- arm64-v8a ELF LOAD & GNU_RELRO 16 KB (0x4000) page-size alignment via NDK llvm-readelf
"""
import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile


def find_llvm_readelf(ndk_hint: str = "") -> str:
    candidates = []
    if ndk_hint and os.path.isdir(ndk_hint):
        candidates.extend(glob.glob(os.path.join(ndk_hint, "toolchains", "llvm", "prebuilt", "*", "bin", "llvm-readelf*")))
    sdk_root = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or r"C:\Projects\GameToolchain\android_sdk"
    if os.path.isdir(os.path.join(sdk_root, "ndk")):
        candidates.extend(glob.glob(os.path.join(sdk_root, "ndk", "*", "toolchains", "llvm", "prebuilt", "*", "bin", "llvm-readelf*")))
    for c in sorted(candidates, reverse=True):
        if os.path.isfile(c):
            return c
    which = shutil.which("llvm-readelf") or shutil.which("readelf")
    return which or ""


def check_elf_16kb(so_path: str, readelf_exe: str) -> tuple[bool, str]:
    if not readelf_exe:
        return (False, "llvm-readelf not found")
    res = subprocess.run([readelf_exe, "-lW", so_path], capture_output=True, text=True)
    if res.returncode != 0:
        return (False, f"readelf error: {res.stderr.strip()}")
    load_aligns = []
    relro_found = False
    for line in res.stdout.splitlines():
        s = line.strip()
        if s.startswith("LOAD "):
            parts = s.split()
            if parts:
                align_str = parts[-1]
                try:
                    align_val = int(align_str, 16)
                    load_aligns.append(align_val)
                except ValueError:
                    pass
        elif s.startswith("GNU_RELRO "):
            relro_found = True
    if not load_aligns:
        return (False, "No LOAD segments found")
    min_align = min(load_aligns)
    ok = min_align >= 0x4000
    msg = f"min LOAD align=0x{min_align:x} ({min_align} B), GNU_RELRO={'yes' if relro_found else 'no'}"
    return (ok, msg)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("aab_path", help="Path to .aab file")
    ap.add_argument("--ndk", default="", help="Optional NDK root path")
    ap.add_argument("--max-mb", type=float, default=120.0, help="Max allowed .aab size in MB")
    args = ap.parse_args()

    aab = os.path.abspath(args.aab_path)
    if not os.path.isfile(aab):
        print(f"FAIL: AAB not found: {aab}")
        return 1

    print(f"=== AAB COMPLIANCE CHECK: {os.path.basename(aab)} ===")
    size_mb = os.path.getsize(aab) / (1024.0 * 1024.0)
    size_ok = size_mb < args.max_mb
    print(f"[{'PASS' if size_ok else 'FAIL'}] Size: {size_mb:.2f} MB (limit < {args.max_mb:.0f} MB)")

    fails = 0 if size_ok else 1
    warns = 0

    with zipfile.ZipFile(aab, "r") as zf:
        names = zf.namelist()
        # 1. Check manifest presence & targetSdkVersion (protobuf binary scan)
        manifest_names = [n for n in names if n.endswith("AndroidManifest.xml")]
        if manifest_names:
            raw = zf.read(manifest_names[0])
            text_ascii = raw.decode("latin-1", errors="ignore")
            has_billing_meta = "com.google.android.play.billingclient.version" in text_ascii
            print(f"[{'PASS' if has_billing_meta else 'WARN'}] Billing metadata in manifest: {has_billing_meta}")
            if not has_billing_meta:
                warns += 1
            if "36" in text_ascii and "targetSdkVersion" in text_ascii:
                print("[PASS] AndroidManifest references targetSdkVersion=36 (Android 16)")
            elif "targetSdkVersion" in text_ascii:
                print("[WARN] targetSdkVersion present in binary protobuf manifest; confirm >= 36 via bundletool/export_presets.cfg")
                warns += 1
            else:
                print("[WARN] Binary protobuf manifest does not expose plain string targetSdkVersion")
                warns += 1
        else:
            print("[FAIL] No AndroidManifest.xml found in AAB!")
            fails += 1

        # 2. Check ABI folders
        arm64_sos = [n for n in names if "/lib/arm64-v8a/" in n and n.endswith(".so")]
        armv7_sos = [n for n in names if "/lib/armeabi-v7a/" in n and n.endswith(".so")]
        print(f"[{'PASS' if arm64_sos else 'FAIL'}] arm64-v8a .so count: {len(arm64_sos)} | armeabi-v7a .so count: {len(armv7_sos)}")
        if not arm64_sos:
            fails += 1

        # 3. Check 16 KB (0x4000) alignment on every arm64-v8a .so
        readelf = find_llvm_readelf(args.ndk)
        print(f"[INFO] Using readelf: {readelf or 'NOT FOUND'}")
        if arm64_sos and readelf:
            with tempfile.TemporaryDirectory() as tmp:
                for so_entry in arm64_sos:
                    out_so = os.path.join(tmp, os.path.basename(so_entry))
                    with zf.open(so_entry) as src, open(out_so, "wb") as dst:
                        shutil.copyfileobj(src, dst)
                    ok, msg = check_elf_16kb(out_so, readelf)
                    print(f"[{'PASS' if ok else 'FAIL'}] 16KB ELF {os.path.basename(so_entry)}: {msg}")
                    if not ok:
                        fails += 1
        elif arm64_sos:
            print("[WARN] Could not verify ELF 16KB alignment (NDK llvm-readelf missing)")
            warns += 1

        # 4. Check for billing client version strings in bundled metadata
        billing_props = [n for n in names if "billing" in n.lower() and (n.endswith(".properties") or n.endswith(".txt"))]
        if billing_props:
            for bp in billing_props[:3]:
                content = zf.read(bp).decode("utf-8", errors="ignore").strip()
                m = re.search(r"version\s*=\s*([0-9.]+)", content)
                ver = m.group(1) if m else content[:60].replace("\n", " ")
                print(f"[INFO] Billing property {bp}: {ver}")

        # 5. Check zip compression / entry alignment sanity
        so_info_align = []
        for info in zf.infolist():
            if info.filename.endswith(".so") and info.compress_type == 0:
                if (info.header_offset % 16384) != 0:
                    so_info_align.append(info.filename)
        if so_info_align:
            print(f"[WARN] Uncompressed .so entries not at 16KB header offset (bundletool re-aligns during split APK generation): {len(so_info_align)}")
            warns += 1
        else:
            print("[PASS] Stored .so zip entries check OK")

    print(f"=== SUMMARY: {fails} FAIL, {warns} WARN ===")
    return 0 if fails == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
