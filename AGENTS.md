# AGENTS.md: notes for anyone extending or forking PolyBrik

Read this before changing code, whether you are a person or a coding agent. Each point is something that bit me while building this, with where it lives.

## Layout

- `tracker-ce/`: Polyend Tracker CE, vendored as a git subtree. Treat it as upstream.
- `platforms/sdl/`: everything PolyBrik adds (platform layer, key map, display emulator, presenters, pak, tests). New code goes here.
- `platforms/sdl/PATCHES.md`: every change to `tracker-ce/`, one entry per patch number, with the reason.
- `platforms/sdl/INPUT-MAP.md`: the key map as designed; `platforms/sdl/InputMap.cpp` (`kBrickBindings`) is the data.
- `platforms/sdl/knulli/`: the KNULLI port (build, tests, launcher, packaging). See "On the device (KNULLI)".
- **Do not start the app over SSH while EmulationStation is on screen.** Both then drive the display, the screen flickers between them, and the kernel's display driver can deadlock: the app's main thread blocks for good in `FBIOPAN_DISPLAY` on `lock_fb_info`, the PowerVR display worker blocks on `console_lock`, and only a reboot clears it. Seen once, 150 s into a run, when EmulationStation's screensaver started. Audio keeps running. Start test runs through EmulationStation instead: `curl -X POST http://127.0.0.1:1234/launch -d /userdata/roms/ports/PolyBrik.sh` on the device. Its `/restart` endpoint reboots the whole device.
- **Test arguments for a menu launch:** put them in the first line of `extra-args` in the data folder; the launcher uses that line as `POLYBRIK_ARGS` when the variable is unset. Delete the file after the app has started.
- **Soak result (Scarab, `schedutil`, period 512):** one hour of a looping PERC synth pattern, launched through EmulationStation: 1,241,033 blocks, 0 into an empty pipe, max render 4.2 ms, no stall, exit code 0.

## Rules for changing the firmware (`tracker-ce/`)

- Wrap every edit in `#ifdef PLATFORM_SDL` (or put it in an SDL-only file) and log it in `PATCHES.md`. This keeps upstream pulls and cherry-picks merging cleanly. Do not restyle or tidy upstream code you did not need to touch.
- Some upstream files use CRLF line endings. Keep the file's own line endings in the lines you add.
- Apply patch files from the repo root with `git apply --directory=tracker-ce <patch>`. Running `git apply` inside `tracker-ce/` silently applies nothing.
- Never reference anything saved or serialised by index or enum position (lists, entries, bindings). Use stable string ids; indices are only runtime lookups.

## Licenses (read `README.md`, section Licenses)

- The seven factory synth plugins in `tracker-ce/synth/prebuilt/*.psyn` are proprietary. Ship them unmodified; never patch, disassemble or decompile them. Reading the 128-byte header is fine. Builds that contain them must stay free. The synth host that loads them (`tracker-ce/synth/source`) is open source since firmware 1.1.0 and is built from source.
- The Tracker CE license forbids selling the application or a port of it. Keep forks free.
- The 32-bit binary links alsa-lib and glibc statically (LGPL 2.1): keep the full source and build scripts public.

## Building

- **macOS host build:** Apple clang rejects the firmware (`case SR->GAIN_COL:`). Use Homebrew GCC:
  `cmake -S platforms/sdl -B build-host -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_COMPILER=gcc-16 -DCMAKE_CXX_COMPILER=g++-16 && cmake --build build-host -j`
  The linker is Apple ld64, so GNU ld flags need ld64 equivalents (the CMake file has both).
