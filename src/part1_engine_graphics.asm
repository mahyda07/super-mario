; =====================================================================
; PART 1 - ENGINE & GRAPHICS
; Owner   : Member 1   (write your name here)
; Contains: Modules 2,3,4,5 (video, palette, tiles, sprites, frame buffer), 7,8 (keyboard+timer ISRs), 13 (score/coins/lives/font/HUD), clouds & tile details; data: palette, tile tables, level map, sprites, font/score vars
; Part of the single program built from src/mario.asm (see README.md).
; Do NOT add org/bits/cpu here; do NOT reorder includes in mario.asm.
; =====================================================================

; =====================================================================
; MODULE 2: video mode, palette, pixels, rectangles
; =====================================================================

; ---------------------------------------------------------------------
; SetPalette
; Purpose : load our own 18-colour palette into VGA DAC registers 0..17
; Inputs  : none        Outputs: none        Changes: none (preserved)
; ---------------------------------------------------------------------
SetPalette:
    push ax
    push bx
    push cx
    push dx
    push es
    mov  ax, ds
    mov  es, ax                     ; ES:DX -> palette table
    mov  ax, 1012h                  ; set block of DAC registers
    xor  bx, bx
    mov  cx, PAL_COUNT
    mov  dx, palette
    int  10h
    pop  es
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; PutPixel(x, y, colour)
; Purpose : plot one pixel into the draw segment (clipped)
; Inputs  : [bp+8]=x [bp+6]=y [bp+4]=colour
; Changes : none (preserved); ret 6
; ---------------------------------------------------------------------
PutPixel:
    push bp
    mov  bp, sp
    push ax
    push bx
    push di
    push es
    mov  ax, [bp+8]
    cmp  ax, SCREEN_W               ; unsigned: negatives rejected too
    jae near .done
    mov  bx, [bp+6]
    cmp  bx, SCREEN_H
    jae near .done
    mov  di, bx
    shl  bx, 8                      ; y*256
    shl  di, 6                      ; y*64
    add  di, bx                     ; y*320
    add  di, ax
    mov  es, [draw_seg]
    mov  al, [bp+4]
    mov  [es:di], al
.done:
    pop  es
    pop  di
    pop  bx
    pop  ax
    pop  bp
    ret  6

; ---------------------------------------------------------------------
; FillRect(x, y, w, h, colour)
; Purpose : fill a rectangle in the draw segment, clipped on all 4 sides
; Inputs  : [bp+12]=x [bp+10]=y [bp+8]=w [bp+6]=h [bp+4]=colour (signed x,y)
; Changes : none (preserved); ret 10
; ---------------------------------------------------------------------
FillRect:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    mov  si, [bp+12]                ; x
    mov  di, [bp+10]                ; y
    mov  bx, [bp+8]                 ; w
    mov  dx, [bp+6]                 ; h
    test si, si                     ; clip left
    jge near .xok
    add  bx, si
    xor  si, si
.xok:
    cmp  bx, 0
    jle near .done
    mov  ax, si                     ; clip right
    add  ax, bx
    sub  ax, SCREEN_W
    jle near .xr
    sub  bx, ax
.xr:
    cmp  bx, 0
    jle near .done
    test di, di                     ; clip top
    jge near .yok
    add  dx, di
    xor  di, di
.yok:
    cmp  dx, 0
    jle near .done
    mov  ax, di                     ; clip bottom
    add  ax, dx
    sub  ax, SCREEN_H
    jle near .yr
    sub  dx, ax
.yr:
    cmp  dx, 0
    jle near .done
    mov  ax, di                     ; offset = y*256 + y*64 + x
    shl  ax, 8
    mov  cx, di
    shl  cx, 6
    add  ax, cx
    add  ax, si
    mov  di, ax
    mov  es, [draw_seg]
    mov  al, [bp+4]
    cld
.row:
    mov  cx, bx
    push di
    rep  stosb
    pop  di
    add  di, SCREEN_W
    dec  dx
    jnz near .row
.done:
    pop  es
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  10

; =====================================================================
; MODULE 3: level map and tile drawing
; =====================================================================

; ---------------------------------------------------------------------
; GetTile(px, py)
; Purpose : WORLD pixel position -> tile code in work_map
; Inputs  : [bp+6]=px [bp+4]=py (signed)
; Outputs : AX = tile code. Left/right of the level = ground (solid wall);
;           above/below the map = sky (so pits stay open)
; Changes : AX only; ret 4
; ---------------------------------------------------------------------
GetTile:
    push bp
    mov  bp, sp
    push bx
    push cx
    mov  ax, [bp+6]
    sar  ax, 4                      ; column = px / 16
    cmp  ax, MAP_W
    jae near .side
    mov  bx, ax
    mov  ax, [bp+4]
    sar  ax, 4                      ; row = py / 16
    cmp  ax, MAP_H
    jae near .air
    mov  cx, ax
    shl  ax, 6                      ; row*64
    shl  cx, 2                      ; row*4
    sub  ax, cx                     ; row*60
    add  bx, ax
    mov  al, [work_map + bx]        ; based-indexed addressing
    xor  ah, ah
    jmp  near .out
