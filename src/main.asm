;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;  main.asm   -   SUPER MARIO ENGINE   (EL2003 COAL Semester Project)
;;
;;  Module 1: program skeleton and build setup.
;;
;;  This file is the spine of the project. It contains:
;;    1. the .COM header (ORG 100h)
;;    2. the entry point  (start)
;;    3. the ONE exit path (Shutdown)
;;    4. start-up helpers (ClearVariables, InitGameVars, SelfTest)
;;    5. the list of module files that make up the game (%include lines)
;;
;;  Build : see build.bat / build.sh        Output : MARIO.COM
;;
;;  Memory layout of a .COM program (one 64 KB segment, CS=DS=ES=SS):
;;      0000h  PSP (256 bytes, made by DOS)
;;      0100h  our code, then .data, then .bss   (this file's start)
;;       ...   free space
;;      FFFEh  top of the stack (SP starts here and grows DOWNWARDS)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

cpu 186                     ; allow 186 instructions (shl ax,6 / push imm) but
                            ; NO 32-bit registers: 32-bit maths must use ADD/ADC
bits 16                     ; 16-bit real mode code
org 100h                    ; a .COM file is loaded at offset 100h

%include "constants.inc"
%include "macros.inc"

section .text

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; start : DOS jumps here. CS = DS = ES = SS already point at our segment.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
start:
    mov  bx, sp             ; remember the entry SP in BX for a moment ...
    cld                     ; DF = 0: string instructions (STOS, MOVS) go UP.
                            ; Every module may assume DF = 0 forever.
    call ClearVariables     ; no variable may start with garbage
    mov  [boot_sp], bx      ; ... and store it AFTER the clean-up (the clean-up
                            ; would have wiped it). The boot screen shows it.
    call InitGameVars       ; give the variables their start values
    CALLP SetVideoMode, MODE_TEXT   ; known screen: 80x25 colour text
    call ShowBootScreen     ; Module 1 splash (text.asm)
    call WaitKey            ; wait for any key
    jmp  Shutdown           ; leave. Later modules replace the three lines
                            ; above with the game loop / state machine.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Shutdown : THE ONLY WAY OUT of the program. Every exit (menu, Esc, error)
;;            must "jmp Shutdown". Never call INT 21h / AH=4Ch anywhere else.
;;            This guarantees the keyboard and timer vectors are restored,
;;            so DOSBox never hangs and the DOS prompt keeps working.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
Shutdown:
    call RestoreVectors             ; 1. give interrupts back to DOS
    CALLP SetVideoMode, MODE_TEXT   ; 2. back to the normal text screen
    mov  ah, DOS_EXIT               ; 3. DOS service 4Ch: terminate program
    xor  al, al                     ;    return code 0 = "no error"
    int  INT_DOS                    ; never returns

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : ClearVariables
;; Purpose : set the whole .bss area (all variables) to zero
;; Inputs  : none
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
ClearVariables:
    SAVE ax, cx, di, es
    push ds
    pop  es                 ; ES = DS, because STOSB writes to ES:DI
    mov  di, bss_start      ; first byte of the variable area
    mov  cx, bss_end
    sub  cx, di             ; CX = size of the variable area in bytes
    xor  al, al             ; value to store: 0
    rep  stosb              ; block fill (see Module 3/5 for the same idea)
    RESTORE ax, cx, di, es
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : InitGameVars
;; Purpose : the "new game" values of Sections 5.1 and 5.8
;;           (Module 15 grows this into NewGame / ResetLevel)
;; Inputs  : none
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
InitGameVars:
    mov  byte [game_state], STATE_TITLE
    mov  byte [lives], START_LIVES
    mov  word [time_left], LEVEL_TIME
    mov  byte [hero_hp], HP_SMALL
    mov  byte [hero_form], FORM_SMALL
    mov  byte [hero_face], FACE_RIGHT
    mov  word [hero_x], MARIO_START_X
    mov  word [hero_y], (STAND_ROW * TILE_SIZE) + TILE_SIZE - SMALL_H
                            ; top edge = feet row bottom - sprite height
                            ; (the "keep the feet fixed" rule of Section 5.1)
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : SelfTest
;; Purpose : check that start-up left every key variable in its expected
;;           state. Catches a broken ClearVariables / layout early.
;; Inputs  : none
;; Outputs : AX = number of failed checks (0 = everything fine)
;; Changes : AX, flags
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
SelfTest:
    SAVE bx, cx, di, es
    xor  bx, bx             ; BX = failure counter
    EXPECT_BYTE game_state, STATE_TITLE
    EXPECT_BYTE lives, START_LIVES
    EXPECT_BYTE hero_hp, HP_SMALL
    EXPECT_BYTE coins, 0
    EXPECT_WORD time_left, LEVEL_TIME
    EXPECT_WORD hero_x, MARIO_START_X
    EXPECT_WORD camera_x, 0
    EXPECT_WORD score_lo, 0
    EXPECT_WORD score_hi, 0
    push ds
    pop  es                 ; SCASB reads ES:DI
    mov  di, key_table
    mov  cx, KEY_TABLE_SIZE
    xor  al, al             ; look for any byte that is NOT zero
    repe scasb              ; scan while bytes equal AL; stops at a mismatch
    je   .keys_clear        ; ZF = 1 means all 128 bytes were zero
    inc  bx
.keys_clear:
    mov  ax, bx             ; return the failure count in AX
    RESTORE bx, cx, di, es
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : RestoreVectors
;; Purpose : put back every interrupt vector we replaced. Modules 7 and 8
;;           save the old vector, set kbd_hooked / timer_hooked to 1, and
;;           this procedure undoes it on EVERY exit path.
;; Inputs  : none
;; Outputs : none
;; Changes : flags only
;; Note    : DS changes inside, so variables are read with a CS: prefix
;;           (in a .COM, CS and DS are the same segment).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
RestoreVectors:
    SAVE ax, dx, ds
    cmp  byte [cs:kbd_hooked], 0
    je   .check_timer       ; keyboard was never hooked: nothing to undo
    mov  dx, [cs:old_int09]         ; DX = saved offset
    mov  ds, [cs:old_int09 + 2]     ; DS = saved segment  (DS:DX = old vector)
    mov  ah, DOS_SET_VECTOR
    mov  al, INT_KEYBOARD_HW
    int  INT_DOS            ; install the old keyboard handler again
    mov  byte [cs:kbd_hooked], 0
.check_timer:
    cmp  byte [cs:timer_hooked], 0
    je   .done
    mov  dx, [cs:old_int08]
    mov  ds, [cs:old_int08 + 2]
    mov  ah, DOS_SET_VECTOR
    mov  al, INT_TIMER_HW
    int  INT_DOS
    mov  byte [cs:timer_hooked], 0
.done:
    RESTORE ax, dx, ds
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Module files. One module = one file, so teammates edit different files
;; and Git rarely has a conflict. The files are listed here ONCE, now, so
;; nobody needs to touch this list later: just write code in your file.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
%include "text.asm"         ; Module 1   text helpers + boot screen
%include "video.asm"        ; Module 2   video mode, colours, PutPixel, FillRect
%include "tiles.asm"        ; Module 3   level map, DrawTile, DrawMap, GetTile
%include "sprites.asm"      ; Module 4   sprites, DrawSprite
%include "framebuf.asm"     ; Module 5   off-screen frame buffer
%include "camera.asm"       ; Module 6   camera and scrolling
%include "keyboard.asm"     ; Module 7   INT 09h handler, key_table
%include "timer.asm"        ; Module 8   INT 08h handler, game clock
%include "hero.asm"         ; Module 9   movement and physics
%include "collide.asm"      ; Module 10  collision detection
%include "enemies.asm"      ; Module 11  Goomba, Koopa, shells
%include "blocks.asm"       ; Module 12  blocks, coins, mushroom
%include "hud.asm"          ; Module 13  score, health, lives, HUD
%include "states.asm"       ; Module 14  state machine and screens
%include "lifecycle.asm"    ; Module 15  win, lose, restart, clean exit

%include "data.inc"         ; shared variables (must stay last: .bss at the end)
