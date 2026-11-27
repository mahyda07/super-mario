; =====================================================================
; PART 2 - HERO & WORLD INTERACTION
; Owner   : Member 2   (write your name here)
; Contains: Modules 9,10,6 (hero physics, collision, camera), rectangle overlap, 12 (blocks, coins, mushroom), score pop-ups; data: hero vars, mushroom table, popup table
; Part of the single program built from src/mario.asm (see README.md).
; Do NOT add org/bits/cpu here; do NOT reorder includes in mario.asm.
; =====================================================================

; =====================================================================
; MODULES 9, 10, 6: hero physics, collision, camera
; =====================================================================

; ---------------------------------------------------------------------
; InitHero : Mario at the level start as Small Mario, camera at 0
; Changes  : none (preserved)
; ---------------------------------------------------------------------
InitHero:
    mov  word [hero_xw], START_X
    mov  word [hero_xf], 0
    mov  word [hero_vx], 0
    mov  word [hero_yw], START_FEET
    mov  word [hero_yf], 0
    mov  word [hero_vy], 0
    mov  byte [hero_on_ground], 0
    mov  byte [hero_form], 0
    mov  byte [hero_hp], 1
    mov  word [hero_invuln], 0
    mov  word [hero_stomp], 0
    mov  byte [hero_flags], 0
    mov  byte [hero_dead], 0
    mov  byte [head_hit], 0
    mov  word [camera_x], 0
    mov  word [hero_sprite], spr_small_stand
    ret

; ---------------------------------------------------------------------
; ToggleForm : DEBUG key U: flip Small/Super; hp = form+1. Feet stay fixed
;              because the top is always computed as feet - height.
; Changes    : AL
; ---------------------------------------------------------------------
ToggleForm:
    xor  byte [hero_form], 1
    mov  al, [hero_form]
    inc  al
    mov  [hero_hp], al
    ret

; ---------------------------------------------------------------------
; GetHeroHeight : AX = 16 (Small) or 32 (Super)     Changes: AX only
; ---------------------------------------------------------------------
GetHeroHeight:
    mov  ax, 16
    cmp  byte [hero_form], 0
    je near .r
    mov  ax, 32
.r: ret

; ---------------------------------------------------------------------
; IsSolid(px, py)
; Purpose : is the world pixel (px,py) inside a solid tile?
; Inputs  : [bp+6]=px [bp+4]=py
; Outputs : AX = 1 solid, 0 not (sky, coin, flag pole)
; Changes : AX only; ret 4
; ---------------------------------------------------------------------
IsSolid:
    push bp
    mov  bp, sp
    push word [bp+6]
    push word [bp+4]
    call GetTile
    test ax, ax
    jz near .no
    cmp  ax, TILE_COIN              ; 11 (coin) and 12 (flag) are passable
    jae near .no
    mov  ax, 1
    jmp  near .out
.no:
    xor  ax, ax
.out:
    pop  bp
    ret  4

; ---------------------------------------------------------------------
; SolidVLine(px, ytop, yfeet)
; Purpose : any solid tile along column px from ytop to yfeet-1?
; Inputs  : [bp+8]=px [bp+6]=ytop [bp+4]=yfeet (exclusive)
; Outputs : AX = 1 / 0        Changes: AX only; ret 6
; ---------------------------------------------------------------------
SolidVLine:
    push bp
    mov  bp, sp
    push bx
    push cx
    mov  bx, [bp+6]
    mov  cx, [bp+4]
    dec  cx                         ; last pixel row
.next:
    push word [bp+8]
    push bx
    call IsSolid
    test ax, ax
    jnz near .out
    add  bx, 16
    cmp  bx, cx
    jl near .next
    push word [bp+8]
    push cx
    call IsSolid
.out:
    pop  cx
    pop  bx
    pop  bp
    ret  6

