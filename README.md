# TheMathGame

A desktop math game for 1st graders, written in [Blood](https://github.com/anomalyco/blood)
using the native `pkg/ui` toolkit (a real GPU window on Linux/X11 through wgpu-Vulkan).

Bricks fall from the top of the window and stack into a wall. Every wall column is one
arithmetic problem, read top to bottom as bricks: the digits of `a`, the operator (`+` or
`−`), the digits of `b`, `=`, and a `?` answer brick. Click the `?` brick, type the answer,
and press Enter:

- **wrong answer** → the answer brick turns **red** (Backspace and type again to retry);
- **right answer** → the **whole brick column breaks apart** and falls away;
- solve every column → **Level Complete!** and the next wall drops in.

## Sounds

Sound effects live in `assets/audio/` and play on these events:

| Sound file | In-game event |
|---|---|
| `right_answear.mp3` | the player enters the right answer |
| `wrong_answear.mp3` | the player enters an incorrect answer |
| `break.wav` | the bricks of a solved column collapse — and once when a level's wall drops into place at the start |
| `level_win.mp3` | the player wins the level — and when the pause is entered (`Esc` / Pause button) |

Playback uses PipeWire's `pw-play`: each event fires a tiny
`/bin/sh -c 'pw-play "$1" … &'` that returns immediately, so the game never blocks and the
short-lived player is reaped by init when it finishes (no zombies). If `pw-play` is not
installed the game simply stays silent. The game raises booleans on `Game`
(`sfx_right`, `sfx_wrong`, `sfx_break`, `sfx_win`) and the main loop drains them into player
processes after each input/timer step.

## Install

The game is a single native binary plus the `assets/` and `levels/` folders next to it.

Requirements (Linux x86-64):

- [Blood](https://github.com/anomalyco/blood) 0.0.28 (pre-alpha) — install the toolchain
  with the official installer and put it on your `PATH`:

  ```sh
  curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh | sh
  export PATH="$HOME/.blood/bin:$PATH"
  ```

- Clang 19+ and a Vulkan driver (the software `lavapipe` driver is enough);
- the native UI build prerequisites: development headers for Wayland, xkbcommon, FreeType,
  HarfBuzz, Fontconfig and xcb-randr, plus wgpu-native v29:
  `include/webgpu/{webgpu.h,wgpu.h}` in `/usr/local/include/webgpu/` and
  `libwgpu_native.so` in `/usr/local/lib/`:

  ```sh
  sudo apt-get install -y clang libwayland-dev libxkbcommon-dev libfreetype-dev \
      libharfbuzz-dev libfontconfig-dev libxcb-randr0-dev
  curl -LO https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip
  unzip -d /tmp/wgpu-n29 wgpu-linux-x86_64-release.zip 'include/*' 'lib/libwgpu_native.so'
  sudo install -d /usr/local/include/webgpu
  sudo install -m 644 /tmp/wgpu-n29/include/webgpu/webgpu.h /tmp/wgpu-n29/include/webgpu/wgpu.h /usr/local/include/webgpu/
  sudo install -m 755 /tmp/wgpu-n29/lib/libwgpu_native.so /usr/local/lib/
  sudo ldconfig
  ```

- PipeWire (`pw-play`) for sound — optional; without it the game stays silent.

Build and install:

```sh
git clone https://github.com/bearnik/mathgame.git
cd mathgame
blood build -o themathgame
mkdir -p ~/.local/share/mathgame ~/.local/bin
install -m 755 themathgame ~/.local/share/mathgame/
cp -r assets levels ~/.local/share/mathgame/
ln -sf ~/.local/share/mathgame/themathgame ~/.local/bin/themathgame
```

Make sure `~/.local/bin` is on your `PATH`, then start the game from anywhere with:

```sh
themathgame
```

The game keeps `assets/` and `levels/` next to the executable, so the `~/.local/bin`
symlink works from any directory. To uninstall, remove `~/.local/share/mathgame` and the
`~/.local/bin/themathgame` symlink.

### Ubuntu / Debian package

A `.deb` is built from the checkout (Ubuntu 24.04 or newer, amd64 — the binary needs
glibc ≥ 2.38):

```sh
packaging/build_deb.sh
sudo apt install ./dist/themathgame_0.1.0_amd64.deb
```

The package installs the game under `/usr/lib/themathgame` (binary, assets and levels), a
`themathgame` launcher in `/usr/bin`, the bundled wgpu-native runtime in `/usr/local/lib`,
a desktop entry and an icon (TheMathGame shows up in the application menu). `apt` pulls the
shared-library dependencies (`libwayland-client0`, `libxkbcommon0`, `libxcb1`,
`libxcb-randr0`, `libharfbuzz0b`, `libfontconfig1`, `libfreetype6`, `libvulkan1`,
`libc6` >= 2.38) and recommends `pipewire-bin` for sound and `mesa-vulkan-drivers` for the
software Vulkan driver.

In the packaged copy `/usr/lib/themathgame` is root-owned, so the level files there are
read-only: levels 1–7 are playable and later levels are generated at runtime but not saved.
To customize levels, copy the folder somewhere you own and play from there:
`cp -r /usr/lib/themathgame ~/mathgame && ~/mathgame/themathgame`.

## Play

```sh
./themathgame
```

Start the game from the folder that holds the binary together with `assets/` and `levels/`
(or install it as described in [Install](#install)).

| Input | Action |
|---|---|
| click a `?` brick | select that answer brick (white outline) |
| `0`–`9` | type the answer (up to two digits; a leading `0` is replaced by the next digit) |
| `Backspace` | delete the last digit (also clears a red brick) |
| `Enter` | check the answer; while paused it resumes the game |
| `Esc` / **Pause** button | pause: a box offers **Continue** and **Give up** (quits the game) |

## Levels: `levels/level_N.json`

Math problems live in a JSON file per level, generated by the game or edited by hand.
The format is deliberately small:

```json
{
  "level": 1,
  "problems": [
    { "a": 4,  "op": "+", "b": 5 },
    { "a": 10, "op": "-", "b": 4 },
    { "a": 1,  "op": "+", "b": 0 }
  ]
}
```

Rules the game checks when it loads a level (a bad file shows an on-screen error naming
the offending `problems[i]` entry, and you can fix it and restart):

- `1` to `10` problems — each one becomes a wall column, colored with one of the five
  Number Blocks color sets (orange, yellow, green, blue, pink).
- `a` and `b` are numbers from `0` to `20` (two-digit numbers are drawn as two digit bricks).
- `op` is `"+"` or `"-"`.
- For `"+"` the sum must be at most `20`; for `"-"` `b` must not be larger than `a`.
- Missing keys are refused; the answers are computed by the game from `a`, `op` and `b`,
  so there is nothing else to keep in sync.
- The level number comes from the **file name** (`level_3.json` is Level 3); the `"level"`
  field is written for readability and ignored on load.

Level flow:

1. On startup the game loads `levels/level_1.json`. If that file does not exist it
   generates a level and saves it there.
2. When every column is solved, the **Level Complete!** card shows for a moment, then the
   game looks for `levels/level_<N+1>.json`.
   - If the file exists, it is played **as you wrote it** — so you can prepare or edit
     upcoming levels in advance.
   - If it does not exist, a fresh level is generated (3 problems at Level 1, growing by
     one per level up to 6, all distinct) and saved as the new file for you to edit later.
3. Delete a level file to have the game generate a new random one for that level number.

## Project layout

| File | Contents |
|---|---|
| `main.blood` | entry point, window/event loop, asset and level loading, next-level handoff |
| `game.blood` | game state and rules: columns, selection, typing, submit, falling and breaking animation, layout geometry |
| `level.blood` | JSON level shapes, validation with friendly errors, deterministic level generator, level file I/O |
| `view.blood` | `draw_game` (HUD, wall, ground, pause box, banner, error screen) and the `on` message handler |
| `assets.blood` | loads and uploads the PNG tiles for the renderer |
| `level_tests.blood`, `game_tests.blood` | 31 unit tests for parsing, validation, generation, input rules, animation math, layout and sound events |
| `packaging/` | Ubuntu/Debian packaging: `build_deb.sh`, desktop entry, copyright and maintainer scripts |

## Build and test

The game targets Blood 0.0.28 (`blood --version`). With the prerequisites from
[Install](#install) in place, run these in the project folder:

```sh
blood check          # type-check
blood test           # 31 tests
blood lint           # 0 findings
blood build -o themathgame   # release binary -> ./themathgame
```

## Assets

Taken from the asset zips supplied with the project:

- **Number_Blocks_01.zip** → `assets/tiles/set1_0.png` … `set5_9.png` — the 128×128 digit
  tiles of the five Number Blocks color sets (orange, yellow, green, blue, pink), used for
  all given-number bricks.
- **winter ground.zip** → `assets/ground/` — six 128×128 snowy ground tiles tiled along
  the bottom as the floor the wall stands on (`ground1-3.png`, `groundice1-3.png`).
- **Kenney_topdownTanks.zip** — not used.
- **audio/** → `assets/audio/{right_answear.mp3, wrong_answear.mp3, break.wav,
  level_win.mp3}` — the sound effects listed under [Sounds](#sounds).

The operator and answer bricks (`+ − = ?`) are drawn with ui primitives in the same face
and ink colors as each Number Blocks set, because the asset zip only contains digits.
Digested source sizes used: 128×128 tiles (`Number_Blocks_01_Set_<n>_128x128_<d>.png`).

## Notes

- Blood is pre-alpha: no back-compat before 1.0. This game targets Blood 0.0.28.
- Window size is fixed at 1160×840 (minimum size enforced); the layout is tuned for it.
- `std.perf.now_ns()` drives the animation clock, so motion stops while paused and catches
  up in clamped steps (max 100 ms) after a stall.
