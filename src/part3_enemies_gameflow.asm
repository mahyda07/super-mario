; =====================================================================
; PART 3 - ENEMIES & GAME FLOW
; Owner   : Member 3   (write your name here)
; Contains: Modules 11 (enemies, shells), 14, 15 (states, screens, death, win, restart, sound, hi-score); data: enemy table, state tables, strings
; Part of the single program built from src/mario.asm (see README.md).
; Do NOT add org/bits/cpu here; do NOT reorder includes in mario.asm.
; =====================================================================

; =====================================================================
; MODULE 11: enemies and shells
; =====================================================================

; ---------------------------------------------------------------------
; ResetEnemies : restore every enemy from enemy_init (REP MOVSB)
; ---------------------------------------------------------------------
ResetEnemies:
    push cx
    push si
    push di
    push es
    push ds
    pop  es
    mov  si, enemy_init
    mov  di, enemy_tab
    mov  cx, ENEMY_COUNT*ENEMY_REC
    cld
    rep  movsb
    pop  es
    pop  di
    pop  si
    pop  cx
    ret

; ---------------------------------------------------------------------
; GetEnemySpeed(offset)
; Purpose : horizontal speed (positive 8.8) for a record's type/state
; Inputs  : [bp+4] = record offset     Outputs: AX    ret 2
; ---------------------------------------------------------------------
GetEnemySpeed:
    push bp
    mov  bp, sp
    push bx
    mov  bx, [bp+4]
    mov  ax, SPD_GOOMBA
    cmp  EN_TYPE, T_GOOMBA
    je near .out
    mov  ax, SPD_KOOPA
    cmp  EN_STATE, ST_SLIDE
    jne near .out
    mov  ax, SPD_SHELL
.out:
    pop  bx
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; EnemyHitsOther(offset, state_mask)
; Purpose : find another live enemy whose 16x16 box overlaps this one and
;           whose state bit is set in the mask
; Inputs  : [bp+6] = record offset  [bp+4] = mask (bit n = state n)
; Outputs : AX = offset of the first hit, or 0FFFFh     ret 4
; ---------------------------------------------------------------------
EnemyHitsOther:
    push bp
    mov  bp, sp
    push bx
    push cx
    push si
    mov  bx, [bp+6]
    xor  si, si
.next:
    cmp  si, bx                     ; never test against itself
    je near .skip
    cmp  word [enemy_tab+si+E_TYPE], 0
    je near .skip
    mov  cx, [enemy_tab+si+E_STATE]
    mov  ax, 1
    shl  ax, cl                     ; bit for that state
    test ax, [bp+4]
    jz near .skip
    push word [enemy_tab+bx+E_X]    ; box 1: this enemy
    mov  ax, [enemy_tab+bx+E_Y]
    sub  ax, 16
    push ax
    push word 16
    push word 16
    push word [enemy_tab+si+E_X]    ; box 2: the other one
    mov  ax, [enemy_tab+si+E_Y]
    sub  ax, 16
    push ax
    push word 16
    push word 16
    call RectOverlap
    test ax, ax
    jnz near .hit
.skip:
    add  si, ENEMY_REC
    cmp  si, ENEMY_COUNT*ENEMY_REC
    jb near .next
    mov  ax, 0FFFFh
    jmp  near .out
.hit:
    mov  ax, si
.out:
    pop  si
    pop  cx
    pop  bx
    pop  bp
    ret  4

; ---------------------------------------------------------------------
; UpdateEnemies : call UpdateOneEnemy for every record (indexed loop)
; ---------------------------------------------------------------------
UpdateEnemies:
    push bx
    xor  bx, bx
.next:
    push bx
    call UpdateOneEnemy
    add  bx, ENEMY_REC
    cmp  bx, ENEMY_COUNT*ENEMY_REC
    jb near .next
    pop  bx
    ret

; ---------------------------------------------------------------------
; UpdateOneEnemy(offset)
; Purpose : activation, flat timer, grace timer, horizontal move with
;           wall / ledge / enemy turning, sliding-shell kills (+500),
;           gravity and landing, removal (pit or far left of the camera)
; Inputs  : [bp+4] = record offset      Changes: none (preserved); ret 2
; ---------------------------------------------------------------------
UpdateOneEnemy:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    mov  bx, [bp+4]
    cmp  EN_TYPE, 0
    je near .done
    cmp  EN_STATE, ST_WAIT
    jne near .active
    mov  ax, EN_X                   ; waits until within one tile of screen
    sub  ax, [camera_x]
    cmp  ax, SCREEN_W+TILE_SIZE
    jge near .done
    mov  EN_STATE, ST_WALK
.active:
    cmp  EN_STATE, ST_FLAT
    jne near .notflat
    dec  EN_TMR                     ; flat Goomba: ~1 s then removed
    jnz near .done
    mov  EN_TYPE, 0
    jmp  near .done
.notflat:
    cmp  EN_TMR, 0                  ; kick grace countdown
    je near .timerok
    dec  EN_TMR
.timerok:
    cmp  EN_STATE, ST_WALK
    je near .hmove
    cmp  EN_STATE, ST_SLIDE
    jne near .grav                      ; stationary shell: no horizontal move
.hmove:
    push bx
    call GetEnemySpeed              ; AX = 8.8 speed
    mov  cl, ah                     ; CL = whole pixels
    xor  ah, ah                     ; AX = fraction
    add  ax, EN_XF
    mov  dx, ax
    shr  dx, 8                      ; carry into whole part
    and  ax, 0FFh
    mov  EN_XF, ax
    xor  ch, ch
    add  cx, dx                     ; CX = step magnitude
    cmp  EN_DIR, 0
    jge near .pos
    neg  cx