; ---------------------------------------------------------------------
; SolidHLine(xleft, xright, py)
; Purpose : solid tile at the left or right end of a horizontal line?
; Inputs  : [bp+8]=xleft [bp+6]=xright [bp+4]=py
; Outputs : AX = 1 / 0        Changes: AX only; ret 6
; ---------------------------------------------------------------------
SolidHLine:
    push bp
    mov  bp, sp
    push word [bp+8]
    push word [bp+4]
    call IsSolid
    test ax, ax
    jnz near .out
    push word [bp+6]
    push word [bp+4]
    call IsSolid
.out:
    pop  bp
    ret  6

; ---------------------------------------------------------------------
; UpdateHero
; Purpose : Section 5.2: acceleration, braking, friction, run limit,
;           ground-only jump, variable jump height, gravity, then movement
;           with tile collision (X first, then Y) and pose selection.
; Changes : none (preserved)
; ---------------------------------------------------------------------
UpdateHero:
    push ax
    push bx
    push dx
    mov  bx, WALK_MAX               ; BX = speed limit
    cmp  byte [key_state+SC_LSHIFT], 0
    je near .lim
    mov  bx, RUN_MAX
.lim:
    mov  al, [key_state+SC_RIGHT]
    mov  ah, [key_state+SC_LEFT]
    cmp  al, ah                     ; both or neither -> friction
    je near .friction
    test al, al
    jz near .goleft
    and  byte [hero_flags], 0FEh    ; face right
    mov  ax, [hero_vx]
    mov  dx, ACCEL
    test ax, ax
    jns near .addr
    mov  dx, BRAKE                  ; moving left: brake harder
.addr:
    add  ax, dx
    cmp  ax, bx
    jle near .storer
    mov  ax, bx
.storer:
    mov  [hero_vx], ax
    jmp  near .jump
.goleft:
    or   byte [hero_flags], SPR_MIRROR
    mov  ax, [hero_vx]
    mov  dx, ACCEL
    test ax, ax
    jle near .subl
    mov  dx, BRAKE                  ; moving right: brake harder
.subl:
    sub  ax, dx
    neg  bx
    cmp  ax, bx
    jge near .storel
    mov  ax, bx
.storel:
    mov  [hero_vx], ax
    jmp  near .jump
.friction:
    mov  ax, [hero_vx]
    test ax, ax
    jz near .jump
    js near .fneg
    sub  ax, FRICTION
    jns near .fstore
    xor  ax, ax
    jmp  near .fstore
.fneg:
    add  ax, FRICTION
    js near .fstore
    xor  ax, ax
.fstore:
    mov  [hero_vx], ax
.jump:
    cmp  byte [key_state+SC_SPACE], 0
    jne near .held
    cmp  word [hero_vy], 0          ; Space released while rising?
    jge near .gravity
    cmp  word [hero_vy], JUMP_CUT
    jge near .gravity
    mov  word [hero_vy], JUMP_CUT   ; variable jump height
    jmp  near .gravity
.held:
    cmp  byte [key_hit+SC_SPACE], 0 ; must be a fresh press
    je near .gravity
    cmp  byte [hero_on_ground], 0   ; and Mario must stand on ground
    je near .gravity
    mov  word [hero_vy], JUMP_V
    mov  byte [hero_on_ground], 0
    SND  2400, 3
.gravity:
    mov  byte [key_hit+SC_SPACE], 0 ; consume the press (no buffering)
    mov  ax, [hero_vy]
    add  ax, GRAVITY
    cmp  ax, MAX_FALL
    jle near .gstore
    mov  ax, MAX_FALL
.gstore:
    mov  [hero_vy], ax
    call MoveHeroX
    call MoveHeroY
    call SetPose
    cmp  word [hero_invuln], 0
    je near .done
    dec  word [hero_invuln]
.done:
    pop  dx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; MoveHeroX
; Purpose : add vx to the 8.8 x position, clamp to the level end, then
;           resolve against solid tiles on the leading side.
; Changes : none (preserved)
; ---------------------------------------------------------------------
MoveHeroX:
    push ax
    push bx
    push cx
    push dx
    mov  ax, [hero_vx]
    mov  bx, ax
    sar  bx, 8                      ; BX = whole pixels (signed)
    xor  ah, ah                     ; AX = fraction 0..255
    add  ax, [hero_xf]
    mov  cx, ax
    shr  cx, 8                      ; carry into whole part
    and  ax, 0FFh
    mov  [hero_xf], ax
    add  bx, cx
    add  [hero_xw], bx
    cmp  word [hero_xw], MAX_X      ; right end of the level
    jle near .coll
    mov  word [hero_xw], MAX_X
    mov  word [hero_xf], 0
    mov  word [hero_vx], 0
