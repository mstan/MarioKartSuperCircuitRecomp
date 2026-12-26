# Mario Kart: Super Circuit - GBA static recompilation (Linux x86_64 AppImage) v@VERSION@

An optimized native port: the game's ARM7TDMI code is statically recompiled to
native code with the [gbarecomp](https://github.com/mstan/gbarecomp) framework.

## You supply the ROM and BIOS

The game ROM and GBA BIOS are not included. On first run the launcher asks for:

- your legally-obtained **Mario Kart: Super Circuit (USA)** ROM (`.gba`), SHA-1
  `9d327c030c3e2d9007990518594f70c3340ac56f`
- a **GBA BIOS** dump (`gba_bios.bin`, 16 KiB). This game does not start
  without it.

The file picker uses zenity or kdialog (install one if the picker does not
appear), or pass them once on the command line:

    ./MarioKartSuperCircuitRecomp-usa-linux-x64-v@VERSION@.AppImage --rom /path/mario_kart_super_circuit.gba --bios /path/gba_bios.bin

## Running

    chmod +x MarioKartSuperCircuitRecomp-usa-linux-x64-v@VERSION@.AppImage
    ./MarioKartSuperCircuitRecomp-usa-linux-x64-v@VERSION@.AppImage

It needs a system with glibc 2.35 or newer (Ubuntu 22.04, current SteamOS and
others). If the system cannot mount AppImages, add `--appimage-extract-and-run`.
Your settings, saves and mod choices live in
`~/.local/share/MarioKartSuperCircuitRecomp` (override with
`MARIOKARTSUPERCIRCUITRECOMP_HOME`), and are kept when you replace the AppImage
with a newer one.

## Racing wheels

Choose your wheel under **Controller > Input source**. The layouts were tested
with a simulated device, not with every real wheel.

## Enhancement mods

Open **Mods** to enable **Higher Internal Resolution** and select 2x, 3x, 4x,
8x, 16x, 32x or 64x. The mod starts at 4x. Scales above 4x are experimental;
performance and available resolution depend on your GPU. Supported hosts use
resident GPU rendering, with a portable CPU fallback.
Sprites and HUD retain
their original artwork. **60 FPS Track Rendering** is also optional.

In **Display**, choose **16:9** or **Adaptive** to widen single-player races.
Adaptive fits the window or fullscreen display. **Native (3:2)** keeps side
bars on a wide display. **Default (Mods)** retains the Adaptive Widescreen
mod's Fit to screen / 16:9 selection; explicit Display choices take precedence.
The Netplay page has its own view setting for online play.

Fresh profiles use Adaptive Widescreen with Fit to screen. Existing aspect and
mod choices are preserved. `game.toml` seeds the authored frontlit screen model
without development configuration; an existing runtime profile is retained.
Primary and alternate controller bindings can each hold the same action.
Reduce Terrain Camera Shake is optional and preserves airborne camera motion.
