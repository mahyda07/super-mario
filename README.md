# Super Mario Engine

**EL2003 Computer Organization and Assembly Language - Semester Project**


A Super Mario style platformer written in 16-bit x86 assembly (NASM). It runs as a DOS `.COM` program in DOSBox, in VGA mode 13h (320x200, 256 colours), with an off-screen frame buffer, custom keyboard and timer interrupts, 8.8 fixed-point physics, enemies, blocks, power-ups and a full game-state machine.

## Build and run (Fedora)
```
sudo dnf install nasm dosbox-staging git
make                # builds MARIO.COM
dosbox-staging MARIO.COM
```
(Windows: `build.bat`. Manual build: `nasm -f bin src/mario.asm -o MARIO.COM -i src/`.)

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
| Name | GitHub | Part | Module |
|---|---|---|---|
| Mahida | [Mahida Nayyar](https://github.com/mahyda07) | 1 | 2,3,4,5,7,8,13 |
| Tayyba | [Tayyba Fatima](https://github.com/tayybafatima-08) | 2 | 6,9,10,12 |
| Sana | [Sana Irfan](https://github.com/f250594-stack⁠) | 3 | 11,14,15 |
