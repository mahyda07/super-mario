; ===== MODULE 1 (shared): constants, macros, tile/key/physics values =====
; Everybody reads this file. Change it only after telling the team.

; ---- extra constants (Deluxe) ----
TILE_STAIR      equ 10
POP_COUNT       equ 4                ; score pop-ups on screen at once
POP_REC         equ 8                ; timer, x, y, value
POP_LEN         equ 28               ; frames a pop-up lives
CLOUD_COUNT     equ 6

; =====================================================================
; MODULE 1: named constants
; =====================================================================
SCREEN_W    equ 320
SCREEN_H    equ 200
VIDEO_SEG   equ 0A000h
TILE_SIZE   equ 16
MAP_W       equ 60                  ; level width in tiles
MAP_H       equ 12                  ; level height in tiles
MAP_SIZE    equ MAP_W*MAP_H
CAM_MAX     equ (MAP_W*TILE_SIZE)-SCREEN_W      ; 640

; palette indices (index 0 = black = transparent for sprites)
C_BLACK     equ 0
C_SKY       equ 1
C_GRASS     equ 2
C_DIRT      equ 3
C_BRICK     equ 4
C_QBLOCK    equ 5
C_PIPE      equ 6
C_RED       equ 7
C_SKIN      equ 8
C_WHITE     equ 9
C_YELLOW    equ 10
C_BROWN     equ 11
C_STAIR     equ 12
C_BLUE      equ 13
C_EMPTY     equ 14
C_GREY      equ 15
C_PIPEHI    equ 16
C_POLE      equ 17
PAL_COUNT   equ 18

; tile codes (Appendix A.2)
TILE_SKY    equ 0
TILE_GROUND equ 1
TILE_BRICK  equ 2
TILE_QCOIN  equ 3
TILE_QMUSH  equ 4
TILE_EMPTY  equ 5
TILE_COIN   equ 11
TILE_FLAG   equ 12

; sprite flags
SPR_MIRROR  equ 1                   ; flip left-right (facing left)
SPR_TALL    equ 2                   ; 16x32 sprite (Super Mario)
SPR_BLINK   equ 4                   ; draw only on alternate frames

; scan codes (Appendix A.3) + debug keys
SC_ESC      equ 01h
SC_T        equ 14h
SC_U        equ 16h
SC_P        equ 19h
SC_ENTER    equ 1Ch
SC_LSHIFT   equ 2Ah
SC_C        equ 2Eh
SC_SPACE    equ 39h
SC_UP       equ 48h
SC_LEFT     equ 4Bh
SC_RIGHT    equ 4Dh
SC_DOWN     equ 50h

; timer
PIT_DIVISOR     equ 39773           ; 1193182 / 39773 = 30.0 Hz
TICKS_PER_SEC   equ 30
LEVEL_TIME      equ 300

; physics, 8.8 fixed point (Appendix A.5)
ACCEL       equ 0020h               ; 0.125
BRAKE       equ 0040h               ; braking = 2 x acceleration
FRICTION    equ 0010h               ; 0.0625
WALK_MAX    equ 0180h               ; 1.5
RUN_MAX     equ 0280h               ; 2.5
GRAVITY     equ 0040h               ; 0.25
MAX_FALL    equ 0400h               ; 4.0
JUMP_V      equ -1408               ; FA80h = -5.5
JUMP_CUT    equ -512                ; FE00h = -2.0
HB_LEFT     equ 2                   ; hitbox x+2 .. x+13 (12 px wide)
HB_RIGHT    equ 13
MAX_X       equ (MAP_W*TILE_SIZE)-16        ; 944
START_X     equ 32
START_FEET  equ 160                 ; Mario stands on row 9 (ground = row 10)
CAM_FOLLOW  equ 160

; score / items
SCORE_MAX_HI    equ 000Fh           ; 999,999 = 000F423Fh
SCORE_MAX_LO    equ 423Fh
MAX_LIVES       equ 99
MUSH_COUNT      equ 2
MUSH_REC        equ 12              ; bytes per mushroom record
FX_LEN          equ 15              ; coin pop-up length in frames

