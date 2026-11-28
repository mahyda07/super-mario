# Super Mario Engine

**EL2003 Computer Organization and Assembly Language - Semester Project**


A Super Mario style platformer written in 16-bit x86 assembly (NASM). It runs as a DOS `.COM` program in DOSBox, in VGA mode 13h (320x200, 256 colours), with an off-screen frame buffer, custom keyboard and timer interrupts, 8.8 fixed-point physics, enemies, blocks, power-ups and a full game-state machine.

## Build and run (Fedora)
```
sudo dnf install nasm dosbox-staging git
make                # builds MARIO.COM
dosbox-staging MARIO.COM
```

### Windows and DOSBox
From the repository root:
```bat
build.bat
```

Or build the binary directly:
```bat
nasm -f bin src\mario.asm -o MARIO.COM -i src\
```

In DOSBox, mount the repository and run it:
```text
mount c d:\super-mario
c:
cd \super-mario
build.bat
mario.com
```
Adjust the `mount c` host path if the repository is located somewhere else. The generated executable is `MARIO.COM`; it uses 16-bit real mode and VGA mode 13h.

For a manual build outside DOSBox:
```bat
nasm -f bin src\mario.asm -o MARIO.COM -i src\
```

## Controls
| Key | Action |
|---|---|
| Left / Right | Walk |
| Left Shift | Run |
| Space | Jump (hold for higher jump) |
| P | Pause |
| Enter | Select / continue |
| Esc | Quit |
| U / C / T | Debug: Small-Super / coins 99 / time 5 s |

Debug keys are the only non-gameplay keys listed in this section.

## Memory layout
The `.COM` program runs in one 64 KB memory block. At startup, DOS call `INT 21h AH=4Ah` shrinks the program block to `64 KB` (1000h paragraphs). The game then calls `INT 21h AH=48h` to reserve a separate `64,000-byte` block: `4000h` paragraphs, or `320 x 200` bytes. DOS returns the segment in `fb_seg`.

Drawing is performed off-screen into this allocated frame-buffer segment, and the whole buffer is copied to VGA segment `A000h` with mode 13h graphics enabled. This is not an in-place video-memory drawing area; `A000h` is the 320x200 screen destination while `fb_seg` is the off-screen frame buffer.

## Game states
The game-state machine is:

| State | Description |
|---|---|
| Title | Displays the title/credits screen; Enter starts a new game. |
| Playing | Runs physics, enemies, blocks, coins, mushroom, camera, HUD, and normal controls. |
| Paused | Stops gameplay and waits for P or Enter to resume. |
| Dying | Plays Mario's death sequence before losing a life or ending the game. |
| Life lost | Brief life-lost screen, then resets the level and returns to Playing. |
| Win | Slides Mario down the flag pole and shows the level-complete screen. |
| Level done | Briefly advances through the level-completion sequence. |
| Game over | Shows the game-over screen and waits for Enter to restart or Esc to quit. |
| Exit | Restores DOS/interrupt state and terminates the program. |

Debug keys: `U` toggles Small/Super form, `C` sets the coin counter to 99, and `T` sets the remaining time to 5 seconds.

## Deviations, bonus features, and limitations
### Deviations from the manual
- Gameplay timing is driven by a custom timer interrupt at approximately 30 Hz rather than directly by the BIOS timer tick.
- The frame limit/level clock is 300 seconds.
- The game uses VGA mode 13h (320x200 with 256 colours) and fixed 16x16 tile/sprite units.

### Bonus features
- Hi-score data is saved to/loaded from `HISCORE.DAT`.
- Coins, 100-coin extra-life handling, score pop-ups, and an animated HUD are included.
- The stomp chain awards increasing scores and an extra life after later consecutive stomps.
- Super form, mushrooms, shells, power-up effects, pausing, win/death sequences, and PC-speaker sound effects are included.

### Known limitations
- The executable is intended for DOS/DOSBox and 16-bit x86 real mode; it is not a native Windows/Linux executable.
- The supplied level is one fixed 60x12 world with a fixed camera range.
- The project does not support gamepad input or dynamically loaded level files.
- The frame-buffer allocation requires enough DOS conventional memory; the game reports an error and exits if allocation fails.

## Project structure
The program is one build, split into three parts. Each teammate owns one file.

| File | Contents | Owner |
|---|---|---|
| `src/mario.asm` | Entry point, frame loop, `%include`s | shared |
| `src/config.asm` | Player name, titles, palette colours | shared |
| `src/constants.asm` | Module 1: constants, macros, physics values | shared |
| `src/part1_engine_graphics.asm` | Video, palette, tiles, sprites, frame buffer, keyboard/timer interrupts, score/font/HUD | Member 1 |
| `src/part2_hero_world.asm` | Hero physics, collision, camera, blocks, coins, mushroom, score pop-ups | Member 2 |
| `src/part3_enemies_gameflow.asm` | Enemies and shells, game states, screens, death/win/restart, sound, hi-score | Member 3 |

`STUDY_GUIDE.md` lists every function with a one-line purpose.


## What You Need To Do

Clone this repository.

Extract mario-project.zip and copy only your assigned .asm file into the repository's src/ folder.

Push your file to GitHub using your own account.

Whenever you update your file, commit and push your changes.

Make at least 4–5 meaningful commits documenting your actual contributions.

Important: Do not edit another member's file or the shared files without discussing it with the group.


## Team workflow
1. `git pull` before you start working.
2. Edit **only your own part file**.
3. Commit with a clear message, then push:
   ```
   git add src/<your_file>.asm
   git commit -m "Short description of what you changed"
   git push
   ```
4. Shared files (`mario.asm`, `config.asm`, `constants.asm`) are changed only after telling the group.
5. Make sure `make` still builds before you push.

## Team
| Name | Roll number | GitHub | Part | Modules built |
|---|---|---|---|---|
| Mahida Nayyar | `[ROLL NUMBER]` | [mahyda07](https://github.com/mahyda07) | 1 | 2, 3, 4, 5, 7, 8, 13 |
| Tayyba Fatima | `[ROLL NUMBER]` | [tayybafatima-08](https://github.com/tayybafatima-08) | 2 | 6, 9, 10, 12 |
| Sana Irfan | `[ROLL NUMBER]` | [Sana Irfan](https://github.com/f250594-stack⁠) | 3 | 11, 14, 15 |