.pos:
    add  EN_X, cx
    mov  ax, EN_X                   ; leading edge x
    cmp  EN_DIR, 0
    jl near .lead
    add  ax, 15
.lead:
    mov  dx, EN_Y
    sub  dx, 8                      ; middle of the body
    push ax
    push dx
    call IsSolid
    test ax, ax
    jnz near .blocked                   ; wall: undo step and turn
    cmp  EN_STATE, ST_WALK
    jne near .afterh                    ; sliding shell: wall test only
    cmp  EN_TYPE, T_KOOPA           ; Koopa turns at platform edges
    jne near .enemies
    cmp  EN_VY, 0
    jne near .enemies                   ; only when standing on ground
    mov  ax, EN_X
    cmp  EN_DIR, 0
    jl near .lead2
    add  ax, 15
.lead2:
    mov  dx, EN_Y
    inc  dx                         ; tile just under the leading foot
    push ax
    push dx
    call IsSolid
    test ax, ax
    jz near .blocked                   ; no floor ahead: turn
.enemies:
    push bx                         ; walking enemies turn at each other
    push word STATES_ALIVE
    call EnemyHitsOther
    cmp  ax, 0FFFFh
    je near .afterh
.blocked:
    sub  EN_X, cx                   ; undo the step
    neg  EN_DIR                     ; and turn around
.afterh:
    cmp  EN_STATE, ST_SLIDE
    jne near .grav
.kill:                              ; sliding shell removes everything it hits
    push bx
    push word STATES_ALIVE
    call EnemyHitsOther
    cmp  ax, 0FFFFh
    je near .grav
    mov  si, ax
    mov  word [enemy_tab+si+E_TYPE], 0
    push word 500
    call AddScore
    push word 500                   ; pop-up above the victim
    push word [enemy_tab+si+E_X]
    mov  ax, [enemy_tab+si+E_Y]
    sub  ax, 24
    push ax
    call AddPopupAt
    jmp  near .kill
.grav:
    mov  ax, EN_VY                  ; gravity, 8.8, capped at MAX_FALL
    add  ax, GRAVITY
    cmp  ax, MAX_FALL
    jle near .vs
    mov  ax, MAX_FALL
.vs:
    mov  EN_VY, ax
    mov  cx, ax
    sar  cx, 8
    xor  ah, ah
    add  ax, EN_YF
    mov  dx, ax
    shr  dx, 8
    and  ax, 0FFh
    mov  EN_YF, ax
    add  cx, dx
    add  EN_Y, cx
    mov  ax, EN_X                   ; landing: left foot, then right foot
    add  ax, 2
    push ax
    push EN_Y
    call IsSolid
    test ax, ax
    jnz near .land
    mov  ax, EN_X
    add  ax, 13
    push ax
    push EN_Y
    call IsSolid
    test ax, ax
    jz near .air
.land:
    mov  ax, EN_Y
    and  ax, 0FFF0h                 ; stand on top of the tile
    mov  EN_Y, ax
    mov  EN_YF, 0
    mov  EN_VY, 0
.air:
    cmp  EN_Y, 208                  ; fell below the map
    jg near .remove
    mov  ax, [camera_x]             ; far to the left of the camera
    sub  ax, 32
    cmp  EN_X, ax
    jl near .remove
    jmp  near .done
.remove:
    mov  EN_TYPE, 0
.done:
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; ResolveEnemies : ResolveOneEnemy for every record (frame step 5)
; ---------------------------------------------------------------------
ResolveEnemies:
    push bx
    xor  bx, bx
.next:
    push bx
    call ResolveOneEnemy
    add  bx, ENEMY_REC
    cmp  bx, ENEMY_COUNT*ENEMY_REC
    jb near .next
    pop  bx
    ret

; ---------------------------------------------------------------------
; ResolveOneEnemy(offset)
; Purpose : Mario against one enemy, in the order of Section 5.6:
;           stomp (chain points, bounce) -> kick a stationary shell ->
;           hurt Mario (unless invulnerable)
; Inputs  : [bp+4] = record offset      Changes: none (preserved); ret 2
; ---------------------------------------------------------------------
ResolveOneEnemy:
    push bp
    mov  bp, sp
    push ax
    push bx
    mov  bx, [bp+4]
    cmp  byte [hero_dead], 0
    jne near .done
    cmp  EN_TYPE, 0
    je near .done
    mov  ax, EN_STATE
    cmp  ax, ST_WAIT
    je near .done
    cmp  ax, ST_FLAT
    je near .done                      ; flat Goomba is harmless
    cmp  ax, ST_WALK
    je near .test
    cmp  EN_TMR, 0                  ; shell in kick grace ignores Mario
    jne near .done
.test:
    push EN_X
    mov  ax, EN_Y
    sub  ax, 16
    push ax
    push word 16
    push word 16
    call HeroHitsBox
    test ax, ax
    jz near .done
    cmp  word [hero_vy], 0          ; STOMP test: moving down and the
    jle near .side                      ; previous feet above the upper half
    mov  ax, EN_Y
    sub  ax, 8
    cmp  [hero_prev_y], ax
    jg near .side
    mov  ax, EN_STATE               ; ---- it is a stomp
    cmp  ax, ST_SHELL
    je near .kickstomp
    cmp  ax, ST_SLIDE
    je near .stopshell
    cmp  EN_TYPE, T_GOOMBA
    jne near .koopa
    mov  EN_STATE, ST_FLAT          ; Goomba flattens for ~1 s
    mov  EN_TMR, FLAT_TIME
    jmp  near .award