.coll:
    call GetHeroHeight
    mov  dx, [hero_yw]              ; DX = feet
    mov  cx, dx
    sub  cx, ax                     ; CX = top
    cmp  word [hero_vx], 0
    jg near .right
    jl near .left
    jmp  near .done
.right:
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    push ax
    push cx
    push dx
    call SolidVLine
    test ax, ax
    jz near .done
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    and  ax, 0FFF0h                 ; left edge of the wall tile
    sub  ax, HB_RIGHT+1
    mov  [hero_xw], ax
    jmp  near .stop
.left:
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    push ax
    push cx
    push dx
    call SolidVLine
    test ax, ax
    jz near .done
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    and  ax, 0FFF0h
    add  ax, 16-HB_LEFT             ; right edge of the wall tile
    mov  [hero_xw], ax
.stop:
    mov  word [hero_xf], 0
    mov  word [hero_vx], 0
.done:
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; MoveHeroY
; Purpose : add vy to the 8.8 feet position and resolve against tiles.
;           Falling: land (vy=0, on_ground=1, stomp chain=0).
;           Rising : bonk (vy=0), record head_col/head_row/head_hit.
;           Pit    : top of Mario >= 192 sets hero_dead.
; Changes : none (preserved)
; ---------------------------------------------------------------------
MoveHeroY:
    push ax
    push bx
    push cx
    push dx
    mov  ax, [hero_vy]
    mov  bx, ax
    sar  bx, 8
    xor  ah, ah
    add  ax, [hero_yf]
    mov  cx, ax
    shr  cx, 8
    and  ax, 0FFh
    mov  [hero_yf], ax
    add  bx, cx
    add  [hero_yw], bx
    mov  byte [hero_on_ground], 0
    call GetHeroHeight
    mov  dx, ax                     ; DX = height
    cmp  word [hero_vy], 0
    jl near .rising
    mov  ax, [hero_xw]              ; falling or level: check the feet
    add  ax, HB_LEFT
    push ax
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    push ax
    push word [hero_yw]
    call SolidHLine
    test ax, ax
    jz near .check_pit
    mov  ax, [hero_yw]
    and  ax, 0FFF0h                 ; stand on top of the tile
    mov  [hero_yw], ax
    mov  word [hero_yf], 0
    mov  word [hero_vy], 0
    mov  byte [hero_on_ground], 1
    mov  word [hero_stomp], 0       ; landing resets the stomp chain
    jmp  near .check_pit
.rising:
    mov  bx, [hero_yw]
    sub  bx, dx                     ; BX = top of Mario
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    push ax
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    push ax
    push bx
    call SolidHLine
    test ax, ax
    jz near .check_pit
    mov  ax, bx
    shr  ax, 4
    mov  [head_row], ax             ; row of the tile that was hit
    mov  ax, [hero_xw]
    add  ax, 8                      ; horizontal centre of the head
    shr  ax, 4
    mov  [head_col], ax
    mov  byte [head_hit], 1
    and  bx, 0FFF0h
    add  bx, 16                     ; new top = bottom of that tile
    add  bx, dx                     ; new feet = top + height
    mov  [hero_yw], bx
    mov  word [hero_yf], 0
    mov  word [hero_vy], 0
.check_pit:
    mov  ax, [hero_yw]
    sub  ax, dx                     ; top of Mario
    cmp  ax, 192
    jl near .done
    mov  byte [hero_dead], 1
.done:
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; SetPose : jump pose in the air, run while moving on the ground, stand
;           when still. Super uses the second half of pose_table.
; Changes : none (preserved)
; ---------------------------------------------------------------------
SetPose:
    push ax
    push bx
    mov  bx, 2                      ; jump
    cmp  byte [hero_on_ground], 0
    je near .have
    xor  bx, bx                     ; stand
    cmp  word [hero_vx], 0
    je near .have
    mov  bx, 1                      ; run
    test word [frame_ctr], 4        ; walk cycle: alternate run / stand frame
    jz near .have
    xor  bx, bx