- **32-bit app (the release):** static armhf binary with the Tracker Mini flags (`-DTRACKER_MINI -DPLATFORM_IMX -DFEATURE_SYNTH -DPLATFORM_SDL`, gnu++2a). Toolchain: GCC 10 with a static glibc 2.28 whose minimum kernel is at or below the Brick's Linux 4.9.191 (a glibc configured for a newer kernel, such as the Homebrew crosstool sysroot's 5.10, will not start there; see the comment in `cmake/t32-armhf.cmake`). Every translation unit uses `-fshort-enums` to match the archives; SDL's enum-size assert is skipped with `DOXYGEN_SHOULD_IGNORE_THIS`. `platforms/sdl/t32/deps.sh` builds static SDL 2.30.8 and alsa-lib 1.1.9; `platforms/sdl/cmake/t32-armhf.cmake` is the toolchain file. The toolchain itself is rebuilt from `platforms/sdl/t32/toolchain/` (crosstool-NG config, two macOS host patches, step-by-step notes).
- **Do not change** `AUDIO_BLOCK_SAMPLES` (128). The audio lock is a recursive mutex. `isCoProEmpty()` is paced per frame, not constant.

## Display

- The firmware draws for an FT812 (EVE) chip; `platforms/sdl/eve/` emulates it into an 800 x 480 canvas. The presenters (`io/raw/FbdevDisplayOut` on the device, `io/sdl/SdlDisplayOut` on desktop) scale it and draw the legend strip.
- **Control drawings are cached** in RAM_G slots (one per control) until the control refreshes. Any rule that hides or changes how a control draws (for example the label suppression in `libs/NewDisplay/label.cpp`) must not change while a page is open, or stale drawings stay on screen.
- SDL builds have 80 control slots (`controlsCount`). The image viewer's picture lives above the slot snapshots (`sdlImageViewerJpegAddress`); move it if you add slots.

## Input and the action list

- Physical buttons map to Mini keys in `InputMap.cpp`, with a second column for "L4 held". Each key keeps the meaning it had when pressed (latched until release), which is what lets L4 be released while an Fn key stays held.
- Platform-only actions (paste, screen scale) are pseudo ids handled in `io/sdl/SdlInput.cpp` and never reach the firmware.
- The R4 action list is `tracker-ce/core/interface/core/sdlActionList.{h,cpp}`. To give a page a list: define `SdlActionEntry` tables in the module's `f*.cpp` (see the Pattern page in `patternEditor/fPatternEdit.cpp`), call `sdlActionList.setList(&list)` in the function that binds the page's screen keys, and give every firmware window that rebinds the screen keys its own list (or `nullptr`). Value entries must call the same function the firmware uses for that value, so clamping and redraw stay the firmware's.
- Labels are at most 10 characters; line 2 is fitted by `fitLine2` (short names table, then the 12 px font, then a measured cut).
- Two-button windows answer to B and X through `sdlSetYesNo` (patch 27). The alias ends when either screen key is rebound; call `sdlClearYesNo()` where a window closes without rebinding.
- `interfaceGlobals.invertValForList` decides whether +1 moves up or down a list. PolyBrik sets it false (patch 45); check it when you add a value entry on a list.

## Testing

- Host tests: run the binaries in `build-host/tests/` directly (`actionlist_test`, `input_test`, `legend_test`, `canvas_test`, `eve_test`, `fs_test`, `audio_test`, `png_test`).
- Golden screenshots: `bash platforms/sdl/golden/replay.sh <outdir>` replays every `.keys` script against a fresh card and compares PNGs. The card is `tracker-ce/sd-card` (firmware 1.1.0 shows "SD /System/ content outdated" over every page without it) plus `sdcard/` if that folder exists; `sdcard/` is not in the repository and the stored PNGs were made without one, in the Debian 12 test container. Look at every DIFF before storing a new goldens.
- Useful flags: `--no-window --sim-clock --from-ready` (deterministic, timed from the first settled page), `--keys "200:fn2,900:list"` (Mini ids or `pad.<input>`), `--screenshot`, `--screenshot-strip`, `--device brick|brickpro`.
- zsh trap: `"$at:list"` expands `:l` as a modifier. Write `"${at}:list"`.
- `platforms/sdl/knulli/emu-test.sh` runs the Brick's 32-bit binary under qemu-user in the test container: it picks a synth engine, enters notes, plays, and checks the recorded audio. It is the only test of the synth host and the `.psyn` loader that needs no Brick (the desktop variant has no synths). Under qemu-user a 32-bit `readdir()` on the container's own filesystem returns nothing, so keep the card on `/dev/shm`; on the Brick itself listing works.