.koopa:
    mov  EN_STATE, ST_SHELL         ; Koopa becomes a stationary shell
    mov  EN_TMR, GRACE_TIME
    jmp  near .award
.stopshell:
    mov  EN_STATE, ST_SHELL         ; sliding shell stops
    mov  EN_TMR, GRACE_TIME
.award:
    call AwardStomp                 ; chain table 100,200,400,...
    jmp  near .bounce
.kickstomp:
    push bx
    call KickShell                  ; +400, no chain points
.bounce:
    mov  word [hero_vy], STOMP_BOUNCE
    cmp  byte [key_state+SC_SPACE], 0
    je near .b2
    mov  word [hero_vy], STOMP_BOUNCE_HI    ; Space held = higher bounce
.b2:
    mov  byte [hero_on_ground], 0
    jmp  near .done
.side:                              ; side or bottom contact
    cmp  EN_STATE, ST_SHELL
    jne near .hurt
    push bx                         ; stationary shell touched: kick it
    call KickShell
    jmp  near .done
.hurt:
    cmp  word [hero_invuln], 0      ; invulnerable: nothing happens
    jne near .done
    call HurtMario
.done:
    pop  bx
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; KickShell(offset)
; Purpose : stationary shell slides away from Mario: +400, state SLIDE,
;           8-frame grace so the kick itself cannot hurt Mario
; Inputs  : [bp+4] = record offset      Changes: none (preserved); ret 2
; ---------------------------------------------------------------------
KickShell:
    push bp
    mov  bp, sp
    push ax
    push bx
    mov  bx, [bp+4]
    mov  EN_DIR, 1                  ; Mario left of the shell: slide right
    mov  ax, [hero_xw]
    cmp  ax, EN_X
    jl near .go
    mov  EN_DIR, -1                 ; otherwise slide left
.go:
    mov  EN_STATE, ST_SLIDE
    mov  EN_TMR, GRACE_TIME
    push word 400
    call AddScore
    push word 400
    call PopupHero
    SND  2500, 3
    pop  bx
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; AwardStomp : points from the stomp chain word table, indexed by
;              hero_stomp. 11th stomp and later: 1-UP. hero_stomp is
;              reset to 0 when Mario lands (MoveHeroY).
; ---------------------------------------------------------------------
AwardStomp:
    push ax
    push bx
    mov  bx, [hero_stomp]
    cmp  bx, 10
    jae near .oneup
    shl  bx, 1                      ; word table: index * 2
    mov  ax, [stomp_table+bx]
    push ax
    call AddScore
    push ax
    call PopupHero
    SND  1500, 3
    jmp  near .inc
.oneup:
    call AddLife
.inc:
    cmp  word [hero_stomp], 255
    jae near .done
    inc  word [hero_stomp]
.done:
    pop  bx
    pop  ax
    ret

; ---------------------------------------------------------------------
; HurtMario (Section 5.7) : Super -> Small + 2 s invulnerable (feet stay
;           fixed). Small -> dies.
; ---------------------------------------------------------------------
HurtMario:
    SND  6000, 8
    cmp  byte [hero_form], 0
    je near .die
    mov  byte [hero_form], 0
    mov  byte [hero_hp], 1
    mov  word [hero_invuln], INVULN_TIME
    ret
.die:
    mov  byte [hero_hp], 0
    mov  byte [hero_dead], 1
    ret

; ---------------------------------------------------------------------
; DrawEnemies : draw each live enemy on screen (-16 < screen_x < 320).
;               Goomba mirrors every 8 frames (walk animation).
; ---------------------------------------------------------------------
DrawEnemies:
    push ax
    push bx
    push cx
    xor  bx, bx
.next:
    cmp  EN_TYPE, 0
    je near .skip
    mov  ax, EN_X
    sub  ax, [camera_x]             ; screen_x = world_x - camera_x
    cmp  ax, -16
    jle near .skip
    cmp  ax, SCREEN_W
    jge near .skip
    push ax                         ; x
    mov  cx, EN_Y
    sub  cx, 16                     ; top = feet - 16
    push cx                         ; y
    xor  ax, ax                     ; AX = flags
    mov  cx, spr_goomba_flat
    cmp  EN_STATE, ST_FLAT
    je near .go
    mov  cx, spr_shell
    cmp  EN_STATE, ST_SHELL
    je near .go
    cmp  EN_STATE, ST_SLIDE
    je near .go
    cmp  EN_TYPE, T_KOOPA
    je near .koopa
    mov  cx, spr_goomba
    mov  ax, [frame_ctr]
    shr  ax, 3
    and  ax, 1                      ; SPR_MIRROR every 8 frames
    jmp  near .go
.koopa:
    mov  cx, spr_koopa
    cmp  EN_DIR, 0
    jl near .go
    mov  ax, SPR_MIRROR
.go:
    push cx
    push ax
    call DrawSprite
.skip:
    add  bx, ENEMY_REC
    cmp  bx, ENEMY_COUNT*ENEMY_REC
    jb near .next
    pop  cx
    pop  bx
    pop  ax
    ret

; =====================================================================
; MODULES 14 and 15: game states, screens, death, win, restart
; Frame handlers are called only by the dispatcher in `start`, which
; holds no live registers (documented exception to "preserve registers").
; =====================================================================

NopHandler:
    ret

