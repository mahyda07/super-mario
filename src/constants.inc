;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;  constants.inc   (Module 1)
;;  Every magic number of the game lives here, with a name.
;;  Rule: no bare numbers in the game code. Use a name from this file.
;;  Source of the values: Semester Project manual, Section 5 and Appendix A.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; DOS and BIOS services

INT_VIDEO         equ 10h      ; BIOS video services
INT_KEYBOARD_BIOS equ 16h      ; BIOS keyboard services (boot screen only)
INT_DOS           equ 21h      ; DOS services
INT_TIMER_HW      equ 08h      ; hardware timer interrupt (IRQ0)
INT_KEYBOARD_HW   equ 09h      ; hardware keyboard interrupt (IRQ1)

DOS_SET_VECTOR    equ 25h      ; AH = 25h : set interrupt vector
DOS_GET_VECTOR    equ 35h      ; AH = 35h : get interrupt vector
DOS_RESIZE_BLOCK  equ 4Ah      ; AH = 4Ah : shrink our memory block (Module 5)
DOS_ALLOC_BLOCK   equ 48h      ; AH = 48h : allocate a segment (Module 5)
DOS_EXIT          equ 4Ch      ; AH = 4Ch : terminate with return code

BIOS_SET_MODE     equ 00h      ; INT 10h, AH = 00h : set video mode
BIOS_CURSOR_SHAPE equ 01h      ; INT 10h, AH = 01h : set cursor shape
BIOS_WAIT_KEY     equ 00h      ; INT 16h, AH = 00h : wait for a key

;; Video

MODE_TEXT         equ 03h      ; 80x25, 16 colours, the DOS prompt mode
MODE_GFX          equ 13h      ; 320x200, 256 colours (the game, from Module 2)

GFX_SEG           equ 0A000h   ; video memory in mode 13h  (pixels)
TEXT_SEG          equ 0B800h   ; video memory in text mode (char + attribute)

SCREEN_W          equ 320
SCREEN_H          equ 200
SCREEN_BYTES      equ 64000    ; SCREEN_W * SCREEN_H, also the frame buffer size
SCREEN_WORDS      equ 32000    ; same thing counted in words (REP STOSW/MOVSW)
FRAME_PARAGRAPHS  equ 4000     ; 64000 / 16, for INT 21h AH=48h (Module 5)

TEXT_COLS         equ 80
TEXT_ROWS         equ 25
TEXT_ROW_BYTES    equ 160      ; 80 cells * 2 bytes (char + attribute)

;; Tiles and level geometry (Appendix A.1)

TILE_SIZE         equ 16
TILE_SHIFT        equ 4        ; x >> 4  is the same as  x / 16
TILE_MASK         equ 15       ; x & 15  is the same as  x mod 16
VIEW_COLS         equ 20       ; tile columns on one screen
VIEW_ROWS         equ 12       ; tile rows (192 pixels, bottom 8 stay black)
VIEW_H            equ 192
HUD_ROW           equ 0        ; map row 0 is the HUD strip
GROUND_ROW        equ 10       ; rows 10 and 11 are ground
STAND_ROW         equ 9        ; Mario stands on row 9
LEVEL_COLS        equ 60
LEVEL_ROWS        equ 12
LEVEL_BYTES       equ 720      ; LEVEL_COLS * LEVEL_ROWS
LEVEL_WORDS       equ 360      ; for REP MOVSW (ResetMap, Module 3)
LEVEL_W_PX        equ 960
MAX_CAMERA_X      equ 640      ; LEVEL_W_PX - SCREEN_W
CAMERA_FOLLOW_X   equ 160      ; the camera follows Mario past this screen x
MARIO_START_X     equ 32
PIT_Y             equ 192      ; y >= this means Mario fell into a pit

;; Sprites

SMALL_H           equ 16
SUPER_H           equ 32
SPRITE_W          equ 16
HITBOX_W          equ 12
TRANSPARENT       equ 0        ; colour index 0 is never drawn

FACE_RIGHT        equ 0
FACE_LEFT         equ 1        ; "mirror" flag for DrawSprite

FORM_SMALL        equ 0
FORM_SUPER        equ 1

