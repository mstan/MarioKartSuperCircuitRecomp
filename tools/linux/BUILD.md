# Building the Linux release

The AppImage is made in the engine's release container, from this repository's
pinned engine and launcher. Docker on an x86-64 Linux host (WSL 2 included), a
clean, normal clone, and the original cartridge and BIOS images are needed.

```sh
git clone --recursive https://github.com/mstan/MarioKartSuperCircuitRecomp title
git clone https://github.com/mstan/gbarecomp packager
python3 packager/tools/linux_container.py --title title --work work \
  --rom /path/to/original.gba --bios /path/to/gba_bios.bin -- --jobs 8
```

`work/release` then holds the AppImage, its `.sha256` and a `.tar.gz` of the
same files. The second clone supplies only the packaging tools: the engine
pinned for v0.1.20 is older than they are. Once the pin contains
`tools/linux_container.py`, `title/gbarecomp/tools/linux_container.py` works
without it. The engine's `docs/LINUX_RELEASE.md` describes the checks.

No original cartridge or BIOS image is packaged.
