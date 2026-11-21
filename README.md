# Super Mario Engine

EL2003 Computer Organization and Assembly Language, Semester Project, FAST-NUCES Chiniot-Faisalabad.
A one-level Super Mario game written in **16-bit x86 assembly (NASM)**, running as a `.COM` program in **DOSBox**.

## Team

| Student | Roll no. | GitHub | Modules |
| --- | --- | --- | --- |
| Mahida | 25F-0795 | [mahyda07](https://github.com/mahyda07) | 1, 2, 3 |
| (teammate) | | | 4, 5, 6 ... |
| (teammate) | | | |
| (teammate) | | | |

## Build and run

You need [NASM](https://www.nasm.us/) and [DOSBox](https://www.dosbox.com/).

| | Windows | Linux / Fedora |
| --- | --- | --- |
| Build | `build.bat` | `./build.sh` |
| Build and run | `run.bat` | `./build.sh run` |

Manual run: start DOSBox, `mount c <this folder>`, `c:`, `MARIO`.
The build uses `-w+all -w+error`, so any assembler warning stops the build.

## Module status

| # | Module | File | Status |
| --- | --- | --- | --- |
| 1 | Program skeleton and build setup | `main.asm`, `constants.inc`, `macros.inc`, `data.inc`, `text.asm` | done |
| 2 | Video mode and drawing primitives | `video.asm` | not started |
| 3 | Level map and tile drawing | `tiles.asm` | not started |
| 4 | Sprites | `sprites.asm` | not started |
| 5 | Off-screen frame buffer | `framebuf.asm` | not started |
| 6 | Camera and scrolling | `camera.asm` | not started |
| 7 | Keyboard handler | `keyboard.asm` | not started |
| 8 | Timer and game clock | `timer.asm` | not started |
| 9 | Player movement and physics | `hero.asm` | not started |
| 10 | Collision detection | `collide.asm` | not started |
| 11 | Enemies | `enemies.asm` | not started |
| 12 | Blocks, coins, mushroom | `blocks.asm` | not started |
| 13 | Score, health, HUD | `hud.asm` | not started |
| 14 | Game states and screens | `states.asm` | not started |
| 15 | Win, lose, restart, clean exit | `lifecycle.asm` | not started |

## Repository layout

```
src/main.asm        entry point, the single exit path (Shutdown), module include list
src/constants.inc   every constant of the game (sizes, colours, scan codes, physics)
src/macros.inc      PROC_BEGIN / PROC_END / SAVE / RESTORE / CALLP / TEXT
src/data.inc        all shared variables, grouped by purpose
src/text.asm        text-mode helpers and the boot screen
src/<module>.asm    one file per module (stubs until someone fills them)
docs/               CONVENTIONS.md (code rules) and WORKFLOW.md (Git rules)
assets/             sprite and level source data
```

## How the program is organised

- **One segment.** A `.COM` file lives in one 64 KB segment (CS = DS = ES = SS). Code starts at `0100h`, the stack starts at `FFFEh` and grows down.
- **One exit.** Everything leaves through `Shutdown`, which restores the interrupt vectors and the text mode before DOS takes over again.
- **Clean start.** `ClearVariables` zeroes every variable, `InitGameVars` sets the start values, `SelfTest` proves it (the boot screen shows the result).
- **Frame buffer plan.** Decided in Module 5 (shrink the program block with INT 21h AH=4Ah, allocate 4000 paragraphs with AH=48h). *To be written when Module 5 is done.*

## Bonus tasks

Planned after all 15 modules work. *To be filled in.*