; ---------------------------------------------------------------------
; ClearKeyHits : zero the 128-byte key_hit table (REP STOSB) so a press
;                from the previous screen cannot trigger the next one
; ---------------------------------------------------------------------
ClearKeyHits:
    push ax
    push cx
    push di
    push es
    push ds
    pop  es
    mov  di, key_hit
    mov  cx, 128
    xor  al, al
    cld
    rep  stosb
    pop  es
    pop  di
    pop  cx
    pop  ax
    ret

; ---------------------------------------------------------------------
; SetState(new_state)
; Purpose : change game state, clear stale key presses, run the entry
;           action of the new state through enter_table
; Inputs  : [bp+4] = GS_xxx (0..8)     Changes: none (preserved); ret 2
; ---------------------------------------------------------------------
SetState:
    push bp
    mov  bp, sp
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    mov  bx, [bp+4]
    mov  [game_state], bl
    call ClearKeyHits
    shl  bx, 1
    call word [enter_table+bx]
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    pop  bp
    ret  2

; ---------------------------------------------------------------------
; ResetLevel : everything a new life needs: map (REP MOVSB), mushrooms,
;              enemies, Mario + camera, clock 300. Score/coins/lives kept.
; ---------------------------------------------------------------------
ResetLevel:
    call ResetMap
    call ClearMushrooms
    call ClearPopups
    call ResetEnemies
    call InitHero                   ; also camera_x = 0, Small, HP 1
    mov  byte [hero_hidden], 0
    mov  byte [sub_ticks], 0
    mov  word [game_time], LEVEL_TIME
    mov  byte [clock_running], 1
    ret

; ---------------------------------------------------------------------
; NewGame : score 0, coins 0, lives 3, then ResetLevel
; ---------------------------------------------------------------------
NewGame:
    call InitGameVars
    call ResetLevel
    ret

; ---------------------------------------------------------------------
; DrawGame : frame steps 9-10: clear buffer, draw map, items, enemies,
;            Mario, HUD, then copy to the screen
; ---------------------------------------------------------------------
DrawGame:
    call ClearFrame
    call DrawClouds                 ; parallax: half camera speed
    push word [camera_x]
    call DrawMap
    call DrawMushrooms
    call DrawEnemies
    call DrawEffects
    call DrawHero
    call DrawPopups                 ; score pop-ups above the action
    call DrawHUD
    call PresentFrame
    ret

; ---------------------------------------------------------------------
; DrawBox(x, y, w, h, border, fill) : rectangle with a 2 px border
; Inputs  : [bp+14]=x [bp+12]=y [bp+10]=w [bp+8]=h [bp+6]=border
;           [bp+4]=fill          Changes: none (preserved); ret 12
; ---------------------------------------------------------------------
DrawBox:
    push bp
    mov  bp, sp
    push ax
    RECT [bp+14], [bp+12], [bp+10], [bp+8], [bp+6]
    mov  ax, [bp+14]
    add  ax, 2
    push ax
    mov  ax, [bp+12]
    add  ax, 2
    push ax
    mov  ax, [bp+10]
    sub  ax, 4
    push ax
    mov  ax, [bp+8]
    sub  ax, 4
    push ax
    push word [bp+4]
    call FillRect
    pop  ax
    pop  bp
    ret  12

; ---------------------------------------------------------------------
; DrawCenter(y, string, colour, bold)
; Purpose : zero-terminated string centred horizontally; bold = 1 draws it
;           twice, 1 px apart
; Inputs  : [bp+10]=y [bp+8]=string [bp+6]=colour [bp+4]=bold
; Changes : none (preserved); ret 8
; ---------------------------------------------------------------------
DrawCenter:
    push bp
    mov  bp, sp
    push ax
    push bx
    push si
    mov  si, [bp+8]
    xor  bx, bx
.len:
    cmp  byte [si+bx], 0            ; find the string length
    je near .got
    inc  bx
    jmp  near .len
.got:
    shl  bx, 3                      ; 8 pixels per character
    mov  ax, SCREEN_W
    sub  ax, bx
    shr  ax, 1                      ; x = (320 - width) / 2
    push ax
    push word [bp+10]
    push word [bp+8]
    push word [bp+6]
    call DrawText
    cmp  word [bp+4], 0
    je near .done
    inc  ax
    push ax
    push word [bp+10]
    push word [bp+8]
    push word [bp+6]
    call DrawText
.done:
    pop  si
    pop  bx
    pop  ax
    pop  bp
    ret  8

; ---------------------------------------------------------------------
; CheckFlag : is Mario's hitbox touching a flag-pole tile? Samples the
;             left and right hitbox columns every 16 px of height.
; Outputs   : AX = 1 touching, 0 not      Changes: AX only
; ---------------------------------------------------------------------
CheckFlag:
    push bx
    push cx
    call GetHeroHeight              ; AX = height
    mov  cx, [hero_yw]
    mov  bx, cx
    dec  bx                         ; BX = bottom pixel row
    sub  cx, ax                     ; CX = top pixel row
.again:
    mov  ax, [hero_xw]
    add  ax, HB_LEFT
    push ax
    push bx
    call GetTile
    cmp  ax, TILE_FLAG
    je near .yes
    mov  ax, [hero_xw]
    add  ax, HB_RIGHT
    push ax
    push bx
    call GetTile
    cmp  ax, TILE_FLAG
    je near .yes
    cmp  bx, cx
    jle near .no                        ; reached the top: nothing touched
    sub  bx, 16
    cmp  bx, cx
    jge near .again
    mov  bx, cx                     ; last sample exactly at the top
    jmp  near .again