; enemies (record = 20 bytes)
ENEMY_COUNT     equ 8
ENEMY_REC       equ 20
E_TYPE          equ 0               ; 0 none, 1 Goomba, 2 Koopa
E_STATE         equ 2
E_X             equ 4               ; world x
E_Y             equ 6               ; FEET y
E_XF            equ 8               ; x fraction
E_YF            equ 10              ; y fraction
E_VY            equ 12              ; vertical speed 8.8
E_DIR           equ 14              ; +1 right, -1 left
E_TMR           equ 16              ; flat time / kick grace
T_GOOMBA        equ 1
T_KOOPA         equ 2
ST_WAIT         equ 0
ST_WALK         equ 1
ST_FLAT         equ 2
ST_SHELL        equ 3
ST_SLIDE        equ 4
SPD_GOOMBA      equ 0080h           ; 0.5
SPD_KOOPA       equ 00C0h           ; 0.75
SPD_SHELL       equ 0300h           ; 3.0
STOMP_BOUNCE    equ -768            ; FD00h = -3.0
STOMP_BOUNCE_HI equ -1024           ; -4.0 when Space held
FLAT_TIME       equ 30              ; ~1 s
GRACE_TIME      equ 8               ; shell ignores Mario for 8 frames
INVULN_TIME     equ 60              ; ~2 s
STATES_ALIVE    equ 0Ah             ; bit1 (walking) + bit3 (stationary shell)

%define EN_TYPE   word [enemy_tab+bx+E_TYPE]
%define EN_STATE  word [enemy_tab+bx+E_STATE]
%define EN_X      word [enemy_tab+bx+E_X]
%define EN_Y      word [enemy_tab+bx+E_Y]
%define EN_XF     word [enemy_tab+bx+E_XF]
%define EN_YF     word [enemy_tab+bx+E_YF]
%define EN_VY     word [enemy_tab+bx+E_VY]
%define EN_DIR    word [enemy_tab+bx+E_DIR]
%define EN_TMR    word [enemy_tab+bx+E_TMR]

; game states (jump table order)
GS_TITLE      equ 0
GS_PLAYING    equ 1
GS_PAUSED     equ 2
GS_DYING      equ 3
GS_LIFELOST   equ 4
GS_WIN        equ 5
GS_LEVELDONE  equ 6
GS_GAMEOVER   equ 7
GS_EXIT       equ 8

DEATH_FRAMES  equ 45                ; ~1.5 s
LIFE_FRAMES   equ 60                ; ~2 s
DEATH_HOP_V   equ -1254             ; hop of about 48 px
WIN_X         equ 905               ; Mario snaps next to the pole (col 57)
WIN_SLIDE     equ 4                 ; px/frame while sliding down
WIN_WAIT      equ 30                ; ~1 s hidden before Level Complete
FLAG_BASE_Y   equ 144               ; top of the base block (row 9)

; ---- helper macros: push parameters, then call ----
%macro SPR 4                        ; SPR x, y, address, flags
    push word %1
    push word %2
    push word %3
    push word %4
    call DrawSprite
%endmacro
%macro RECT 5                       ; RECT x, y, w, h, colour
    push word %1
    push word %2
    push word %3
    push word %4
    push word %5
    call FillRect
%endmacro
%macro BOX 6                        ; BOX x, y, w, h, border, fill
    push word %1
    push word %2
    push word %3
    push word %4
    push word %5
    push word %6
    call DrawBox
%endmacro
%macro TXT 4                        ; TXT x, y, string, colour
    push word %1
    push word %2
    push word %3
    push word %4
    call DrawText
%endmacro
%macro CTR 4                        ; CTR y, string, colour, bold(0/1)
    push word %1
    push word %2
    push word %3
    push word %4
    call DrawCenter
%endmacro

%macro SND 2                        ; SND divisor, frames : PC-speaker beep
    push word %1
    push word %2
    call PlaySound
%endmacro
%macro TILERECT 5                   ; (only inside DrawTileDetail) dx,dy,w,h,colour
    mov  ax, [bp+8]
    add  ax, %1
    push ax
    mov  ax, [bp+6]
    add  ax, %2
    push ax
    push word %3
    push word %4
    push word %5
    call FillRect
%endmacro