POSE_STAND        equ 0
POSE_RUN          equ 1
POSE_JUMP         equ 2

;; Tile codes (Appendix A.2)

TILE_SKY          equ 0
TILE_GROUND       equ 1
TILE_BRICK        equ 2
TILE_Q_COIN       equ 3
TILE_Q_MUSHROOM   equ 4
TILE_EMPTY        equ 5
TILE_PIPE_TL      equ 6
TILE_PIPE_TR      equ 7
TILE_PIPE_BL      equ 8
TILE_PIPE_BR      equ 9
TILE_STAIR        equ 10
TILE_COIN         equ 11
TILE_FLAG         equ 12

;; Colours: the default VGA palette (mode 13h uses the same 16 first colours
;; as text mode, so these names work for pixels AND for text attributes)

C_BLACK           equ 0
C_BLUE            equ 1
C_GREEN           equ 2
C_CYAN            equ 3
C_RED             equ 4
C_MAGENTA         equ 5
C_BROWN           equ 6
C_LGRAY           equ 7
C_DGRAY           equ 8
C_LBLUE           equ 9
C_LGREEN          equ 10
C_LCYAN           equ 11
C_LRED            equ 12
C_LMAGENTA        equ 13
C_YELLOW          equ 14
C_WHITE           equ 15

COL_SKY           equ C_LBLUE
COL_GROUND        equ C_BROWN
COL_GRASS         equ C_GREEN
COL_BRICK         equ C_RED
COL_PIPE          equ C_LGREEN
COL_PIPE_DARK     equ C_GREEN
COL_HERO_CAP      equ C_LRED
COL_HERO_SKIN     equ C_YELLOW
COL_ENEMY         equ C_BROWN
COL_COIN          equ C_YELLOW
COL_TEXT          equ C_WHITE
COL_HUD_BG        equ C_BLACK

;; Text-mode attributes: one byte = (background << 4) | foreground.
;; Bit 7 set = the character blinks. Backgrounds can only use colours 0..7.

ATTR_BLINK        equ 80h
ATTR_SKY          equ (C_CYAN << 4)  | C_WHITE
ATTR_CLOUD        equ (C_CYAN << 4)  | C_WHITE
ATTR_GRASS        equ (C_GREEN << 4) | C_LGREEN
ATTR_DIRT         equ (C_BROWN << 4) | C_YELLOW
ATTR_PIPE         equ (C_CYAN << 4)  | C_LGREEN
ATTR_QBLOCK       equ (C_BROWN << 4) | C_YELLOW
ATTR_HERO         equ (C_CYAN << 4)  | C_LRED
ATTR_GOOMBA       equ (C_CYAN << 4)  | C_BROWN
ATTR_COIN         equ (C_CYAN << 4)  | C_YELLOW
ATTR_BOX          equ (C_BLUE << 4)  | C_WHITE
ATTR_BOX_EDGE     equ (C_BLUE << 4)  | C_YELLOW
ATTR_BANNER       equ (C_RED << 4)   | C_YELLOW
ATTR_HEADING      equ (C_BLUE << 4)  | C_LCYAN
ATTR_OK           equ (C_BLUE << 4)  | C_LGREEN
ATTR_FAIL         equ (C_BLUE << 4)  | C_LRED
ATTR_PROMPT       equ ATTR_BLINK | (C_BLUE << 4) | C_YELLOW

;; Keyboard scan codes (Appendix A.3)

SC_ESC            equ 01h
SC_P              equ 19h
SC_ENTER          equ 1Ch
SC_LSHIFT         equ 2Ah
SC_SPACE          equ 39h
SC_UP             equ 48h
SC_LEFT           equ 4Bh
SC_RIGHT          equ 4Dh
SC_DOWN           equ 50h
SC_EXTENDED       equ 0E0h     ; prefix byte sent before arrow keys: ignore it
SC_RELEASE_BIT    equ 80h      ; scan code | 80h  means "key released"
KEY_TABLE_SIZE    equ 128

PORT_KEYBOARD     equ 60h
PORT_PIC_CMD      equ 20h
PIC_EOI           equ 20h      ; end-of-interrupt command

