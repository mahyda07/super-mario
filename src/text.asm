;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;  text.asm   (Module 1)
;;  Text-mode helpers and the boot screen.
;;
;;  Text mode video memory starts at B800:0000. Every screen cell is TWO
;;  bytes: the character (CP437) then its attribute (colours). The cell at
;;  column c, row r lives at offset (r * 80 + c) * 2.
;;
;;  Parameters travel on the stack, pushed left to right (see macros.inc).
;;  Inside each procedure, ".name equ N" gives the argument its [bp+N] slot.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

section .text

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : SetVideoMode(mode)
;; Purpose : switch the video mode with BIOS (this also clears the screen)
;; Inputs  : mode  (MODE_TEXT = 03h, MODE_GFX = 13h)
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
SetVideoMode:
    .mode equ 4
    PROC_BEGIN
    SAVE ax
    mov  ax, [bp + .mode]   ; AL = mode number
    mov  ah, BIOS_SET_MODE  ; AH = 00h : "set video mode" function
    int  INT_VIDEO          ; ask the BIOS
    RESTORE ax
    PROC_END 1

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : HideCursor
;; Purpose : make the blinking text cursor invisible (a clean boot screen)
;;           SetVideoMode(MODE_TEXT) brings it back on exit.
;; Inputs  : none
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
HideCursor:
    SAVE ax, cx
    mov  ah, BIOS_CURSOR_SHAPE
    mov  cx, 2000h          ; bit 5 of CH = "cursor off"
    int  INT_VIDEO
    RESTORE ax, cx
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : WaitKey
;; Purpose : wait until the user presses a key (BIOS keyboard service)
;;           Only for the boot screen: once Module 7 replaces INT 09h, the
;;           game reads key_table instead.
;; Inputs  : none
;; Outputs : AX = key (AH = scan code, AL = ASCII)
;; Changes : AX, flags
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
WaitKey:
    mov  ah, BIOS_WAIT_KEY
    int  INT_KEYBOARD_BIOS
    ret

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : TextOffset(col, row)
;; Purpose : cell position -> byte offset in text video memory
;;           offset = (row * 80 + col) * 2, using shifts: row*80 = row*64 + row*16
;; Inputs  : col, row
;; Outputs : AX = offset
;; Changes : AX, flags
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
TextOffset:
    .row equ 4
    .col equ 6
    PROC_BEGIN
    SAVE bx
    mov  ax, [bp + .row]    ; AX = row
    mov  bx, ax             ; BX = row (copy)
    shl  ax, 6              ; AX = row * 64
    shl  bx, 4              ; BX = row * 16
    add  ax, bx             ; AX = row * 80
    add  ax, [bp + .col]    ; AX = cell number
    shl  ax, 1              ; two bytes per cell
    RESTORE bx
    PROC_END 2

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : PutChar(col, row, attr, char)
;; Purpose : write one character cell
;; Inputs  : col, row, attr (colours), char (CP437 code)
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
PutChar:
    .char equ 4
    .attr equ 6
    .row  equ 8
    .col  equ 10
    PROC_BEGIN
    SAVE ax, di, es
    CALLP TextOffset, [bp + .col], [bp + .row]
    mov  di, ax             ; DI = where the cell lives
    mov  ax, TEXT_SEG
    mov  es, ax             ; ES:DI now points into video memory
    mov  al, [bp + .char]   ; AL = character
    mov  ah, [bp + .attr]   ; AH = attribute (stored right after the char)
    mov  [es:di], ax        ; one 16-bit write = both bytes
    RESTORE ax, di, es
    PROC_END 4

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : FillText(col, row, w, h, char, attr)
;; Purpose : fill a rectangle of cells with one character and attribute
;; Inputs  : col, row (top-left), w, h (size in cells), char, attr
;; Outputs : none
;; Changes : flags only. Assumes DF = 0 (see CONVENTIONS.md).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
FillText:
    .attr equ 4
    .char equ 6
    .h    equ 8
    .w    equ 10
    .row  equ 12
    .col  equ 14
    PROC_BEGIN
    SAVE ax, cx, dx, di, es
    CALLP TextOffset, [bp + .col], [bp + .row]
    mov  di, ax             ; DI = first cell
    mov  ax, TEXT_SEG
    mov  es, ax
    mov  al, [bp + .char]
    mov  ah, [bp + .attr]   ; AX = the cell value to repeat
    mov  dx, [bp + .h]      ; DX = rows still to fill
.next_row:
    test dx, dx             ; no rows left?
    jz   .done
    push di                 ; remember the start of this row
    mov  cx, [bp + .w]      ; CX = cells in one row
    rep  stosw              ; write AX to ES:DI, CX times (block fill)
    pop  di
    add  di, TEXT_ROW_BYTES ; same column, one row lower
    dec  dx
    jmp  .next_row