.yes:
    mov  ax, 1
    jmp  near .out
.no:
    xor  ax, ax
.out:
    pop  cx
    pop  bx
    ret

; ---------------------------------------------------------------------
; ENTRY ACTIONS (run once by SetState, which saves/restores registers)
; ---------------------------------------------------------------------
EnterTitle:
    mov  byte [hi_new], 0
    mov  byte [menu_sel], 0
    mov  byte [clock_running], 0
    ret

EnterPlaying:
    mov  byte [clock_running], 1
    ret

; EnterPause: freeze the clock, draw the PAUSED box over the picture that
; PlayFrame left in the frame buffer, then show it.
EnterPause:
    mov  byte [clock_running], 0
    BOX  80, 80, 160, 48, C_WHITE, C_BLACK
    CTR  92, s_paused, C_YELLOW, 1
    CTR  108, s_resume, C_WHITE, 0
    call PresentFrame
    ret

; EnterDying: Section 5.8 steps 1-2. Freeze the clock, jump pose, hop up
; ~48 px (enemy / time death) or just fall (pit death: top >= 192).
EnterDying:
    SND  9000, 14
    mov  byte [clock_running], 0
    mov  word [hero_invuln], 0
    mov  word [hero_vx], 0
    mov  word [hero_yf], 0
    mov  byte [hero_on_ground], 0
    mov  word [death_timer], DEATH_FRAMES
    call GetHeroHeight
    mov  bx, [hero_yw]
    sub  bx, ax                     ; BX = top of Mario
    mov  word [hero_vy], DEATH_HOP_V
    cmp  bx, 192
    jl near .go
    mov  word [hero_vy], 0          ; pit: no hop
.go:
    call SetPose                    ; on_ground = 0 -> jump pose
    ret

EnterLifeLost:
    mov  word [death_timer], LIFE_FRAMES
    ret

; EnterWin: Section 5.11 steps 1-2. Freeze clock, add flag points by the
; map row of Mario's bottom edge, snap Mario to the pole.
EnterWin:
    SND  700, 12
    mov  byte [clock_running], 0
    mov  ax, [hero_yw]
    dec  ax
    sar  ax, 4                      ; map row of the bottom edge
    test ax, ax
    jns near .p1
    xor  ax, ax
.p1:
    cmp  ax, 9
    jle near .p2
    mov  ax, 9
.p2:
    shl  ax, 1
    mov  bx, ax
    push word [flag_points+bx]      ; word table indexed by row
    call AddScore
    mov  word [hero_vx], 0
    mov  word [hero_vy], 0
    mov  word [hero_xf], 0
    mov  word [hero_yf], 0
    mov  word [hero_xw], WIN_X
    mov  word [hero_invuln], 0
    mov  byte [hero_on_ground], 1   ; stand pose while sliding
    and  byte [hero_flags], 0FEh    ; face right
    mov  byte [win_phase], 0
    call SetPose
    ret

; EnterLevelDone: remember the "before" score, add time_left x 50
EnterLevelDone:
    mov  ax, [score_lo]
    mov  [score_before_lo], ax
    mov  ax, [score_hi]
    mov  [score_before_hi], ax
    mov  ax, [game_time]
    mov  [time_left], ax
    mov  bx, 50
    mul  bx                         ; AX = time * 50 (max 15000)
    mov  [bonus], ax
    push ax
    call AddScore
    mov  byte [hi_new], 0
    call UpdateHiScore              ; save a new high score
    ret

; ---------------------------------------------------------------------
; FRAME HANDLERS (one call per timer tick, chosen by game_state)
; ---------------------------------------------------------------------

; TitleFrame : Up/Down move the highlight, Enter selects, Esc exits
TitleFrame:
    cmp  byte [key_hit+SC_UP], 0
    je near .nup
    mov  byte [key_hit+SC_UP], 0
    mov  byte [menu_sel], 0
.nup:
    cmp  byte [key_hit+SC_DOWN], 0
    je near .ndown
    mov  byte [key_hit+SC_DOWN], 0
    mov  byte [menu_sel], 1
.ndown:
    cmp  byte [key_hit+SC_ESC], 0
    jne near .exit
    cmp  byte [key_hit+SC_ENTER], 0
    je near .draw
    mov  byte [key_hit+SC_ENTER], 0
    cmp  byte [menu_sel], 0
    jne near .exit
    call NewGame                    ; START: fresh game from scratch
    push word GS_PLAYING
    call SetState
    ret
.exit:
    push word GS_EXIT
    call SetState
    ret
.draw:
    call DrawTitleScreen
    ret

; DrawTitleScreen : brick frame, title, menu with highlight, team line
DrawTitleScreen:
    push ax
    call ClearFrame
    RECT 0,   0,   320, 16,  C_BRICK
    RECT 0,   184, 320, 16,  C_BRICK
    RECT 0,   0,   16,  200, C_BRICK
    RECT 304, 0,   16,  200, C_BRICK
    RECT 16,  168, 288, 4,   C_GRASS
    RECT 16,  172, 288, 12,  C_DIRT
    CTR  36, s_title,  C_RED,   1
    CTR  52, s_engine, C_WHITE, 0
    CTR  72, s_hint,   C_WHITE, 0
    CTR  82, s_welcome, C_YELLOW, 0
    BOX  104, 96, 112, 52, C_WHITE, C_BLACK
    mov  ax, C_YELLOW               ; highlighted item is yellow
    cmp  byte [menu_sel], 0
    je near .s1
    mov  ax, C_WHITE