.side:
    mov  ax, TILE_GROUND
    jmp  near .out
.air:
    xor  ax, ax
.out:
    pop  cx
    pop  bx
    pop  bp
    ret  4

; ---------------------------------------------------------------------
; DrawTile(x, y, code)
; Purpose : draw one 16x16 tile at SCREEN position (x,y); rectangle art.
;           Sky is skipped (the frame buffer is already sky coloured).
; Inputs  : [bp+8]=x [bp+6]=y [bp+4]=tile code
; Changes : none (preserved); ret 6
; ---------------------------------------------------------------------
DrawTile:
    push bp
    mov  bp, sp
    push ax
    push bx
    mov  bx, [bp+4]
    test bx, bx
    jz near .done                      ; sky
    cmp  bx, TILE_FLAG
    ja near .done
    cmp  bx, TILE_COIN
    je near .coin
    cmp  bx, TILE_FLAG
    je near .flag
    push word [bp+8]                ; base fill 16x16
    push word [bp+6]
    push word TILE_SIZE
    push word TILE_SIZE
    xor  ah, ah
    mov  al, [tile_main + bx]
    push ax
    call FillRect
    xor  ah, ah
    mov  al, [tile_accent + bx]     ; accent strip (3 px) on top
    test al, al
    jz near .detail
    push word [bp+8]
    push word [bp+6]
    push word TILE_SIZE
    push word 3
    push ax
    call FillRect
.detail:
    push word [bp+8]                ; mortar, '?' mark, bevels ...
    push word [bp+6]
    push bx
    call DrawTileDetail
    jmp  near .done
.coin:
    mov  ax, [bp+8]
    add  ax, 5
    push ax
    mov  ax, [bp+6]
    add  ax, 3
    push ax
    push word 6
    push word 10
    push word C_YELLOW
    call FillRect
    jmp  near .done
.flag:
    mov  ax, [bp+8]
    add  ax, 7
    push ax
    push word [bp+6]
    push word 2
    push word TILE_SIZE
    push word C_POLE
    call FillRect
.done:
    pop  bx
    pop  ax
    pop  bp
    ret  6

; ---------------------------------------------------------------------
; DrawMap(camera_x)
; Purpose : draw the visible part of work_map: 21 columns starting at
;           camera_x/16, shifted left by camera_x mod 16 pixels (smooth
;           scrolling). HUD strip and bottom 8 pixels are black.
; Inputs  : [bp+4]=camera_x        Changes: none (preserved); ret 2
; ---------------------------------------------------------------------
DrawMap:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov  si, [bp+4]
    mov  di, si
    shr  si, 4                      ; SI = first map column
    and  di, 15                     ; DI = pixel offset in first column
    RECT 0, 0, SCREEN_W, 16, C_BLACK        ; HUD strip (row 0)
    RECT 0, 192, SCREEN_W, 8, C_BLACK       ; bottom 8 pixels stay black
    xor  dx, dx                     ; DX = visible column 0..20
.col:
    mov  cx, si
    add  cx, dx                     ; CX = map column
    cmp  cx, MAP_W
    jae near .nextcol
    mov  bx, 1                      ; BX = row 1..11
.row:
    mov  ax, dx                     ; screen x = col*16 - offset
    shl  ax, 4
    sub  ax, di
    push ax
    mov  ax, bx                     ; screen y = row*16
    shl  ax, 4
    push ax
    mov  ax, bx                     ; map index = row*60 + col
    shl  ax, 6
    push bx
    shl  bx, 2
    sub  ax, bx
    pop  bx
    add  ax, cx
    push bx
    mov  bx, ax
    mov  al, [work_map + bx]
    pop  bx
    xor  ah, ah
    push ax                         ; tile code
    call DrawTile
    inc  bx
    cmp  bx, MAP_H
    jb near .row
.nextcol:
    inc  dx
    cmp  dx, 21
    jb near .col
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; ResetMap
; Purpose : restore work_map from the untouched orig_map (one REP MOVSB)
; Changes : none (preserved)
; ---------------------------------------------------------------------
ResetMap:
    push cx
    push si
    push di
    push es
    push ds
    pop  es                         ; ES = DS (.COM: one segment)
    mov  si, orig_map
    mov  di, work_map
    mov  cx, MAP_SIZE
    cld
    rep  movsb
    pop  es
    pop  di
    pop  si
    pop  cx
    ret

; =====================================================================
; MODULE 4: sprites
; =====================================================================

; ---------------------------------------------------------------------
; DrawSprite(x, y, address, flags)
; Purpose : draw a 16x16 (or 16x32) sprite into the draw segment. Sprite
;           data is ASCII: '.'/'0' transparent, '1'-'9','A'-'F' = palette
;           index. Clipped on all four screen edges.
; Inputs  : [bp+10]=x (signed) [bp+8]=y (signed) [bp+6]=sprite address
;           [bp+4]=flags: bit0 mirror, bit1 tall (32 rows), bit2 blink
; Changes : none (preserved); ret 8
; ---------------------------------------------------------------------
DrawSprite:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    sub  sp, 4                      ; [bp-16]=rows left, [bp-18]=current y
    mov  dx, [bp+4]                 ; flags
    test dl, SPR_BLINK
    jz near .visible
    test word [frame_ctr], 1        ; blink: skip every odd frame
    jnz near .done
