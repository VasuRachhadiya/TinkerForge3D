# TinkerForge 3D: Relic Restore

**Package ID:** `com.vasurachhadiya.tinkerforge3d`  
**Studio:** `vasurachhadiya`  
**Engine:** Godot 4.8-stable (Standard GDScript, Mobile renderer with Compatibility GLES3 fallback)

A completely separate IP from *Clockwork Breach*: a tactile hybrid-casual **3D mechanical disassembly, restoration, live physics test-run & floating Sky-Workshop island builder** designed to run smoothly from budget 2–3 GB RAM Android phones up to 120 Hz flagships.

## Quick Verification Commands
```powershell
$GODOT = "C:\Projects\GameToolchain\godot\Godot_v4.8-stable_win64_console.exe"
& $GODOT --headless --path . --script tools/verify_levels.gd
& $GODOT --headless --path . --script tools/balance_trainer.gd
& $GODOT --headless --path . --script tests/run_tests.gd
& $GODOT --headless --path . --script tools/stress_bench.gd
```

## Build Android APK / AAB
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/build_android_release.ps1
```

## Key Docs
- [PLAY_STORE_LAUNCH_KIT.md](docs/PLAY_STORE_LAUNCH_KIT.md)
- [Privacy Policy HTML](docs/privacy-policy/index.html)
- [Release Config](config/release_config.json)