.s1:
    push word 128
    push word 106
    push word s_start
    push ax
    call DrawText
    mov  ax, C_WHITE
    cmp  byte [menu_sel], 1
    jne near .s2
    mov  ax, C_YELLOW
.s2:
    push word 128
    push word 126
    push word s_exit
    push ax
    call DrawText
    mov  ax, 106                    ; the '>' marker
    cmp  byte [menu_sel], 0
    je near .s3
    mov  ax, 126
.s3:
    push word 114
    push ax
    push word '>'
    push word C_YELLOW
    call DrawChar
    TXT  100, 154, s_hi, C_YELLOW   ; saved high score
    push word 172
    push word 154
    push word [hi_lo]
    push word [hi_hi]
    push word 6
    push word C_WHITE
    call DrawNum32
    CTR  174, s_team, C_WHITE, 0
    SPR  24, 152, spr_small_stand, 0
    SPR  280, 152, spr_goomba, 0
    call PresentFrame
    pop  ax
    ret

; PlayFrame : the 10 steps of Section 5.13 in order
PlayFrame:
    cmp  byte [key_hit+SC_P], 0     ; P -> PAUSED
    je near .nop
    push word GS_PAUSED
    call SetState
    ret
.nop:
    cmp  byte [key_hit+SC_ESC], 0   ; Esc -> TITLE
    je near .noesc
    push word GS_TITLE
    call SetState
    ret
.noesc:
    cmp  byte [key_hit+SC_U], 0     ; debug: Small <-> Super
    je near .d1
    mov  byte [key_hit+SC_U], 0
    call ToggleForm
.d1:
    cmp  byte [key_hit+SC_C], 0     ; debug: coins = 99
    je near .d2
    mov  byte [key_hit+SC_C], 0
    mov  word [coins], 99
.d2:
    cmp  byte [key_hit+SC_T], 0     ; debug: time = 5
    je near .d3
    mov  byte [key_hit+SC_T], 0
    mov  word [game_time], 5
.d3:
    mov  ax, [hero_yw]              ; feet before moving (stomp test)
    mov  [hero_prev_y], ax
    call UpdateHero                 ; steps 2-3
    call UpdateEnemies              ; step 4
    call UpdateMushrooms
    call HandleHeadHit              ; step 5
    call CollectMapCoins
    call ResolveEnemies
    call UpdateEffects              ; step 6 (the clock runs in TimerISR)
    call UpdatePopups
    cmp  byte [hero_dead], 0        ; step 7: damage / pit
    jne near .die
    cmp  word [game_time], 0        ;         time up
    je near .die
    call CheckFlag                  ;         flag pole
    test ax, ax
    jnz near .win
    call UpdateCamera               ; step 8
    call DrawGame                   ; steps 9-10
    ret
.die:
    push word GS_DYING
    call SetState
    ret
.win:
    push word GS_WIN
    call SetState
    ret

; PauseFrame : P resumes, Esc returns to the title; picture stays
PauseFrame:
    cmp  byte [key_hit+SC_P], 0
    je near .nop
    push word GS_PLAYING
    call SetState
    ret
.nop:
    cmp  byte [key_hit+SC_ESC], 0
    je near .done
    push word GS_TITLE
    call SetState
.done:
    ret

; DyingFrame : death animation without collisions; when it ends,
; lives - 1, then LIFE LOST or GAME OVER (Section 5.8)
DyingFrame:
    mov  ax, [hero_vy]
    add  ax, GRAVITY
    cmp  ax, MAX_FALL
    jle near .ok
    mov  ax, MAX_FALL
.ok:
    mov  [hero_vy], ax
    mov  bx, ax
    sar  bx, 8                      ; whole pixels
    xor  ah, ah                     ; AX = fraction
    add  ax, [hero_yf]
    mov  cx, ax
    shr  cx, 8
    and  ax, 0FFh
    mov  [hero_yf], ax
    add  bx, cx
    add  [hero_yw], bx              ; feet move, nothing blocks him
    call DrawGame
    dec  word [death_timer]
    jnz near .done
    dec  word [lives]
    jz near .over
    push word GS_LIFELOST
    call SetState
    ret
.over:
    push word GS_GAMEOVER
    call SetState
.done:
    ret

; LifeLostFrame : black screen, world name, Mario x lives, ~2 s, then
; ResetLevel and back to PLAYING
LifeLostFrame:
    RECT 0, 0, SCREEN_W, SCREEN_H, C_BLACK
    CTR  50, s_world_full, C_WHITE, 1
    SPR  128, 84, spr_small_stand, 0
    push word 160
    push word 88
    push word 'x'
    push word C_WHITE
    call DrawChar
    push word 172
    push word 88
    push word [lives]
    push word 0
    push word 2
    push word C_WHITE
    call DrawNum32
    CTR  130, s_livesleft, C_YELLOW, 0
    call PresentFrame
    dec  word [death_timer]
    jnz near .done
    call ResetLevel
    push word GS_PLAYING
    call SetState
.done:
    ret

; WinFrame : slide down the pole, then disappear for ~1 s, then
; LEVEL COMPLETE (Section 5.11 steps 2-4)
WinFrame:
    cmp  byte [win_phase], 0
    jne near .wait
    add  word [hero_yw], WIN_SLIDE
    cmp  word [hero_yw], FLAG_BASE_Y
    jl near .draw
    mov  word [hero_yw], FLAG_BASE_Y
    mov  byte [win_phase], 1
    mov  word [win_timer], WIN_WAIT
    mov  byte [hero_hidden], 1      ; Mario "enters the castle"
    jmp  near .draw