.done:
    RESTORE ax, cx, dx, di, es
    PROC_END 6

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : StrLen(ptr)
;; Purpose : length of a zero-terminated string
;; Inputs  : ptr (offset of the string in our segment)
;; Outputs : AX = number of characters (the zero is not counted)
;; Changes : AX, flags
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
StrLen:
    .ptr equ 4
    PROC_BEGIN
    SAVE si
    mov  si, [bp + .ptr]    ; SI walks along the string
    xor  ax, ax             ; AX counts characters
.scan:
    cmp  byte [si], 0       ; reached the terminator?
    je   .done
    inc  si
    inc  ax
    jmp  .scan
.done:
    RESTORE si
    PROC_END 1

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : PutStr(col, row, attr, ptr)
;; Purpose : write a zero-terminated string starting at (col, row)
;; Inputs  : col, row, attr, ptr
;; Outputs : none
;; Changes : flags only. Assumes DF = 0.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
PutStr:
    .ptr  equ 4
    .attr equ 6
    .row  equ 8
    .col  equ 10
    PROC_BEGIN
    SAVE ax, si, di, es
    CALLP TextOffset, [bp + .col], [bp + .row]
    mov  di, ax
    mov  ax, TEXT_SEG
    mov  es, ax             ; ES:DI = video memory cell
    mov  si, [bp + .ptr]    ; DS:SI = the string (DS = CS in a .COM)
    mov  ah, [bp + .attr]   ; AH stays the same for every character
.next:
    lodsb                   ; AL = next character, SI moves on
    test al, al             ; zero = end of string
    jz   .done
    stosw                   ; write AL (char) + AH (attribute), DI += 2
    jmp  .next
.done:
    RESTORE ax, si, di, es
    PROC_END 4

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : PutStrCentered(row, attr, ptr)
;; Purpose : write a string centred on the 80-column screen
;; Inputs  : row, attr, ptr
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
PutStrCentered:
    .ptr  equ 4
    .attr equ 6
    .row  equ 8
    PROC_BEGIN
    SAVE ax
    CALLP StrLen, [bp + .ptr]   ; AX = length
    neg  ax
    add  ax, TEXT_COLS          ; AX = 80 - length
    shr  ax, 1                  ; AX = (80 - length) / 2 = first column
    CALLP PutStr, ax, [bp + .row], [bp + .attr], [bp + .ptr]
    RESTORE ax
    PROC_END 3

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : PutHex16(col, row, attr, value)
;; Purpose : show a 16-bit value as 4 hex digits (debug helper for everyone)
;; Inputs  : col, row, attr, value
;; Outputs : none
;; Changes : flags only. Assumes DF = 0.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
PutHex16:
    .value equ 4
    .attr  equ 6
    .row   equ 8
    .col   equ 10
    PROC_BEGIN
    SAVE ax, bx, cx, dx, di, es
    CALLP TextOffset, [bp + .col], [bp + .row]
    mov  di, ax
    mov  ax, TEXT_SEG
    mov  es, ax
    mov  dx, [bp + .value]  ; DX = the number we print
    mov  ah, [bp + .attr]
    mov  cx, 4              ; 4 hex digits in 16 bits
