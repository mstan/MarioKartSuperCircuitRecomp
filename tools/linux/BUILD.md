# Building on Linux

Use this repository's pinned engine and UI, CMake, Ninja, SDL2 and a C++20 compiler. Supply the supported original cartridge and BIOS images.

```sh
python3 gbarecomp/tools/consumer_build.py --project-root . \
  --rom /path/to/original.gba --bios /path/to/gba_bios.bin \
  --build-dir build-linux --profile release --package --version X.Y.Z
```

The shared engine generates native sources in the build tree, checks the release profile, collects dependencies and notices, and stages the portable archive and AppImage using the committed icon. No original cartridge or BIOS image is packaged.