## On the device (NextUI)

- Never kill `nextui.elf` over SSH; launch paks from the Tools menu.
- `platforms/sdl/devtests/brick-shot.sh 'KEYS' out.png` runs the app headless from `/tmp` and copies a screenshot back, without touching the screen or the user's SD folder. `BIN=path` runs a local build.
- NextUI passes `DEVICE` (`brick` or `brickpro`); the key map and legend follow it.
- The deploy scripts and `brick-shot.sh` reach the device over SSH at `$BRICK_HOST` (default `brick`, an SSH alias or address of your own).
- The device has no `timeout` command, and busybox `cp` has no `-n` (no-overwrite): test shell code on the device.
- The 64-bit binary needs `LD_LIBRARY_PATH=/usr/trimui/lib:/usr/lib`; the 32-bit binary is static.
- Do not overwrite a pak's binary while it runs (`ps | grep tracker-sdl`).

## On the device (KNULLI)

- Everything KNULLI-specific is in `platforms/sdl/knulli/`: the build and test containers, `package.sh`, and the launcher `port/PolyBrik.sh`. The binary is the T32 build, started with `--device brick-knulli`.
- **Build:** `platforms/sdl/knulli/build.sh` (Debian 11 container, GCC 10 armhf, glibc 2.31 static with a kernel floor of 3.2). Debian 11 has left the live mirrors, so the Dockerfile installs from a fixed snapshot.debian.org date. CMake comes from a pinned Kitware release, because the build needs 3.24 (`LINK_GROUP`).
- **Host tests:** `platforms/sdl/knulli/test.sh` (Debian 12 container). It passes `-include cstring`: the firmware redeclares `memcpy` without `noexcept`, and glibc accepts that only when its own declaration comes first.
- **Audio:** PipeWire owns the sound card, so `hw:0,0` is busy, and a static binary cannot load the PipeWire ALSA plugin. `io/PipeAudioOut` (`--audio-cmd`) streams raw 44100 Hz stereo int16 to `pw-cat` on its standard input. `pw-cat` reads one PipeWire period per callback and blocks until it has it, so the pipe must hold at least one period. The kernel cannot make a pipe smaller than a page (1024 frames), so `PipeAudioOut` keeps the fill limit itself (`--audio-pipe-frames`, period plus two blocks from the launcher). The player's reads pace the render thread.
- **Measured on the device:** period 512 with a 768 frame limit ran 105 seconds with synths and no empty-pipe blocks, on the default `schedutil` governor. Period 256 produced 6 PipeWire errors in 15 seconds. Synth render spikes reached 9.4 ms in a 17 minute session.
- `pw-cat` and `wpctl` need `XDG_RUNTIME_DIR=/var/run`. KNULLI sets it for ports. An SSH session does not.
- **Input:** the pad is the kernel's "TRIMUI Brick Controller". The static SDL 2.30.8 numbers its buttons from `BTN_SOUTH` up, so the raw indices differ from NextUI, and L2 and R2 are buttons, not axes (`kBrickKnulliSources` in `InputMap.cpp`, confirmed by a press test). `--log-input`, or an empty file `log-input` in the data folder, prints every raw event.
- **Power chord:** each `BrickDevice` names its two chord inputs. KNULLI takes Select + Start for screenshots, so `brick-knulli` uses Menu + Start. Menu + Start pressed twice within half a second is KNULLI's kill, which ends in SIGKILL.
- **Display:** the fbdev presenter works unchanged on `/dev/fb0` (1024 x 768, 32 bpp, page flip).
- **Stall watch (T32):** a thread logs `STALL` with the main thread's pc and lr when the main loop does not run for 2 seconds, and audio statistics once a minute. Map the addresses with `nm` on the unstripped `build-knulli/app/tracker-sdl`.
- **Launcher:** data in `/userdata/saves/polybrik`, logs numbered by a run counter (the clock is not reliable), `/var/run/battery-saver/polybrik.pause` while the app runs, no governor change. The device's bash aborts when a trap fires inside a command substitution, so the launcher's main body is a function and the app runs as a background child with `wait`.
- Do not overwrite the port's binary while it runs (`pgrep -x tracker-sdl`).
- `/userdata` is not ext4: `tar` cannot set owners there (use `--no-same-owner`).