.visible:
    mov  es, [draw_seg]
    mov  si, [bp+6]                 ; SI -> sprite data
    mov  ax, [bp+8]
    mov  [bp-18], ax
    mov  word [bp-16], 16
    test dl, SPR_TALL
    jz near .row
    mov  word [bp-16], 32
.row:
    mov  bx, [bp-18]
    cmp  bx, SCREEN_H               ; unsigned: negative y rejected too
    jae near .nextrow
    mov  di, bx
    shl  di, 8
    shl  bx, 6
    add  di, bx                     ; DI = y*320
    xor  cx, cx                     ; CX = column 0..15
.col:
    mov  ax, [bp+10]
    add  ax, cx                     ; AX = screen x
    cmp  ax, SCREEN_W
    jae near .nextcol                   ; clipped (left or right)
    mov  bx, cx
    test dl, SPR_MIRROR
    jz near .normal
    mov  bx, 15
    sub  bx, cx                     ; mirrored: read the row backwards
.normal:
    mov  bl, [si+bx]                ; ASCII colour code
    cmp  bl, '.'
    je near .nextcol
    sub  bl, '0'
    cmp  bl, 9
    jbe near .have
    sub  bl, 7                      ; 'A'..'F' -> 10..15
.have:
    test bl, bl
    jz near .nextcol                   ; index 0 is transparent
    push di
    add  di, ax
    mov  [es:di], bl
    pop  di
.nextcol:
    inc  cx
    cmp  cx, 16
    jb near .col
.nextrow:
    add  si, 16
    inc  word [bp-18]
    dec  word [bp-16]
    jnz near .row
.done:
    add  sp, 4
    pop  es
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  8

; =====================================================================
; MODULE 5: off-screen frame buffer (string instructions)
; =====================================================================

; ---------------------------------------------------------------------
; InitFrameBuffer
; Purpose : shrink our block to 64 KB, then allocate 4000 paragraphs
;           (64,000 bytes) for the frame buffer
; Inputs  : ES = PSP segment (true at program start)
; Outputs : fb_seg; CF set on failure     Changes: flags only
; ---------------------------------------------------------------------
InitFrameBuffer:
    push ax
    push bx
    mov  ah, 4Ah                    ; resize our block
    mov  bx, 1000h                  ; 64 KB = 1000h paragraphs
    int  21h
    jc near .fail
    mov  ah, 48h                    ; allocate frame buffer
    mov  bx, 0FA0h                  ; 64000 / 16 = 4000 paragraphs
    int  21h
    jc near .fail
    mov  [fb_seg], ax
    clc
.fail:
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; ClearFrame : fill the whole frame buffer with sky (REP STOSW)
; Changes    : none (preserved)
; ---------------------------------------------------------------------
ClearFrame:
    push ax
    push cx
    push di
    push es
    mov  es, [fb_seg]
    xor  di, di
    mov  ax, (C_SKY << 8) | C_SKY   ; two pixels per word
    mov  cx, 32000
    cld
    rep  stosw
    pop  es
    pop  di
    pop  cx
    pop  ax
    ret

; ---------------------------------------------------------------------
; PresentFrame : copy the frame buffer to video memory (one REP MOVSW)
; Changes      : none (preserved)
; ---------------------------------------------------------------------
PresentFrame:
    push ax
    push cx
    push si
    push di
    push ds
    push es
    mov  ax, [fb_seg]
    mov  ds, ax                     ; DS:SI = frame buffer
    mov  ax, VIDEO_SEG
    mov  es, ax                     ; ES:DI = video memory
    xor  si, si
    xor  di, di
    mov  cx, 32000
    cld
    rep  movsw
    pop  es
    pop  ds
    pop  di
    pop  si
    pop  cx
    pop  ax
    ret

; =====================================================================
; MODULES 7 and 8: keyboard interrupt, timer interrupt, game clock
; =====================================================================

; ---------------------------------------------------------------------
; KbdISR  (hardware interrupt 09h)
; Purpose : read the scan code from port 60h, update key_state (held) and
;           key_hit (fresh press). Bit 7 set = release. E0h prefix and the
;           fake shifts (E0 2A / E0 36) are ignored.
; Changes : none (all saved); ends with EOI + IRET
; ---------------------------------------------------------------------
KbdISR:
    push ax
    push bx
    push ds
    mov  ax, cs                     ; .COM: CS = DS
    mov  ds, ax
    in   al, 60h
    cmp  al, 0E0h
    jne near .normal
    mov  byte [ext_prefix], 1
    jmp  near .eoi