.have:
    cmp  byte [hero_form], 0
    je near .small
    add  bx, 3
.small:
    shl  bx, 1
    mov  ax, [pose_table+bx]
    mov  [hero_sprite], ax
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; UpdateCamera  (Section 5.3, once per frame after Mario has moved)
; Purpose : follow Mario past screen x 160, clamp at CAM_MAX, never move
;           left, and stop Mario at the left screen edge (invisible wall)
; Changes : none (preserved)
; ---------------------------------------------------------------------
UpdateCamera:
    push ax
    mov  ax, [hero_xw]
    sub  ax, [camera_x]             ; 1. screen_x
    cmp  ax, CAM_FOLLOW
    jle near .wall                      ; 2. not past the middle
    mov  ax, [hero_xw]
    sub  ax, CAM_FOLLOW             ;    new_camera
    cmp  ax, CAM_MAX
    jle near .lim
    mov  ax, CAM_MAX                ; 3. limit to the last position
.lim:
    cmp  ax, [camera_x]
    jle near .wall                      ; 4. never decrease
    mov  [camera_x], ax
.wall:
    mov  ax, [hero_xw]              ; 5. left wall
    cmp  ax, [camera_x]
    jge near .done
    mov  ax, [camera_x]
    mov  [hero_xw], ax
    mov  word [hero_xf], 0
    mov  word [hero_vx], 0
.done:
    pop  ax
    ret

; ---------------------------------------------------------------------
; DrawHero
; Purpose : draw Mario at screen_x = world_x - camera_x, top = feet -
;           height; mirrored when facing left; blinking when invulnerable;
;           not drawn when hero_hidden (win sequence)
; Changes : none (preserved)
; ---------------------------------------------------------------------
DrawHero:
    push ax
    push bx
    cmp  byte [hero_hidden], 0
    jne near .hide
    call GetHeroHeight
    mov  bx, [hero_yw]
    sub  bx, ax                     ; BX = top
    mov  ax, [hero_xw]
    sub  ax, [camera_x]
    push ax
    push bx
    push word [hero_sprite]
    xor  ax, ax
    mov  al, [hero_flags]
    cmp  byte [hero_form], 0
    je near .small
    or   al, SPR_TALL
.small:
    cmp  word [hero_invuln], 0
    je near .go
    or   al, SPR_BLINK
.go:
    push ax
    call DrawSprite
.hide:
    pop  bx
    pop  ax
    ret

; =====================================================================
; MODULE 10 (rest): rectangle overlap
; =====================================================================

; ---------------------------------------------------------------------
; RectOverlap(x1,y1,w1,h1, x2,y2,w2,h2)
; Inputs  : [bp+18]=x1 [bp+16]=y1 [bp+14]=w1 [bp+12]=h1
;           [bp+10]=x2 [bp+8]=y2  [bp+6]=w2  [bp+4]=h2   (signed)
; Outputs : AX = 1 overlap, 0 not      Changes: AX only; ret 16
; ---------------------------------------------------------------------
RectOverlap:
    push bp
    mov  bp, sp
    push bx
    mov  ax, [bp+18]                ; x1 < x2 + w2 ?
    mov  bx, [bp+10]
    add  bx, [bp+6]
    cmp  ax, bx
    jge near .no
    mov  ax, [bp+10]                ; x2 < x1 + w1 ?
    mov  bx, [bp+18]
    add  bx, [bp+14]
    cmp  ax, bx
    jge near .no
    mov  ax, [bp+16]                ; y1 < y2 + h2 ?
    mov  bx, [bp+8]
    add  bx, [bp+4]
    cmp  ax, bx
    jge near .no
    mov  ax, [bp+8]                 ; y2 < y1 + h1 ?
    mov  bx, [bp+16]
    add  bx, [bp+12]
    cmp  ax, bx
    jge near .no
    mov  ax, 1
    jmp  near .out
