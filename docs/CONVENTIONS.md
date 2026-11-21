# Code conventions

Short rules so that 15 modules written by different people behave like one program.

## Procedures

1. **Comment block above every procedure**: name, purpose, inputs, outputs, registers changed. Copy the one from `text.asm`.
2. **Inputs go on the stack**, pushed left to right. The procedure removes them itself (`PROC_END n`). Use `CALLP Name, arg1, arg2` to push and call in one line.
3. **Return values go in AX** (or DX:AX for 32-bit).
4. **Preserve every register you do not return.** Use `SAVE ax, bx` at the start and `RESTORE ax, bx` (same list) before returning. The caller can then keep values in registers across any call.
5. **DF is always 0.** `start` runs `cld`. If you ever use `std`, run `cld` before you return.
6. **Never call `int 21h / AH=4Ch` yourself.** Use `jmp Shutdown`.

Inside a procedure, name the stack slots with local equates, for example `.col equ 10`, then write `[bp + .col]`.
The last pushed argument is `[bp+4]`, the one before it `[bp+6]`, and so on.

## Naming

| Thing | Style | Example |
| --- | --- | --- |
| Procedure | `PascalCase` verb | `DrawTile`, `GetTile` |
| Local label | `.lowercase` | `.next_row` |
| Constant | `UPPER_CASE` | `TILE_SIZE` |
| Variable | `group_name` | `hero_vx`, `score_lo` |
| Text string | `s_name` | `s_title` |

No bare numbers in code. Add a named constant to `constants.inc`.

## Fixed point

Velocities and accelerations are **8.8** signed words (high byte = whole pixels, low byte = 1/256 pixel).

Positions cannot be 8.8: the level is 960 pixels wide and a high byte only reaches 255. Positions are **16.8**: a word of whole pixels plus a byte of fraction (`hero_x` and `hero_x_sub`). To move by an 8.8 velocity:

```
mov  ax, [hero_vx]      ; AX = velocity (8.8, signed)
add  [hero_x_sub], al   ; add the fraction part, carry if it overflows
mov  al, ah
cbw                     ; AX = whole pixels, sign extended
adc  [hero_x], ax       ; add whole pixels + the carry
```

The score is 32-bit: `score_lo` and `score_hi`, added with `add` then `adc`. Registers stay 16-bit (the file says `cpu 186`).

## Files and variables

- One module, one file. Edit your own file.
- Shared variables go in `data.inc`, under the right group. A variable only your module uses stays inside your file, in `section .bss`.
- Shared files (`constants.inc`, `macros.inc`, `data.inc`, `main.asm`) change through a small PR of their own, announced to the team.
- The program image (code + data + variables) must stay below `FA00h`, so it never runs into the stack. Check the size in the build output, and the end of `.bss` in a map file (`[map symbols file.txt]` at the top of `main.asm`, temporary).