.normal:
    mov  bl, al
    and  bl, 7Fh                    ; strip release bit -> key number
    xor  bh, bh
    cmp  byte [ext_prefix], 0
    je near .store
    mov  byte [ext_prefix], 0
    cmp  bl, 2Ah                    ; fake shift sent with extended keys
    je near .eoi
    cmp  bl, 36h
    je near .eoi
.store:
    test al, 80h
    jnz near .release
    cmp  byte [key_state+bx], 0
    jne near .eoi                       ; auto-repeat: not a new hit
    mov  byte [key_state+bx], 1
    mov  byte [key_hit+bx], 1
    jmp  near .eoi
.release:
    mov  byte [key_state+bx], 0
.eoi:
    mov  al, 20h                    ; end of interrupt to the PIC
    out  20h, al
    pop  ds
    pop  bx
    pop  ax
    iret

; ---------------------------------------------------------------------
; TimerISR  (hardware interrupt 08h, 30 Hz)
; Purpose : count game ticks, derive the 1-second clock, and chain to the
;           original BIOS handler at 18.2 Hz (accumulator overflow) so the
;           DOS time of day stays correct.
; Changes : none (all saved)
; ---------------------------------------------------------------------
TimerISR:
    push ax
    push ds
    mov  ax, cs
    mov  ds, ax
    inc  word [tick_count]
    inc  byte [sub_ticks]
    cmp  byte [sub_ticks], TICKS_PER_SEC
    jb near .bios
    mov  byte [sub_ticks], 0        ; one real second has passed
    cmp  byte [clock_running], 0
    je near .bios
    cmp  word [game_time], 0
    je near .bios
    dec  word [game_time]
.bios:
    mov  ax, PIT_DIVISOR
    add  [bios_acc], ax             ; carry = BIOS tick is due
    jc near .chain
    mov  al, 20h                    ; not due: send EOI ourselves
    out  20h, al
    pop  ds
    pop  ax
    iret
.chain:
    pop  ds
    pop  ax
    jmp  far [cs:old_int08]         ; original handler sends EOI and IRETs

; ---------------------------------------------------------------------
; InstallHandlers
; Purpose : save old INT 09h / 08h vectors, install ours, program the PIT
; Changes : none (preserved)
; ---------------------------------------------------------------------
InstallHandlers:
    push ax
    push bx
    push dx
    push es
    mov  ax, 3509h                  ; get old keyboard vector
    int  21h
    mov  [old_int09], bx
    mov  [old_int09+2], es
    mov  ax, 3508h                  ; get old timer vector
    int  21h
    mov  [old_int08], bx
    mov  [old_int08+2], es
    mov  dx, KbdISR
    mov  ax, 2509h
    int  21h
    mov  dx, TimerISR
    mov  ax, 2508h
    int  21h
    cli
    mov  al, 36h                    ; PIT ch0, lobyte/hibyte, mode 3
    out  43h, al
    mov  ax, PIT_DIVISOR
    out  40h, al
    mov  al, ah
    out  40h, al
    sti
    mov  byte [hooked], 1
    pop  es
    pop  dx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; RestoreHandlers
; Purpose : restore original INT 09h / INT 08h and the 18.2 Hz timer rate.
;           Safe to call twice (hooked flag). The ONLY restore routine.
; Changes : none (preserved)
; ---------------------------------------------------------------------
RestoreHandlers:
    push ax
    push dx
    push ds
    cmp  byte [hooked], 0
    je near .skip
    cli
    mov  al, 36h
    out  43h, al
    xor  al, al                     ; divisor 0 = 65536 = 18.2 Hz
    out  40h, al
    out  40h, al
    sti
    mov  dx, [cs:old_int09]         ; read through CS: DS is about to change
    mov  ds, [cs:old_int09+2]
    mov  ax, 2509h
    int  21h
    mov  dx, [cs:old_int08]
    mov  ds, [cs:old_int08+2]
    mov  ax, 2508h
    int  21h
.skip:
    pop  ds
    mov  byte [hooked], 0
    pop  dx
    pop  ax
    ret

; ---------------------------------------------------------------------
; ExitToDos : the single clean exit: restore vectors, text mode, DOS exit
; ---------------------------------------------------------------------
ExitToDos:
    call SpeakerOff
    call RestoreHandlers
    mov  ax, 0003h
    int  10h
    mov  ax, 4C00h
    int  21h

; ---------------------------------------------------------------------
; WaitForTick
; Purpose : block until the timer interrupt has ticked since the last call
;           (HLT sleeps until the next interrupt). No delay loops.
; Changes : none (preserved)
; ---------------------------------------------------------------------
WaitForTick:
    push ax
.again:
    hlt
    mov  ax, [tick_count]
    cmp  ax, [last_tick]
    je near .again
    mov  [last_tick], ax
    pop  ax
    ret

; =====================================================================
; MODULE 13: score, coins, lives, text and HUD
; =====================================================================

; ---------------------------------------------------------------------
; InitGameVars : NewGame values: score 0, coins 0, lives 3, no mushrooms
; ---------------------------------------------------------------------
InitGameVars:
    mov  word [score_lo], 0
    mov  word [score_hi], 0
    mov  word [coins], 0
    mov  word [lives], 3
    call ClearMushrooms
    ret