.no:
    xor  ax, ax
.out:
    pop  bx
    pop  bp
    ret  16

; ---------------------------------------------------------------------
; HeroHitsBox(x, y, w, h)
; Purpose : does Mario's hitbox (12 wide, 16/32 high) overlap a WORLD box?
; Inputs  : [bp+10]=x [bp+8]=y [bp+6]=w [bp+4]=h
; Outputs : AX = 1 / 0        Changes: AX only; ret 8
; ---------------------------------------------------------------------
HeroHitsBox:
    push bp
    mov  bp, sp
    push bx
    push cx
    call GetHeroHeight
    mov  bx, ax
    mov  cx, [hero_yw]
    sub  cx, ax                     ; CX = top of Mario
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    push ax                         ; x1
    push cx                         ; y1
    push word 12                    ; w1
    push bx                         ; h1
    push word [bp+10]
    push word [bp+8]
    push word [bp+6]
    push word [bp+4]
    call RectOverlap
    pop  cx
    pop  bx
    pop  bp
    ret  8

; =====================================================================
; MODULE 12: blocks, coins, mushroom
; =====================================================================

; ---------------------------------------------------------------------
; SetTile(col, row, code)
; Purpose : write one tile of the WORKING map (original never touched)
; Inputs  : [bp+8]=column [bp+6]=row [bp+4]=code (out of range: ignored)
; Changes : none (preserved); ret 6
; ---------------------------------------------------------------------
SetTile:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    cmp  word [bp+8], MAP_W
    jae near .done
    mov  ax, [bp+6]
    cmp  ax, MAP_H
    jae near .done
    mov  cx, ax
    shl  ax, 6
    shl  cx, 2
    sub  ax, cx                     ; row*60
    add  ax, [bp+8]
    mov  bx, ax
    mov  al, [bp+4]
    mov  [work_map+bx], al
.done:
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  6

; ---------------------------------------------------------------------
; HandleHeadHit
; Purpose : Section 5.9, using head_hit/col/row from MoveHeroY.
;           Brick: Small nothing; Super breaks it (+50).
;           ? coin: empty block, coin pops out (+200, coins+1).
;           ? mushroom: empty block, mushroom spawns on top.
; Changes : none (preserved)
; ---------------------------------------------------------------------
HandleHeadHit:
    push ax
    push bx
    push cx
    cmp  byte [head_hit], 0
    je near .done
    mov  byte [head_hit], 0
    mov  bx, [head_col]
    mov  cx, [head_row]
    mov  ax, bx
    shl  ax, 4
    push ax
    mov  ax, cx
    shl  ax, 4
    push ax
    call GetTile                    ; AX = tile code that was hit
    cmp  ax, TILE_BRICK
    je near .brick
    cmp  ax, TILE_QCOIN
    je near .coin
    cmp  ax, TILE_QMUSH
    je near .mush
    jmp  near .done
.brick:
    cmp  byte [hero_form], 0
    je near .done                      ; Small Mario: the brick stays
    push bx
    push cx
    push word TILE_SKY              ; brick destroyed
    call SetTile
    push word 50
    call AddScore
    push word 50
    call PopupHero
    SND  5000, 3
    jmp  near .done
.coin:
    push bx
    push cx
    push word TILE_EMPTY
    call SetTile
    call AddCoin
    mov  ax, bx                     ; coin pop-up effect
    shl  ax, 4
    mov  [fx_x], ax
    mov  ax, cx
    shl  ax, 4
    sub  ax, 16
    mov  [fx_y], ax
    mov  byte [fx_t], FX_LEN
    jmp  near .done
.mush:
    push bx
    push cx
    push word TILE_EMPTY
    call SetTile
    push bx
    push cx
    call SpawnMushroom
