"""Reliable zip/tpz extractor for PowerShell bootstrap (zero shell quoting issues)."""
import os
import shutil
import sys
import zipfile


def main() -> int:
    if len(sys.argv) < 3:
        print("Usage: unzip_helper.py <zip_path> <dest_dir> [sub_prefix]", file=sys.stderr)
        return 2
    zp = sys.argv[1]
    dst = sys.argv[2]
    prefix = sys.argv[3] if len(sys.argv) >= 4 else ""
    os.makedirs(dst, exist_ok=True)
    count = 0
    with zipfile.ZipFile(zp, "r") as zf:
        for info in zf.infolist():
            name = info.filename.replace("\\", "/")
            if prefix and not name.startswith(prefix):
                continue
            rel = name[len(prefix):] if prefix else name
            if not rel or rel.endswith("/"):
                if rel:
                    os.makedirs(os.path.join(dst, rel), exist_ok=True)
                continue
            target = os.path.join(dst, rel)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with zf.open(info, "r") as src, open(target, "wb") as out:
                shutil.copyfileobj(src, out, length=1024 * 1024)
            count += 1
    print(f"Extracted {count} files from {os.path.basename(zp)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