.wait:
    dec  word [win_timer]
    jnz near .draw
    push word GS_LEVELDONE
    call SetState
    ret
.draw:
    call DrawGame
    ret

; LevelDoneFrame : Figure 10 layout; Enter -> TITLE
LevelDoneFrame:
    cmp  byte [key_hit+SC_ENTER], 0
    je near .draw
    push word GS_TITLE
    call SetState
    ret
.draw:
    RECT 0, 0, SCREEN_W, SCREEN_H, C_BLACK
    BOX  32, 24, 256, 152, C_YELLOW, C_BLACK
    CTR  40, s_lvlcomp, C_YELLOW, 1
    CTR  54, s_welldone, C_WHITE, 0
    TXT  56, 70, s_score, C_WHITE
    push word 176
    push word 70
    push word [score_before_lo]
    push word [score_before_hi]
    push word 6
    push word C_WHITE
    call DrawNum32
    TXT  56, 86, s_coins, C_WHITE
    push word 176
    push word 86
    push word 'x'
    push word C_WHITE
    call DrawChar
    push word 184
    push word 86
    push word [coins]
    push word 0
    push word 2
    push word C_WHITE
    call DrawNum32
    TXT  56, 102, s_timeleft, C_WHITE
    push word 176
    push word 102
    push word [time_left]
    push word 0
    push word 3
    push word C_WHITE
    call DrawNum32
    TXT  204, 102, s_x50, C_WHITE
    TXT  56, 118, s_timebonus, C_WHITE
    push word 176
    push word 118
    push word '+'
    push word C_WHITE
    call DrawChar
    push word 184
    push word 118
    push word [bonus]
    push word 0
    push word 5
    push word C_WHITE
    call DrawNum32
    TXT  56, 134, s_finalscore, C_WHITE
    push word 176
    push word 134
    push word [score_lo]
    push word [score_hi]
    push word 6
    push word C_YELLOW
    call DrawNum32
    cmp  byte [hi_new], 0
    je near .nohi
    CTR  146, s_newhi, C_YELLOW, 1
.nohi:
    CTR  160, s_entercont, C_GRASS, 0
    call PresentFrame
    ret

; GameOverFrame : Figure 11 layout + high score; Enter -> TITLE
GameOverFrame:
    cmp  byte [key_hit+SC_ENTER], 0
    je near .draw
    push word GS_TITLE
    call SetState
    ret
.draw:
    RECT 0, 0, SCREEN_W, SCREEN_H, C_BLACK
    BOX  48, 28, 224, 140, C_RED, C_BLACK
    CTR  40, s_gameover, C_RED, 1
    CTR  60, s_tryagain, C_YELLOW, 0
    TXT  72, 84, s_final, C_WHITE
    push word 176
    push word 84
    push word [score_lo]
    push word [score_hi]
    push word 6
    push word C_WHITE
    call DrawNum32
    TXT  72, 100, s_coins2, C_YELLOW
    push word 128
    push word 100
    push word [coins]
    push word 0
    push word 2
    push word C_YELLOW
    call DrawNum32
    TXT  168, 100, s_time2, C_YELLOW
    push word 216
    push word 100
    push word [game_time]
    push word 0
    push word 3
    push word C_YELLOW
    call DrawNum32
    TXT  72, 116, s_hi, C_YELLOW
    push word 176
    push word 116
    push word [hi_lo]
    push word [hi_hi]
    push word 6
    push word C_WHITE
    call DrawNum32
    cmp  byte [hi_new], 0
    je near .nohi
    CTR  130, s_newhi, C_YELLOW, 1
.nohi:
    CTR  148, s_pressenter, C_GRASS, 0
    call PresentFrame
    ret

; =====================================================================
; DELUXE EXTRAS: sound, high score file, pop-ups, clouds, tile detail
; =====================================================================

; ---------------------------------------------------------------------
; PlaySound(divisor, frames)
; Purpose : start a PC-speaker tone (PIT channel 2, frequency =
;           1193182 / divisor) that UpdateSound switches off after N frames
; Inputs  : [bp+6]=divisor [bp+4]=frames    Changes: none (preserved); ret 4
; ---------------------------------------------------------------------
PlaySound:
    push bp
    mov  bp, sp
    push ax
    mov  al, 0B6h                   ; PIT ch2, lobyte/hibyte, square wave
    out  43h, al
    mov  ax, [bp+6]
    out  42h, al
    mov  al, ah
    out  42h, al
    in   al, 61h
    or   al, 3                      ; speaker gate + data on
    out  61h, al
    mov  ax, [bp+4]
    mov  [snd_timer], al
    pop  ax
    pop  bp
    ret  4

; UpdateSound : once per frame; counts the beep down, then silences it
UpdateSound:
    cmp  byte [snd_timer], 0
    je near .r
    dec  byte [snd_timer]
    jnz near .r
    call SpeakerOff
.r: ret

; SpeakerOff : disconnect the speaker (also called on every exit path)
SpeakerOff:
    push ax
    in   al, 61h
    and  al, 0FCh
    out  61h, al
    pop  ax
    ret