.done:
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; CollectMapCoins
; Purpose : every coin tile overlapping Mario's hitbox is collected:
;           tile becomes sky, AddCoin (+200, coins+1)
; Changes : none (preserved)
; ---------------------------------------------------------------------
CollectMapCoins:
    push ax
    push bx
    push dx
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    shr  ax, 4
    mov  [t_c0], ax                 ; first column touched
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    shr  ax, 4
    mov  [t_c1], ax                 ; last column touched
    mov  bx, [hero_yw]
    dec  bx
    sar  bx, 4
    mov  [t_r1], bx                 ; last row touched
    call GetHeroHeight
    mov  bx, [hero_yw]
    sub  bx, ax
    sar  bx, 4                      ; BX = first row touched
.row:
    mov  dx, [t_c0]
.col:
    mov  ax, dx
    shl  ax, 4
    push ax
    mov  ax, bx
    shl  ax, 4
    push ax
    call GetTile
    cmp  ax, TILE_COIN
    jne near .next
    push dx
    push bx
    push word TILE_SKY
    call SetTile
    call AddCoin
.next:
    inc  dx
    cmp  dx, [t_c1]
    jle near .col
    inc  bx
    cmp  bx, [t_r1]
    jle near .row
    pop  dx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; SpawnMushroom(col, row)
; Purpose : put a mushroom on top of the block at (col,row), moving right
; Inputs  : [bp+6]=column [bp+4]=row of the block
; Changes : none (preserved); ret 4
; ---------------------------------------------------------------------
SpawnMushroom:
    push bp
    mov  bp, sp
    push ax
    push bx
    xor  bx, bx
.find:
    cmp  word [mush_tab+bx], 0
    je near .got
    add  bx, MUSH_REC
    cmp  bx, MUSH_COUNT*MUSH_REC
    jb near .find
    jmp  near .done                      ; table full
.got:
    mov  word [mush_tab+bx], 1      ; +0 active
    mov  ax, [bp+6]
    shl  ax, 4
    mov  [mush_tab+bx+2], ax        ; +2 world x
    mov  ax, [bp+4]
    shl  ax, 4
    mov  [mush_tab+bx+4], ax        ; +4 feet y = top edge of the block
    mov  word [mush_tab+bx+6], 0    ; +6 y fraction
    mov  word [mush_tab+bx+8], 0    ; +8 vy (8.8)
    mov  word [mush_tab+bx+10], 1   ; +10 direction
.done:
    pop  bx
    pop  ax
    pop  bp
    ret  4

; ---------------------------------------------------------------------
; UpdateMushrooms
; Purpose : each active mushroom: move 1 px/frame, turn at walls, gravity
;           and landing, removed in a pit or far left of the camera,
;           collected on overlap with Mario (+1000, Small -> Super).
; Changes : none (preserved)
; ---------------------------------------------------------------------
UpdateMushrooms:
    push ax
    push bx
    push cx
    push dx
    xor  bx, bx
.next:
    cmp  word [mush_tab+bx], 0
    je near .skip
    mov  ax, [mush_tab+bx+10]       ; horizontal move and wall turn
    add  [mush_tab+bx+2], ax
    mov  cx, [mush_tab+bx+2]
    test ax, ax
    js near .edge
    add  cx, 15
.edge:
    mov  dx, [mush_tab+bx+4]
    sub  dx, 8                      ; middle of the body
    push cx
    push dx
    call IsSolid
    test ax, ax
    jz near .vert
    mov  ax, [mush_tab+bx+10]       ; wall: undo the step, turn around
    sub  [mush_tab+bx+2], ax
    neg  ax
    mov  [mush_tab+bx+10], ax
.vert:
    mov  ax, [mush_tab+bx+8]        ; gravity, 8.8
    add  ax, GRAVITY
    cmp  ax, MAX_FALL
    jle near .vs
    mov  ax, MAX_FALL
.vs:
    mov  [mush_tab+bx+8], ax
    mov  cx, ax
    sar  cx, 8
    xor  ah, ah
    add  ax, [mush_tab+bx+6]
    mov  dx, ax
    shr  dx, 8
    and  ax, 0FFh
    mov  [mush_tab+bx+6], ax
    add  cx, dx
    add  [mush_tab+bx+4], cx
    mov  ax, [mush_tab+bx+2]        ; landing: left foot, then right foot
    add  ax, 2
    push ax
    push word [mush_tab+bx+4]
    call IsSolid
    test ax, ax
    jnz near .land
    mov  ax, [mush_tab+bx+2]
    add  ax, 13
    push ax
    push word [mush_tab+bx+4]
    call IsSolid
    test ax, ax
    jz near .air
