# Building on macOS

Tested on Apple Silicon (arm64) with the Xcode command-line tools, CMake, Ninja
and SDL2 from Homebrew:

```sh
brew install cmake ninja sdl2
git clone --recurse-submodules https://github.com/mstan/MarioKartSuperCircuitRecomp.git
cd MarioKartSuperCircuitRecomp
cmake -S gbarecomp -B gbarecomp/build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build gbarecomp/build --target gba_recompile
tools/regen.sh --rom "/path/to/your/mksc.gba"
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DGBARECOMP_BIOS_MATH_IMPLEMENTATION=HLE -DGBARECOMP_DMA_RAM_IMPLEMENTATION=HLE \
  -DGBARECOMP_GENERATED_BIOS_DIR="$PWD/build/hle-bios"
cmake --build build --target MarioKartSuperCircuitRecomp
tools/macos/make_app.sh   # optional: release-macos/MarioKartSuperCircuitRecomp.app
```

You can also run `build/MarioKartSuperCircuitRecomp` directly from the `build`
directory. The runtime uses the HLE BIOS backend. The recomp-ui launcher asks
for the original ROM and BIOS dump on first run and offers the Mods tab.
The .app keeps saves and settings in
`~/Library/Application Support/MarioKartSuperCircuitRecomp`. The packager stages
the title's bundled mods and replaces the previous app after signing succeeds. Set
`ICON=/path/to/AppIcon.icns` when running `make_app.sh` to bundle your own icon
(none is shipped). The ROM-derived `generated/` sources and the bundle are local
build products and are never to be redistributed.