.digit:
    rol  dx, 4              ; rotate: the top nibble becomes the lowest 4 bits
    mov  bx, dx
    and  bx, 0Fh            ; BX = that nibble, 0..15
    mov  al, [hex_digits + bx]  ; table lookup: 0..15 -> '0'..'F'
    stosw
    loop .digit             ; CX - 1, repeat until zero
    RESTORE ax, bx, cx, dx, di, es
    PROC_END 4

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : DrawBox(col, row, w, h, attr)
;; Purpose : double-line border (CP437 box characters), interior untouched
;; Inputs  : col, row (top-left corner), w, h (outer size), attr
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
DrawBox:
    .attr equ 4
    .h    equ 6
    .w    equ 8
    .row  equ 10
    .col  equ 12
    PROC_BEGIN
    SAVE ax, bx, cx, dx, si, di
    mov  ax, [bp + .col]
    mov  bx, [bp + .row]
    mov  cx, [bp + .w]
    mov  dx, [bp + .h]
    mov  si, ax
    add  si, cx
    dec  si                 ; SI = right column  (col + w - 1)
    mov  di, bx
    add  di, dx
    dec  di                 ; DI = bottom row    (row + h - 1)
    sub  cx, 2              ; CX = width without the two corners
    sub  dx, 2              ; DX = height without the two corners
    inc  ax                 ; AX = column after the left corner
    inc  bx                 ; BX = row below the top corner
    CALLP FillText, ax, [bp + .row], cx, 1, 0CDh, [bp + .attr]  ; top edge
    CALLP FillText, ax, di, cx, 1, 0CDh, [bp + .attr]           ; bottom edge
    CALLP FillText, [bp + .col], bx, 1, dx, 0BAh, [bp + .attr]  ; left edge
    CALLP FillText, si, bx, 1, dx, 0BAh, [bp + .attr]           ; right edge
    CALLP PutChar, [bp + .col], [bp + .row], [bp + .attr], 0C9h ; top-left
    CALLP PutChar, si, [bp + .row], [bp + .attr], 0BBh          ; top-right
    CALLP PutChar, [bp + .col], di, [bp + .attr], 0C8h          ; bottom-left
    CALLP PutChar, si, di, [bp + .attr], 0BCh                   ; bottom-right
    RESTORE ax, bx, cx, dx, si, di
    PROC_END 5

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Name    : ShowBootScreen
;; Purpose : the Module 1 splash: a little Mario scene with live proof that
;;           the program skeleton works (segments, self-test, exit path)
;; Inputs  : none
;; Outputs : none
;; Changes : flags only
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
ShowBootScreen:
    SAVE ax
    call HideCursor

    ;; sky, grass and dirt
    CALLP FillText, 0, 0, 80, 22, ' ', ATTR_SKY
    CALLP FillText, 0, 22, 80, 1, 0B1h, ATTR_GRASS
    CALLP FillText, 0, 23, 80, 2, 0B1h, ATTR_DIRT

    ;; two clouds
    CALLP PutStr, 8, 1, ATTR_CLOUD, s_cloud_t
    CALLP PutStr, 6, 2, ATTR_CLOUD, s_cloud_b
    CALLP PutStr, 68, 1, ATTR_CLOUD, s_cloud_t
    CALLP PutStr, 66, 2, ATTR_CLOUD, s_cloud_b

    ;; the information window: blue panel, yellow double border, red banner
    CALLP FillText, 8, 3, 64, 16, ' ', ATTR_BOX
    CALLP DrawBox, 8, 3, 64, 16, ATTR_BOX_EDGE
    CALLP FillText, 9, 5, 62, 1, ' ', ATTR_BANNER
    CALLP PutStrCentered, 5, ATTR_BANNER, s_title
    CALLP PutStrCentered, 7, ATTR_BOX, s_sub1
    CALLP PutStrCentered, 8, ATTR_BOX, s_sub2
    CALLP PutStrCentered, 9, ATTR_BOX, s_sub3
    CALLP PutStrCentered, 11, ATTR_HEADING, s_module

    ;; boot self-test result
    call SelfTest           ; AX = number of failed checks
    test ax, ax
    jnz  .test_failed
    CALLP PutStr, 14, 12, ATTR_OK, s_selftest
    jmp  .after_test
.test_failed:
    CALLP PutStr, 14, 12, ATTR_FAIL, s_testfail
.after_test:

    ;; live segment registers: in a .COM all four must be the same segment,
    ;; and SP must start at FFFEh (the stack grows down from the segment end)
    CALLP PutStr, 14, 13, ATTR_OK, s_segs
    CALLP PutStr, 31, 13, ATTR_BOX, s_cs
    CALLP PutHex16, 34, 13, ATTR_HEADING, cs
    CALLP PutStr, 40, 13, ATTR_BOX, s_ds
    CALLP PutHex16, 43, 13, ATTR_HEADING, ds
    CALLP PutStr, 49, 13, ATTR_BOX, s_ss
    CALLP PutHex16, 52, 13, ATTR_HEADING, ss
    CALLP PutStr, 58, 13, ATTR_BOX, s_sp
    CALLP PutHex16, 61, 13, ATTR_HEADING, [boot_sp]

    CALLP PutStr, 14, 14, ATTR_OK, s_video
    CALLP PutStr, 14, 15, ATTR_OK, s_exit
    CALLP PutStrCentered, 17, ATTR_PROMPT, s_prompt

    ;; the scene under the window: ? block, hero, coin, goomba, 3-tile pipe
    CALLP PutStr, 19, 19, ATTR_QBLOCK, s_qblock
    CALLP PutStr, 24, 20, ATTR_COIN, s_coin
    CALLP PutStr, 20, 21, ATTR_HERO, s_hero
    CALLP PutStr, 44, 21, ATTR_GOOMBA, s_goomba
    CALLP PutStr, 60, 19, ATTR_PIPE, s_pipe_cap
    CALLP PutStr, 61, 20, ATTR_PIPE, s_pipe_bod
    CALLP PutStr, 61, 21, ATTR_PIPE, s_pipe_bod

    RESTORE ax
    ret