.land:
    mov  ax, [mush_tab+bx+4]
    and  ax, 0FFF0h                 ; stand on top of the tile
    mov  [mush_tab+bx+4], ax
    mov  word [mush_tab+bx+6], 0
    mov  word [mush_tab+bx+8], 0
.air:
    cmp  word [mush_tab+bx+4], 208  ; pit
    jg near .kill
    mov  ax, [camera_x]             ; far left of the camera
    sub  ax, 32
    cmp  [mush_tab+bx+2], ax
    jl near .kill
    push word [mush_tab+bx+2]       ; collected by Mario?
    mov  ax, [mush_tab+bx+4]
    sub  ax, 16
    push ax
    push word 16
    push word 16
    call HeroHitsBox
    test ax, ax
    jz near .skip
    call CollectMushroom
.kill:
    mov  word [mush_tab+bx], 0
.skip:
    add  bx, MUSH_REC
    cmp  bx, MUSH_COUNT*MUSH_REC
    jb near .next
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; CollectMushroom : +1000. Small becomes Super (HP 2). Already Super:
;                   points only. Feet stay fixed (top = feet - height).
; ---------------------------------------------------------------------
CollectMushroom:
    push word 1000
    call AddScore
    push word 1000
    call PopupHero
    SND  800, 6
    cmp  byte [hero_form], 0
    jne near .done
    mov  byte [hero_form], 1
    mov  byte [hero_hp], 2
.done:
    ret

; ---------------------------------------------------------------------
; ClearMushrooms : deactivate every mushroom and the coin pop-up
;                  (REP STOSB)       Changes: none (preserved)
; ---------------------------------------------------------------------
ClearMushrooms:
    push ax
    push cx
    push di
    push es
    push ds
    pop  es
    mov  di, mush_tab
    mov  cx, MUSH_COUNT*MUSH_REC
    xor  al, al
    cld
    rep  stosb
    mov  byte [fx_t], 0
    pop  es
    pop  di
    pop  cx
    pop  ax
    ret

; ---------------------------------------------------------------------
; UpdateEffects / DrawEffects : coin pop-up above a hit ? block
; ---------------------------------------------------------------------
UpdateEffects:
    cmp  byte [fx_t], 0
    je near .no
    dec  byte [fx_t]
.no:
    ret

DrawEffects:
    push ax
    push bx
    cmp  byte [fx_t], 0
    je near .done
    mov  ax, [fx_x]
    sub  ax, [camera_x]
    push ax                         ; x
    xor  bx, bx
    mov  bl, [fx_t]
    mov  ax, FX_LEN
    sub  ax, bx
    shl  ax, 1                      ; rises 2 px per frame
    mov  bx, [fx_y]
    sub  bx, ax
    push bx                         ; y
    push word spr_coin
    push word 0
    call DrawSprite
.done:
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; DrawMushrooms : draw every active mushroom on screen (-16 < sx < 320)
; ---------------------------------------------------------------------
DrawMushrooms:
    push ax
    push bx
    xor  bx, bx
.next:
    cmp  word [mush_tab+bx], 0
    je near .skip
    mov  ax, [mush_tab+bx+2]
    sub  ax, [camera_x]             ; screen_x = world_x - camera_x
    cmp  ax, -16
    jle near .skip
    cmp  ax, 320
    jge near .skip
    push ax
    mov  ax, [mush_tab+bx+4]
    sub  ax, 16                     ; sprite top = feet - 16
    push ax
    push word spr_mushroom
    push word 0
    call DrawSprite
.skip:
    add  bx, MUSH_REC
    cmp  bx, MUSH_COUNT*MUSH_REC
    jb near .next
    pop  bx
    pop  ax
    ret