; ---------------------------------------------------------------------
; AddScore(points)
; Purpose : the ONLY place that changes the score. 32-bit ADD/ADC,
;           clamped to 999,999.
; Inputs  : [bp+4] = points (unsigned 16-bit)
; Changes : none (preserved); ret 2
; ---------------------------------------------------------------------
AddScore:
    push bp
    mov  bp, sp
    push ax
    mov  ax, [bp+4]
    add  [score_lo], ax
    adc  word [score_hi], 0
    cmp  word [score_hi], SCORE_MAX_HI
    jb near .ok
    ja near .clamp
    cmp  word [score_lo], SCORE_MAX_LO
    jbe near .ok
.clamp:
    mov  word [score_hi], SCORE_MAX_HI
    mov  word [score_lo], SCORE_MAX_LO
.ok:
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; AddLife : lives + 1, never above 99
; ---------------------------------------------------------------------
AddLife:
    cmp  word [lives], MAX_LIVES
    jae near .no
    inc  word [lives]
.no:
    ret

; ---------------------------------------------------------------------
; AddCoin : +200 points, coins + 1; at 100 coins the counter returns to
;           0 and a life is added (no points for that)
; ---------------------------------------------------------------------
AddCoin:
    SND  1100, 3
    push word 200
    call AddScore
    inc  word [coins]
    cmp  word [coins], 100
    jb near .done
    mov  word [coins], 0
    call AddLife
.done:
    ret

; ---------------------------------------------------------------------
; InitFont : ask the BIOS where its 8x8 character bitmaps are (INT 10h
;            AX=1130h BH=3). Outputs: font_seg, font_off.
; ---------------------------------------------------------------------
InitFont:
    push ax
    push bx
    push cx
    push dx
    push bp
    push es
    mov  ax, 1130h
    mov  bh, 3
    int  10h                        ; returns ES:BP
    mov  [font_off], bp
    mov  [font_seg], es
    pop  es
    pop  bp
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; DrawChar(x, y, ch, colour)
; Purpose : draw one 8x8 character into the draw segment (set bits drawn,
;           clear bits transparent). Skipped when not fully on screen.
; Inputs  : [bp+10]=x [bp+8]=y [bp+6]=ASCII [bp+4]=colour
; Changes : none (preserved); ret 8
; ---------------------------------------------------------------------
DrawChar:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    cmp  word [bp+10], 312          ; unsigned: negative x skipped too
    ja near .done
    cmp  word [bp+8], 192
    ja near .done
    mov  ax, [bp+6]                 ; copy the 8 glyph bytes to glyph_buf
    and  ax, 7Fh
    shl  ax, 3
    add  ax, [font_off]
    mov  si, ax
    mov  ax, [font_seg]
    push cs
    pop  es                         ; ES = our segment (destination)
    mov  di, glyph_buf
    mov  ds, ax                     ; DS = BIOS font segment (source)
    cld
    mov  cx, 4
    rep  movsw
    push cs
    pop  ds                         ; DS back to ours
    mov  ax, [bp+8]                 ; DI = y*320 + x
    mov  bx, ax
    shl  ax, 8
    shl  bx, 6
    add  ax, bx
    add  ax, [bp+10]
    mov  di, ax
    mov  es, [draw_seg]
    mov  dl, [bp+4]                 ; colour
    mov  si, glyph_buf
    mov  bx, 8                      ; 8 rows
.row:
    mov  al, [si]
    inc  si
    mov  cx, 8
    push di
.pix:
    shl  al, 1                      ; leftmost pixel first
    jnc near .skip
    mov  [es:di], dl
.skip:
    inc  di
    loop .pix
    pop  di
    add  di, SCREEN_W
    dec  bx
    jnz near .row
.done:
    pop  es
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  8

; ---------------------------------------------------------------------
; DrawText(x, y, string, colour)
; Purpose : draw a zero-terminated string with DrawChar (8 px per char)
; Inputs  : [bp+10]=x [bp+8]=y [bp+6]=string [bp+4]=colour
; Changes : none (preserved); ret 8
; ---------------------------------------------------------------------
DrawText:
    push bp
    mov  bp, sp
    push ax
    push bx
    push si
    mov  si, [bp+6]
    mov  bx, [bp+10]
.next:
    mov  al, [si]
    test al, al
    jz near .done
    xor  ah, ah
    push bx
    push word [bp+8]
    push ax
    push word [bp+4]
    call DrawChar
    add  bx, 8
    inc  si
    jmp  near .next
.done:
    pop  si
    pop  bx
    pop  ax
    pop  bp
    ret  8

; ---------------------------------------------------------------------
; DrawNum32(x, y, lo, hi, digits, colour)
; Purpose : print a 32-bit number zero-padded. Repeated division by 10
;           (two-step for 32 bits); remainders are pushed on the stack and
;           popped in reverse order = most significant digit first.
; Inputs  : [bp+14]=x [bp+12]=y [bp+10]=lo [bp+8]=hi [bp+6]=digits
;           [bp+4]=colour
; Changes : none (preserved); ret 12
; ---------------------------------------------------------------------
DrawNum32:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov  si, [bp+10]                ; SI = low word
    mov  di, [bp+8]                 ; DI = high word
    mov  cx, [bp+6]                 ; digit count
    mov  bx, 10
