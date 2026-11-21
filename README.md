# Super Mario Engine

A one-level Super Mario game written in **16-bit x86 assembly (NASM)**. It runs as a single `MARIO.COM` program in **DOSBox**, in VGA Mode 13h (320 x 200, 256 colours).

EL2003 Computer Organization and Assembly Language, Semester Project, FAST-NUCES Chiniot-Faisalabad Campus.

## Team

| Student | Roll no. | GitHub | Modules |
| --- | --- | --- | --- |
| Mahida (repo owner) | 25F-0795 | [mahyda07](https://github.com/mahyda07) | 1, 2, 3 |
| (name) | 25F-XXXX | (github handle) | 4, 5 |
| (name) | 25F-XXXX | (github handle) | 6, 7 |

Modules 8 to 15 are divided between the three of us as we reach them (see the status table).

## Quick start

1. Install the tools (see below).
2. Get the code:
   ```
   git clone https://github.com/mahyda07/super-mario.git
   cd super-mario
   ```
3. Build and run:

   | | Windows | Linux / Fedora |
   | --- | --- | --- |
   | Build only | `build.bat` | `./build.sh` |
   | Build and run | `run.bat` | `./build.sh run` |

4. In DOSBox you should see the Mario boot screen. Press any key to return to the DOS prompt.

If the build prints `BUILD OK`, the assembler found zero warnings and zero errors.

## Installing the tools

You need two programs: **NASM** (the assembler, version 2.14 or newer) and **DOSBox** (version 0.74-3 or later).

**Windows**
1. Install NASM from https://www.nasm.us/ and add its folder to your `PATH`.
2. Install DOSBox from https://www.dosbox.com/ and add its folder to your `PATH`.
3. Open a new Command Prompt and check: `nasm -v` and `dosbox -version`.

**Fedora**
```
sudo dnf install nasm dosbox-staging
```

**Ubuntu / Debian**
```
sudo apt install nasm dosbox
```

### Running by hand (without the scripts)

```
nasm -f bin -w+all -w+error src/mario.asm -o MARIO.COM -I src/
dosbox
```
Then, inside DOSBox:
```
mount c /path/to/super-mario
c:
MARIO
```

## Controls

| Key | Action |
| --- | --- |
| Left / Right arrows | Move |
| Space | Jump |
| Left Shift | Run |
| P | Pause |
| Esc | Quit |

(The final key list is confirmed when Module 7 is finished.)

## Module status

| # | Module | File | Owner | Status |
| --- | --- | --- | --- | --- |
| 1 | Program skeleton and build setup | `mario.asm`, `constants.inc`, `macros.inc`, `data.inc`, `text.asm` | Student 1 | done |
| 2 | Video mode and drawing primitives | `video.asm` | Student 1 | not started |
| 3 | Level map and tile drawing | `tiles.asm` | Student 1 | not started |
| 4 | Sprites | `sprites.asm` | Student 2 | not started |
| 5 | Off-screen frame buffer | `framebuf.asm` | Student 2 | not started |
| 6 | Camera and scrolling | `camera.asm` | Student 3 | not started |
| 7 | Keyboard handler | `keyboard.asm` | Student 3 | not started |
| 8 | Timer and game clock | `timer.asm` | to be agreed | not started |
| 9 | Player movement and physics | `hero.asm` | to be agreed | not started |
| 10 | Collision detection | `collide.asm` | to be agreed | not started |
| 11 | Enemies | `enemies.asm` | to be agreed | not started |
| 12 | Blocks, coins, mushroom | `blocks.asm` | to be agreed | not started |
| 13 | Score, health, HUD | `hud.asm` | to be agreed | not started |
| 14 | Game states and screens | `states.asm` | to be agreed | not started |
| 15 | Win, lose, restart, clean exit | `lifecycle.asm` | to be agreed | not started |

## Repository layout

```
src/mario.asm       entry point, the single exit path (Shutdown), module include list
src/constants.inc   every constant of the game (sizes, colours, scan codes, physics)
src/macros.inc      PROC_BEGIN / PROC_END / SAVE / RESTORE / CALLP / TEXT
src/data.inc        all shared variables, grouped by purpose
src/text.asm        text-mode helpers and the boot screen
src/<module>.asm    one file per module (stubs until someone fills them)
docs/               CONVENTIONS.md (code rules) and WORKFLOW.md (Git rules)
assets/             sprite and level source data
build.bat / build.sh / run.bat   build and run scripts
dosbox-mario.conf   DOSBox settings used by the run scripts
```

## How the program is organised

- **One segment.** A `.COM` file lives in one 64 KB segment (CS = DS = ES = SS). Code starts at offset `0100h`, and the stack starts at `FFFEh` and grows downwards.
- **One exit.** Everything leaves through `Shutdown`, which restores the interrupt vectors and the text mode before DOS takes over again.
- **Clean start.** `ClearVariables` zeroes every variable, `InitGameVars` sets the start values, and `SelfTest` proves it (the boot screen shows the result).
- **Procedure rules.** Inputs on the stack, pushed left to right, callee cleans up; every register not returned is preserved. Details in `docs/CONVENTIONS.md`.
- **Frame buffer plan.** Decided in Module 5. *To be written when Module 5 is done.*

## Working on the project (for teammates)

1. Read `docs/CONVENTIONS.md` (code rules) and `docs/WORKFLOW.md` (Git rules).
2. Work on your own module file only. Your file already exists as a stub in `src/`.
3. Make a branch, commit often, open a Pull Request. Mahida reviews and merges.
4. Before opening a PR: `build` prints BUILD OK, and `MARIO.COM` runs in DOSBox and returns to the DOS prompt.
5. Update the status table in this README in the same PR.

```
git switch main && git pull
git switch -c m4-sprites
# ... work, build, test ...
git add src/sprites.asm
git commit -m "Module 4: add sprite bitmaps and DrawSprite"
git push -u origin m4-sprites
```

## Deviations from the manual

- **Position format.** The manual's table says 8.8 for position and velocity. Velocities are 8.8, but positions are 16.8 (a word of whole pixels plus a byte of fraction), because the level is 960 pixels wide and the high byte of an 8.8 value only reaches 255.
- **Multi-file source.** `src/mario.asm` is the entry file and pulls in one file per module with `%include`, so we can work in parallel without Git conflicts. The build output is still the single `MARIO.COM`.

## Limitations

To be filled in as the project grows.

## Bonus tasks

Planned after all 15 modules work. *To be filled in.*

## Screenshots

*To be added: boot screen, test screen, scrolling, enemies, HUD, win and game over.*