; ---------------------------------------------------------------------
; AddPopupAt(value, x, y)
; Purpose : start a floating score number at WORLD position (x,y)
; Inputs  : [bp+8]=value [bp+6]=x [bp+4]=y   Changes: none; ret 6
; ---------------------------------------------------------------------
AddPopupAt:
    push bp
    mov  bp, sp
    push ax
    push bx
    mov  bx, [pop_next]
    mov  word [popup_tab+bx], POP_LEN
    mov  ax, [bp+6]
    mov  [popup_tab+bx+2], ax
    mov  ax, [bp+4]
    mov  [popup_tab+bx+4], ax
    mov  ax, [bp+8]
    mov  [popup_tab+bx+6], ax
    add  bx, POP_REC
    cmp  bx, POP_COUNT*POP_REC
    jb near .s
    xor  bx, bx
.s: mov  [pop_next], bx
    pop  bx
    pop  ax
    pop  bp
    ret  6

; PopupHero(value) : pop-up just above Mario's head.  [bp+4]=value; ret 2
PopupHero:
    push bp
    mov  bp, sp
    push ax
    push bx
    call GetHeroHeight
    mov  bx, [hero_yw]
    sub  bx, ax
    sub  bx, 10
    push word [bp+4]
    push word [hero_xw]
    push bx
    call AddPopupAt
    pop  bx
    pop  ax
    pop  bp
    ret  2

; UpdatePopups : count timers down; numbers rise 1 px every 2nd frame
UpdatePopups:
    push ax
    push bx
    xor  bx, bx
.n:
    cmp  word [popup_tab+bx], 0
    je near .s
    dec  word [popup_tab+bx]
    mov  ax, [popup_tab+bx]
    test ax, 1
    jz near .s
    dec  word [popup_tab+bx+4]
.s:
    add  bx, POP_REC
    cmp  bx, POP_COUNT*POP_REC
    jb near .n
    pop  bx
    pop  ax
    ret

; DrawPopups : draw every live pop-up (variable number of digits)
DrawPopups:
    push ax
    push bx
    push cx
    xor  bx, bx
.n:
    cmp  word [popup_tab+bx], 0
    je near .s
    mov  ax, [popup_tab+bx+2]
    sub  ax, [camera_x]
    push ax                         ; x
    push word [popup_tab+bx+4]      ; y
    mov  ax, [popup_tab+bx+6]
    push ax                         ; value (low word)
    push word 0                     ; high word
    mov  cx, 4
    cmp  ax, 1000
    jae near .d
    mov  cx, 3
    cmp  ax, 100
    jae near .d
    mov  cx, 2
.d:
    push cx                         ; digits
    push word C_WHITE
    call DrawNum32
.s:
    add  bx, POP_REC
    cmp  bx, POP_COUNT*POP_REC
    jb near .n
    pop  cx
    pop  bx
    pop  ax
    ret

; ClearPopups : remove all pop-ups (REP STOSB)
ClearPopups:
    push ax
    push cx
    push di
    push es
    push ds
    pop  es
    mov  di, popup_tab
    mov  cx, POP_COUNT*POP_REC
    xor  al, al
    cld
    rep  stosb
    mov  word [pop_next], 0
    pop  es
    pop  di
    pop  cx
    pop  ax
    ret

; ---- hero ----
hero_xw         dw START_X
hero_xf         dw 0
hero_vx         dw 0                ; signed 8.8
hero_yw         dw START_FEET       ; FEET position
hero_yf         dw 0
hero_vy         dw 0                ; signed 8.8
hero_on_ground  db 0
hero_form       db 0                ; 0 Small, 1 Super
hero_hp         db 1
hero_invuln     dw 0
hero_stomp      dw 0
hero_dead       db 0
hero_flags      db 0
hero_hidden     db 0
hero_sprite     dw spr_small_stand
hero_prev_y     dw 0
head_hit        db 0
head_col        dw 0
head_row        dw 0
camera_x        dw 0
pose_table      dw spr_small_stand, spr_small_run, spr_small_jump
                dw spr_super_stand, spr_super_run, spr_super_jump

mush_tab        times MUSH_COUNT*MUSH_REC db 0

pop_next        dw 0
popup_tab       times POP_COUNT*POP_REC db 0