.div:
    mov  ax, di
    xor  dx, dx
    div  bx                         ; high / 10, DX = remainder
    mov  di, ax
    mov  ax, si
    div  bx                         ; (rem:low) / 10, DX = digit
    mov  si, ax
    push dx                         ; remember the digit
    loop .div
    mov  cx, [bp+6]
    mov  bx, [bp+14]                ; running x
.out:
    pop  ax                         ; most significant digit first
    add  al, '0'
    xor  ah, ah
    push bx
    push word [bp+12]
    push ax
    push word [bp+4]
    call DrawChar
    add  bx, 8
    loop .out
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  12

; ---------------------------------------------------------------------
; DrawHUD : the fixed strip at the top (Section 5.14): SCORE, COINS,
;           WORLD, TIME, LIVES, HEALTH hearts. Labels on pixel row 0,
;           values on pixel row 8. Does not scroll.
; ---------------------------------------------------------------------
DrawHUD:
    push bx
    TXT  8, 0, s_score, C_YELLOW
    push word 8
    push word 8
    push word [score_lo]
    push word [score_hi]
    push word 6
    push word C_WHITE
    call DrawNum32
    TXT  72, 0, s_coins, C_YELLOW
    push word 72
    push word 8
    push word 'x'
    push word C_WHITE
    call DrawChar
    push word 80
    push word 8
    push word [coins]
    push word 0
    push word 2
    push word C_WHITE
    call DrawNum32
    TXT  128, 0, s_world, C_YELLOW
    TXT  128, 8, s_world_no, C_WHITE
    TXT  184, 0, s_time, C_YELLOW
    mov  bx, C_WHITE                ; HURRY: below 100 the time blinks red
    cmp  word [game_time], 100
    jae near .tw
    test word [frame_ctr], 8
    jz near .tw
    mov  bx, C_RED
.tw:
    push word 184
    push word 8
    push word [game_time]
    push word 0
    push word 3
    push bx
    call DrawNum32
    TXT  232, 0, s_lives, C_YELLOW
    push word 232
    push word 8
    push word 'x'
    push word C_WHITE
    call DrawChar
    push word 240
    push word 8
    push word [lives]
    push word 0
    push word 2
    push word C_WHITE
    call DrawNum32
    TXT  272, 0, s_health, C_YELLOW
    push word 272                   ; heart 1: always filled
    push word 8
    push word 3                     ; ROM font code 3 = heart
    push word C_RED
    call DrawChar
    mov  bx, C_GREY                 ; heart 2: filled only if HP = 2
    cmp  byte [hero_hp], 2
    jb near .h2
    mov  bx, C_RED
.h2:
    push word 280
    push word 8
    push word 3
    push bx
    call DrawChar
    pop  bx
    ret


; ---------------------------------------------------------------------
; DrawClouds : background clouds that scroll at HALF the camera speed
; ---------------------------------------------------------------------
DrawClouds:
    push ax
    push bx
    push cx
    push dx
    mov  cx, [camera_x]
    shr  cx, 1
    xor  bx, bx
.n:
    mov  ax, [cloud_tab+bx]
    sub  ax, cx                     ; screen x
    cmp  ax, -40
    jle near .s
    cmp  ax, SCREEN_W
    jge near .s
    mov  dx, ax
    push dx                         ; body
    mov  ax, [cloud_tab+bx+2]
    add  ax, 6
    push ax
    push word 32
    push word 8
    push word C_WHITE
    call FillRect
    mov  ax, dx                     ; bump on top
    add  ax, 8
    push ax
    push word [cloud_tab+bx+2]
    push word 16
    push word 8
    push word C_WHITE
    call FillRect
.s:
    add  bx, 4
    cmp  bx, CLOUD_COUNT*4
    jb near .n
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; DrawTileDetail(x, y, code)
; Purpose : extra pixels on top of the flat tile colour: brick mortar,
;           '?' mark, block borders, pipe shading, stair bevel, ground dots
; Inputs  : [bp+8]=x [bp+6]=y (screen) [bp+4]=tile code   ret 6
; ---------------------------------------------------------------------
DrawTileDetail:
    push bp
    mov  bp, sp
    push ax
    push bx
    mov  bx, [bp+4]
    cmp  bx, TILE_GROUND
    je near .ground
    cmp  bx, TILE_BRICK
    je near .brick
    cmp  bx, TILE_QCOIN
    je near .q
    cmp  bx, TILE_QMUSH
    je near .q
    cmp  bx, TILE_EMPTY
    je near .empty
    cmp  bx, 6
    je near .pl
    cmp  bx, 8
    je near .pl
    cmp  bx, 7
    je near .pr
    cmp  bx, 9
    je near .pr
    cmp  bx, TILE_STAIR
    je near .stair
    jmp  near .done