;; Timer (Module 8)

PIT_BASE_HZ       equ 1193182
TARGET_FPS        equ 30
PIT_RELOAD        equ 39773    ; PIT_BASE_HZ / TARGET_FPS, rounded

;; Game limits (Appendix A.4)

START_LIVES       equ 3
MAX_LIVES         equ 99
HP_SMALL          equ 1
HP_SUPER          equ 2
LEVEL_TIME        equ 300
INVULN_FRAMES     equ 60       ; about 2 seconds at 30 fps
FLAT_FRAMES       equ 30       ; flat Goomba stays about 1 second
KICK_GRACE_FRAMES equ 8        ; shell ignores Mario after a kick
DEATH_FRAMES      equ 45       ; death animation, about 1.5 seconds
LIFELOST_FRAMES   equ 60       ; "life lost" screen, about 2 seconds
MAX_COINS         equ 100
MAX_ACTIVE_ENEMIES equ 8
MAX_SCORE_HI      equ 000Fh    ; 999999 = 000F423Fh, kept as two words
MAX_SCORE_LO      equ 423Fh

;; Points (Section 5.4)

PTS_COIN          equ 200
PTS_BRICK         equ 50
PTS_MUSHROOM      equ 1000
PTS_KICK          equ 400
PTS_SHELL_KILL    equ 500
PTS_TIME_BONUS    equ 50       ; per second left, only after the flag

;; Physics, 8.8 fixed point (Appendix A.5). Negative values are two's complement.

ACCEL             equ 0020h    ; 0.125 px/frame^2
FRICTION          equ 0010h    ; 0.0625
WALK_MAX          equ 0180h    ; 1.5
RUN_MAX           equ 0280h    ; 2.5
GRAVITY           equ 0040h    ; 0.25
JUMP_START        equ 0FA80h   ; -5.5
JUMP_CUTOFF       equ 0FE00h   ; -2.0
FALL_MAX          equ 0400h    ; 4.0
STOMP_BOUNCE      equ 0FD00h   ; -3.0
GOOMBA_SPEED      equ 0080h    ; 0.5
KOOPA_SPEED       equ 00C0h    ; 0.75
SHELL_SPEED       equ 0300h    ; 3.0
MUSHROOM_SPEED    equ 0100h    ; 1.0

;; Game states (Section 5.12): the number is the index in the jump table

STATE_TITLE       equ 0
STATE_PLAYING     equ 1
STATE_PAUSED      equ 2
STATE_DYING       equ 3
STATE_LIFE_LOST   equ 4
STATE_WIN_SEQ     equ 5
STATE_LEVEL_DONE  equ 6
STATE_GAME_OVER   equ 7
STATE_EXIT        equ 8
STATE_COUNT       equ 9

;; Entity table: one fixed-size record per enemy / shell / mushroom.
;; Positions are 16.8: a word of whole pixels plus a byte of fraction
;; (see docs/CONVENTIONS.md, "Fixed point"). Speeds are 8.8 words.

ENT_NONE          equ 0        ; type: empty slot
ENT_GOOMBA        equ 1
ENT_KOOPA         equ 2
ENT_MUSHROOM      equ 3

ES_IDLE           equ 0        ; state: waits until it is near the screen
ES_WALK           equ 1
ES_FLAT           equ 2        ; stomped Goomba
ES_SHELL          equ 3        ; stationary shell
ES_SLIDE          equ 4        ; sliding shell

EN_TYPE           equ 0        ; byte
EN_STATE          equ 1        ; byte
EN_X              equ 2        ; word, whole pixels
EN_XSUB           equ 4        ; byte, fraction
EN_DIR            equ 5        ; byte, FACE_RIGHT / FACE_LEFT
EN_Y              equ 6        ; word, whole pixels
EN_YSUB           equ 8        ; byte, fraction
EN_TIMER          equ 9        ; byte, frames left in the current state
EN_VX             equ 10       ; word, 8.8 signed
EN_VY             equ 12       ; word, 8.8 signed
ENTITY_SIZE       equ 14       ; bytes per record
ENTITY_SLOTS      equ 12       ; table capacity (level needs 6 + mushrooms)