## Releases (KNULLI)

- `.github/workflows/build.yml` runs the host tests, the device build and the packaging on every push to `main` or `knulli` and on pull requests. It runs on an arm64 runner because the build container is arm64.
- `.github/workflows/release.yml` makes a GitHub release. Versions are `YYYY.MM.R`, with `R` the release number within that month, from 1. Run it by hand from the Actions tab and it computes the next version and creates the tag; or push a tag of that form and the tag is the version. The host tests run first.
- `VERSION=2026.12.1 platforms/sdl/knulli/package.sh` names the zip after the version and records it in `SOURCE.txt`. Without `VERSION` the zip is named after the commit hash.
- A release also carries the unstripped binary, to decode the addresses in a `STALL` log line with `addr2line -e`.

## Factory content (`platforms/sdl/pak/content/`)

- It travels inside the pak (on KNULLI, inside the `polybrik` folder); `launch.sh` (on KNULLI, `PolyBrik.sh`) applies it once per content version (`content.version`, a hash of names and bytes, stamped as `.factory-content` in the SD folder).
- Folders under `content/Samples/` are app-owned and replaced whole on a new version. Everything else (patches, license files) is copied only where missing, because users save their own patches into the same folders.
- KNULLI legibility: the fbdev output stretches 800x480 to the screen by area averaging (`FbdevDisplayOut`, `--nearest` or the data-folder file `nearest-scale` for the old stretch). The four `Brick *.ptfont` fonts in `platforms/sdl/knulli/fonts/` are built by `make-fonts.sh`; the launcher selects `DEFAULT_FONT` once per data folder through `POLYBRIK_DEFAULT_FONT` (patch 51). The firmware stores the font and theme choice as a list position, so never add, remove or rename a shipped font or theme without accepting that every user's choice moves.
- The README screenshots in `platforms/sdl/knulli/screenshots/` are generated by `make-screenshots.sh` there, from the desktop test build and the Brick binary under qemu. Rerun it after a change to the fonts, the themes or the legend, and do not edit the PNGs.
- The four Catppuccin themes in `platforms/sdl/knulli/themes/` are generated: change the role mapping in `make-catppuccin.py` and run it, do not edit the JSON. In Config, a theme picked from the list is applied with Enter (B on the Brick).
- KNULLI, firmware 1.1.0: `package.sh` builds the content in the card layout 1.1.0 expects. `tracker-ce/sd-card/System` becomes `content/System`, the `.psyn` plugins go to `System/Synths/`, and `pak/content/Patches` goes to `System/Synths/Patches/`. The launcher replaces the plugins, fonts, texts and `version.txt` on every content version, copies patches and themes only where missing, and copies a 1.0.0 user's `Patches/` into the new place once.

## Known traps

- The 64-bit build (`PolyBrik64`, without `PLATFORM_IMX`) keeps only the **left** channel of stereo samples and has no synths.
- Patch 22 (hiding the Fn binding group) was reverted; if you hide a Config group again, adjust `baseMenuGroupCount` in `configMenu.cpp`, or an empty slot can crash the Config page.
- Upstream bug found and fixed under SDL (patch 44): after a Delete unused that deletes nothing, the next Delete also removed unused instruments.