.ground:
    TILERECT 3, 7, 2, 2, C_BROWN
    TILERECT 10, 11, 2, 2, C_BROWN
    jmp  near .done
.brick:
    TILERECT 0, 7, 16, 1, C_GREY
    TILERECT 0, 15, 16, 1, C_GREY
    TILERECT 7, 0, 1, 7, C_GREY
    TILERECT 3, 8, 1, 7, C_GREY
    TILERECT 11, 8, 1, 7, C_GREY
    jmp  near .done
.q:
    TILERECT 0, 15, 16, 1, C_BROWN
    TILERECT 15, 0, 1, 16, C_BROWN
    mov  ax, [bp+8]
    add  ax, 4
    push ax
    mov  ax, [bp+6]
    add  ax, 4
    push ax
    push word '?'
    push word C_WHITE
    call DrawChar
    jmp  near .done
.empty:
    TILERECT 0, 0, 16, 1, C_BROWN
    TILERECT 0, 15, 16, 1, C_BROWN
    TILERECT 0, 0, 1, 16, C_BROWN
    TILERECT 15, 0, 1, 16, C_BROWN
    jmp  near .done
.pl:
    TILERECT 3, 0, 3, 16, C_PIPEHI
    jmp  near .done
.pr:
    TILERECT 11, 0, 3, 16, C_GRASS
    jmp  near .done
.stair:
    TILERECT 0, 0, 16, 1, C_SKIN
    TILERECT 0, 0, 1, 16, C_SKIN
    TILERECT 0, 15, 16, 1, C_BROWN
    TILERECT 15, 0, 1, 16, C_BROWN
.done:
    pop  bx
    pop  ax
    pop  bp
    ret  6


; =====================================================================
; DATA
; =====================================================================
draw_seg        dw VIDEO_SEG        ; segment all drawing goes to (frame buffer)
fb_seg          dw 0
frame_ctr       dw 0
last_tick       dw 0
msg_nomem       db 'Not enough memory for frame buffer$'

; ---- timer / keyboard ----
tick_count      dw 0
sub_ticks       db 0
bios_acc        dw 0
game_time       dw LEVEL_TIME
clock_running   db 0
ext_prefix      db 0
hooked          db 0
old_int09       dd 0
old_int08       dd 0
key_state       times 128 db 0      ; 1 = held
key_hit         times 128 db 0      ; 1 = pressed since the game last cleared it


; ---- score / items ----
score_lo        dw 0
score_hi        dw 0
coins           dw 0
lives           dw 3
t_c0            dw 0
t_c1            dw 0
t_r1            dw 0
fx_x            dw 0
fx_y            dw 0
fx_t            db 0
font_off        dw 0
font_seg        dw 0
glyph_buf       times 8 db 0

cloud_tab       dw 20,32, 130,52, 260,28, 380,48, 500,34, 620,56

; ---- palette: 6-bit R,G,B per colour ----
palette:
    db  0, 0, 0                     ; 0 black
    db SKY_R,SKY_G,SKY_B            ; 1 sky (personalised)
    db  0,42, 0                     ; 2 grass
    db 40,24, 8                     ; 3 dirt
    db 50,22, 5                     ; 4 brick
    db 63,40,10                     ; 5 ? block
    db  0,45, 5                     ; 6 pipe
    db SUIT_R,SUIT_G,SUIT_B         ; 7 red / suit colour (personalised)
    db 63,45,30                     ; 8 skin
    db 63,63,63                     ; 9 white
    db 63,58,10                     ; 10 yellow
    db 36,20, 8                     ; 11 brown
    db 50,38,20                     ; 12 stair
    db 10,10,55                     ; 13 blue
    db 30,20, 8                     ; 14 empty block
    db 40,40,40                     ; 15 grey
    db 20,56,20                     ; 16 pipe highlight
    db  0,30, 0                     ; 17 flag pole

tile_main:   db C_SKY,C_DIRT,C_BRICK,C_QBLOCK,C_QBLOCK,C_EMPTY
             db C_PIPE,C_PIPE,C_PIPE,C_PIPE,C_STAIR,C_SKY,C_SKY
tile_accent: db 0,C_GRASS,C_GREY,C_YELLOW,C_YELLOW,0
             db C_PIPEHI,C_PIPEHI,C_PIPEHI,C_PIPEHI,C_SKIN,0,0

; ---- original level: 60 x 12, one byte per tile, never modified ----
; 0 sky,1 ground,2 brick,3 ?coin,4 ?mushroom,5 empty,6-9 pipe,10 stair,11 coin,12 flag
orig_map:
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0      ; row 0
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0      ; row 1
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0      ; row 2
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0      ; row 3
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0      ; row 4
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,11,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0      ; row 5
    db 0,0,0,0,0,0,0,0,4,0,0,0,3,0,2,2,2,3,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,2,3,4,2,0,0,0,0,10,0,0,0,12,0,0      ; row 6
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,11,11,11,0,0,0,0,0,0,0,0,0,6,7,0,0,0,11,11,11,11,0,0,0,0,0,0,0,0,0,10,10,0,0,0,12,0,0      ; row 7
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,7,0,0,0,0,8,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,0,0,0,12,0,0      ; row 8
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,9,0,0,0,0,8,9,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,10,0,0,0,10,0,0      ; row 9
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1      ; row 10
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1      ; row 11
work_map:   times MAP_SIZE db 0     ; changeable copy, filled by ResetMap

