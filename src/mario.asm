; =====================================================================
; mario.asm  -  SUPER MARIO ENGINE  (EL2003 COAL Semester Project)
; All 15 modules merged into ONE file.
; Build : nasm -f bin mario.asm -o MARIO.COM
; Run   : DOSBox 0.74-3 or later  ->  MARIO.COM
; Debug keys (list them in the README): U = Small/Super, C = coins 99,
;                                       T = time 5 seconds
; Memory: program = one 64 KB .COM segment. The frame buffer is a second
; 64,000-byte segment: INT 21h AH=4Ah shrinks our block to 64 KB, then
; INT 21h AH=48h allocates 4000 paragraphs.
; =====================================================================
bits 16
cpu 386
org 100h


; ---- shared files (order matters: defines first, then code) ----
%include "config.asm"
%include "constants.asm"


; =====================================================================
; PROGRAM ENTRY
; =====================================================================
start:
    call InitFrameBuffer            ; first: needs ES = PSP
    jc near .nomem
    mov  ax, 0013h                  ; VGA mode 13h
    int  10h
    call SetPalette
    call InitFont
    call LoadHiScore                ; HISCORE.DAT (if it exists)
    mov  ax, [fb_seg]
    mov  [draw_seg], ax             ; everything draws off-screen
    call NewGame                    ; score, coins, lives, level
    call InstallHandlers            ; keyboard + timer hooks
    push word GS_TITLE
    call SetState

.frame:
    call WaitForTick                ; frame step 1: timer driven
    inc  word [frame_ctr]
    call UpdateSound                ; switch the speaker off when a beep ends
    xor  bx, bx
    mov  bl, [game_state]
    cmp  bl, GS_EXIT
    jae near .quit
    shl  bx, 1
    call word [state_table+bx]      ; jump table indexed by the state
    jmp  near .frame

.nomem:
    mov  dx, msg_nomem
    mov  ah, 09h
    int  21h
    mov  ax, 4C00h
    int  21h
.quit:
    call ExitToDos                  ; restores vectors, text mode, exits


; ---- the three parts (each = code + the data it owns) ----
%include "part1_engine_graphics.asm"
%include "part2_hero_world.asm"
%include "part3_enemies_gameflow.asm"