; ---------------------------------------------------------------------
; LoadHiScore : read 4 bytes from HISCORE.DAT (INT 21h 3Dh/3Fh/3Eh).
;               Missing or damaged file = high score 0.
; ---------------------------------------------------------------------
LoadHiScore:
    push ax
    push bx
    push cx
    push dx
    mov  ax, 3D00h                  ; open for reading
    mov  dx, hi_file
    int  21h
    jc near .none
    mov  bx, ax
    mov  ah, 3Fh                    ; read 4 bytes
    mov  cx, 4
    mov  dx, hi_buf
    int  21h
    jc near .close
    cmp  ax, 4
    jne near .close
    mov  ax, [hi_buf+2]
    cmp  ax, SCORE_MAX_HI           ; sanity: never above 999,999
    ja near .close
    mov  [hi_hi], ax
    mov  ax, [hi_buf]
    mov  [hi_lo], ax
.close:
    mov  ah, 3Eh
    int  21h
.none:
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; SaveHiScore : write the 4-byte high score (INT 21h 3Ch/40h/3Eh)
SaveHiScore:
    push ax
    push bx
    push cx
    push dx
    mov  ax, [hi_lo]
    mov  [hi_buf], ax
    mov  ax, [hi_hi]
    mov  [hi_buf+2], ax
    mov  ah, 3Ch                    ; create / truncate
    xor  cx, cx
    mov  dx, hi_file
    int  21h
    jc near .done
    mov  bx, ax
    mov  ah, 40h
    mov  cx, 4
    mov  dx, hi_buf
    int  21h
    mov  ah, 3Eh
    int  21h
.done:
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret

; UpdateHiScore : if score > high score, store + save it, set hi_new
UpdateHiScore:
    push ax
    mov  ax, [score_hi]
    cmp  ax, [hi_hi]
    ja near .new
    jb near .no
    mov  ax, [score_lo]
    cmp  ax, [hi_lo]
    jbe near .no
.new:
    mov  ax, [score_hi]
    mov  [hi_hi], ax
    mov  ax, [score_lo]
    mov  [hi_lo], ax
    mov  byte [hi_new], 1
    call SaveHiScore
.no:
    pop  ax
    ret

; EnterGameOver : entry action of GAME OVER (final score may be a record)
EnterGameOver:
    mov  byte [hi_new], 0
    call UpdateHiScore
    ret

; ---- states ----
game_state      db 0
menu_sel        db 0
death_timer     dw 0
win_phase       db 0
win_timer       dw 0
score_before_lo dw 0
score_before_hi dw 0
time_left       dw 0
bonus           dw 0

state_table     dw TitleFrame, PlayFrame, PauseFrame, DyingFrame
                dw LifeLostFrame, WinFrame, LevelDoneFrame
                dw GameOverFrame, NopHandler
enter_table     dw EnterTitle, EnterPlaying, EnterPause, EnterDying
                dw EnterLifeLost, EnterWin, EnterLevelDone
                dw EnterGameOver, NopHandler

; flag pole points by map row of Mario's bottom edge (rows 0..9)
flag_points     dw 5000, 5000, 5000, 5000, 2000, 800, 400, 400, 100, 100

; stomp chain (11th stomp and later = 1-UP)
stomp_table     dw 100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000

; ---- enemies: type, state, x, feet y, xfrac, yfrac, vy, dir, timer, spare
%macro ENEMY 2
    dw %1, ST_WAIT, %2, 160, 0, 0, 0, -1, 0, 0
%endmacro
enemy_init:                         ; never modified; ResetEnemies copies it
    ENEMY T_GOOMBA, 224             ; col 14
    ENEMY T_GOOMBA, 336             ; col 21: next to the first pit
    ENEMY T_GOOMBA, 416             ; col 26: turns at pipe 1
    ENEMY T_KOOPA,  496             ; col 31: between the two pipes
    ENEMY T_KOOPA,  592             ; col 37: turns at the pit edge
    ENEMY T_GOOMBA, 720             ; col 45
    times 2*ENEMY_REC db 0          ; two spare (empty) records
enemy_tab:      times ENEMY_COUNT*ENEMY_REC db 0

; ---- strings ----
s_score         db 'SCORE',0
s_coins         db 'COINS',0
s_world         db 'WORLD',0
s_world_no      db '1-1',0
s_time          db 'TIME',0
s_lives         db 'LIVES',0
s_health        db 'HEALTH',0
s_title         db GAME_TITLE,0
s_engine        db GAME_SUBTITLE,0
s_hint          db 'UP/DOWN to choose, ENTER to select',0
s_start         db 'START GAME',0
s_exit          db 'EXIT',0
s_team          db TEAM_TEXT,0
s_paused        db 'P A U S E D',0
s_resume        db 'Press P to resume',0
s_world_full    db WORLD_TEXT,0
s_livesleft     db 'LIVES LEFT',0
s_lvlcomp       db 'LEVEL COMPLETE!',0
s_timeleft      db 'TIME LEFT',0
s_x50           db 'x50=',0
s_timebonus     db 'TIME BONUS',0
s_finalscore    db 'FINAL SCORE',0
s_entercont     db 'Press ENTER to continue',0
s_gameover      db 'G A M E   O V E R',0
s_final         db 'Final Score: ',0
s_coins2        db 'Coins: ',0
s_time2         db 'Time: ',0
s_pressenter    db 'Press ENTER for the title',0

; ---- Deluxe data ----
s_welcome       db 'Welcome, ',PLAYER_NAME,'!',0
s_welldone      db 'WELL DONE, ',PLAYER_NAME,'!',0
s_tryagain      db 'KEEP GOING, ',PLAYER_NAME,'!',0
s_hi            db 'HI-SCORE ',0
s_newhi         db '* NEW HI-SCORE! *',0
hi_file         db 'HISCORE.DAT',0
hi_buf          times 4 db 0
hi_lo           dw 0
hi_hi           dw 0
hi_new          db 0
snd_timer       db 0