; =====================================================================
; Sprite art (16 chars per row; each char = palette index, '.' = clear)
; 7 red, 8 skin, B brown, D blue, A yellow, 2 green, 9 white, F grey
; Redraw in your own style: the manual requires ORIGINAL artwork.
; =====================================================================
%macro SM_HEAD 0
    db "....77777......."
    db "...777777777...."
    db "...BBB88B8......"
    db "..B8B888B888...."
    db "..B8BB888B888..."
    db "..BB88888BBBB..."
    db ".....8888888...."
%endmacro
%macro SM_BODY 0
    db "....77D777......"
    db "...777D77D777..."
    db "..7777DDDD7777.."
    db "..887DDDDDD788.."
    db "..888DDDDDD888.."
    db "..88DDDDDDDD88.."
%endmacro
%macro SUPER_UPPER 0
    SM_HEAD
    db "....77D777......"
    db "...777D77D777..."
    db "..7777DDDD7777.."
    times 2 db "..887DDDDDD788.."
    times 3 db "..888DDDDDD888.."
    times 2 db "..88DDDDDDDD88.."
    times 8 db "...DDDDDDDDDD..."
%endmacro

spr_small_stand:
    SM_HEAD
    SM_BODY
    db "....DDD..DDD...."
    db "...BBB....BBB..."
    db "..BBBB....BBBB.."
spr_small_run:
    SM_HEAD
    SM_BODY
    db "...DDDD...DD...."
    db "..BBB.......BBB."
    db "..BBB...BB......"
spr_small_jump:
    SM_HEAD
    db "...777D777D777.."
    db "..8777DDDD7778.."
    db ".887777DDDD7788."
    db ".88.DDDDDDDD.88."
    db "....DDDDDDDD...."
    db "...DDDDDDDDD...."
    db "..BBB..DDD.BBB.."
    db "..BBB.......BBB."
    db "................"
spr_super_stand:
    SUPER_UPPER
    times 3 db "...DDDD..DDDD..."
    times 2 db "...DDD....DDD..."
    times 2 db "..BBBB....BBBB.."
spr_super_run:
    SUPER_UPPER
    times 3 db "...DDDDD..DDD..."
    times 2 db "..DDD.....DDD..."
    db "..BBB.......BBB."
    db "..BBB..........."
spr_super_jump:
    SUPER_UPPER
    times 3 db "....DDDDDDDD...."
    times 2 db "..DDD.....DDDBB."
    db "..BBB........BB."
    db "..BBB..........."
spr_goomba:
    times 2 db "................"
    db "......BBBB......"
    db "....BBBBBBBB...."
    db "...BBBBBBBBBB..."
    db "..BB99BBBB99BB.."
    db "..B9F9BBBB9F9B.."
    db "..BBBBBBBBBBBB.."
    db "...BBBBBBBBBB..."
    db "....BB8888BB...."
    times 2 db "....88888888...."
    db ".....888888....."
    db "..BBBB....BBBB.."
    times 2 db ".BBBBBB..BBBBBB."
spr_goomba_flat:
    times 10 db "................"
    db "...BBBBBBBBBB..."
    db "..BB99BBBB99BB.."
    db "..BBBBBBBBBBBB.."
    db "....88888888...."
    db "..BBB......BBB.."
    db ".BBBB......BBBB."
spr_koopa:
    db "......AAA......."
    db ".....AAAAAA....."
    db ".....A9AAAA....."
    db ".....AAAAAA....."
    db "......AAA......."
    db "....222222......"
    db "...22A22A222...."
    db "..2222A22A2222.."
    times 2 db "..A2222AA2222A.."
    db "...222222222...."
    db "....A22222A....."
    db "....AAA.AAA....."
    db "...AAA...AAA...."
    times 2 db "..AAAA...AAAA..."
spr_shell:
    times 6 db "................"
    db "....22222222...."
    db "...2222222222..."
    db "..22A222222A22.."
    db "..222222222222.."
    db "..999999999999.."
    db "..9999F99F9999.."
    db "...9999999999..."
    db "....99999999...."
    times 2 db "................"
spr_mushroom:
    times 3 db "................"
    db ".....777777....."
    db "...7777777777..."
    db "..777799997777.."
    db ".7799997777997.."
    db ".7777997777997.."
    times 2 db "7777777777777777"
    times 2 db "....88B88B88...."
    times 2 db "....88888888...."
    times 2 db ".....888888....."
spr_coin:
    db "................"
    db "......AAAA......"
    db ".....AAAAAA....."
    times 7 db ".....AABBAA....."
    db ".....AAAAAA....."
    db "......AAAA......"
    times 4 db "................"
