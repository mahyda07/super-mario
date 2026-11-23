# Study guide - walk through your part module by module

How to use: open your part file, read the module banner, then go function by function. For each function, be able to answer: *what are the inputs (stack/regs)? what does it change? who calls it?* The list below is auto-built from the comments already in the code.


## Part 1 - Engine & Graphics  (`src/part1_engine_graphics.asm`)


### MODULE 2: video mode, palette, pixels, rectangles

| Function | Line | What it does |
|---|---|---|
| `SetPalette` | 18 | load our own 18-colour palette into VGA DAC registers 0..17 |
| `PutPixel` | 44 | plot one pixel into the draw segment (clipped) |
| `FillRect` | 79 | fill a rectangle in the draw segment, clipped on all 4 sides |

### MODULE 3: level map and tile drawing

| Function | Line | What it does |
|---|---|---|
| `GetTile` | 164 | WORLD pixel position -> tile code in work_map |
| `DrawTile` | 204 | draw one 16x16 tile at SCREEN position (x,y); rectangle art. |
| `DrawMap` | 276 | draw the visible part of work_map: 21 columns starting at |
| `ResetMap` | 341 | restore work_map from the untouched orig_map (one REP MOVSB) |

### MODULE 4: sprites

| Function | Line | What it does |
|---|---|---|
| `DrawSprite` | 372 | draw a 16x16 (or 16x32) sprite into the draw segment. Sprite |

### MODULE 5: off-screen frame buffer (string instructions)

| Function | Line | What it does |
|---|---|---|
| `InitFrameBuffer` | 463 | shrink our block to 64 KB, then allocate 4000 paragraphs |
| `ClearFrame` | 485 | Changes    : none (preserved) |
| `PresentFrame` | 506 | Changes      : none (preserved) |

### MODULES 7 and 8: keyboard interrupt, timer interrupt, game clock

| Function | Line | What it does |
|---|---|---|
| `KbdISR` | 541 | read the scan code from port 60h, update key_state (held) and |
| `TimerISR` | 588 | count game ticks, derive the 1-second clock, and chain to the |
| `InstallHandlers` | 622 | save old INT 09h / 08h vectors, install ours, program the PIT |
| `RestoreHandlers` | 662 | restore original INT 09h / INT 08h and the 18.2 Hz timer rate. |
| `WaitForTick` | 707 | block until the timer interrupt has ticked since the last call |

### MODULE 13: score, coins, lives, text and HUD

| Function | Line | What it does |
|---|---|---|
| `AddScore` | 740 | the ONLY place that changes the score. 32-bit ADD/ADC, |
| `AddCoin` | 774 | 0 and a life is added (no points for that) |
| `InitFont` | 790 | AX=1130h BH=3). Outputs: font_seg, font_off. |
| `DrawChar` | 817 | draw one 8x8 character into the draw segment (set bits drawn, |
| `DrawText` | 890 | draw a zero-terminated string with DrawChar (8 px per char) |
| `DrawNum32` | 927 | print a 32-bit number zero-padded. Repeated division by 10 |
| `DrawHUD` | 977 | WORLD, TIME, LIVES, HEALTH hearts. Labels on pixel row 0, values on pixel row 8. Does not scroll. |
| `DrawTileDetail` | 1101 | extra pixels on top of the flat tile colour: brick mortar, |
| `palette` | 1217 | ---- palette: 6-bit R,G,B per colour ---- |
| `orig_map` | 1244 | ---- original level: 60 x 12, one byte per tile, never modified ---- 0 sky,1 ground,2 brick,3 ?coin,4 ?mushroom,5 empty,6-9 pipe,10 stair,11 |

## Part 2 - Hero & World Interaction  (`src/part2_hero_world.asm`)


### MODULES 9, 10, 6: hero physics, collision, camera

| Function | Line | What it does |
|---|---|---|
| `InitHero` | 17 | Changes  : none (preserved) |
| `ToggleForm` | 41 | because the top is always computed as feet - height. Changes    : AL |
| `IsSolid` | 65 | is the world pixel (px,py) inside a solid tile? |
| `SolidVLine` | 89 | any solid tile along column px from ytop to yfeet-1? |
| `SolidHLine` | 121 | solid tile at the left or right end of a horizontal line? |
| `UpdateHero` | 143 | Section 5.2: acceleration, braking, friction, run limit, |
| `MoveHeroX` | 247 | add vx to the 8.8 x position, clamp to the level end, then |
| `MoveHeroY` | 324 | add vy to the 8.8 feet position and resolve against tiles. |
| `SetPose` | 408 | when still. Super uses the second half of pose_table. Changes : none (preserved) |
| `UpdateCamera` | 439 | follow Mario past screen x 160, clamp at CAM_MAX, never move |
| `DrawHero` | 473 | draw Mario at screen_x = world_x - camera_x, top = feet - |

### MODULE 10 (rest): rectangle overlap

| Function | Line | What it does |
|---|---|---|
| `RectOverlap` | 513 | Inputs  : [bp+18]=x1 [bp+16]=y1 [bp+14]=w1 [bp+12]=h1 [bp+10]=x2 [bp+8]=y2  [bp+6]=w2  [bp+4]=h2   (signed) Outputs : AX = 1 overlap, 0 not  |
| `HeroHitsBox` | 552 | does Mario's hitbox (12 wide, 16/32 high) overlap a WORLD box? |

### MODULE 12: blocks, coins, mushroom

| Function | Line | What it does |
|---|---|---|
| `SetTile` | 587 | write one tile of the WORKING map (original never touched) |
| `HandleHeadHit` | 621 | Section 5.9, using head_hit/col/row from MoveHeroY. |
| `CollectMapCoins` | 692 | every coin tile overlapping Mario's hitbox is collected: |
| `SpawnMushroom` | 747 | put a mushroom on top of the block at (col,row), moving right |
| `UpdateMushrooms` | 784 | each active mushroom: move 1 px/frame, turn at walls, gravity |
| `CollectMushroom` | 882 | points only. Feet stay fixed (top = feet - height). |
| `ClearMushrooms` | 899 | (REP STOSB)       Changes: none (preserved) |
| `AddPopupAt` | 989 | start a floating score number at WORLD position (x,y) |

## Part 3 - Enemies & Game Flow  (`src/part3_enemies_gameflow.asm`)


### MODULE 11: enemies and shells

| Function | Line | What it does |
|---|---|---|
| `GetEnemySpeed` | 39 | horizontal speed (positive 8.8) for a record's type/state |
| `EnemyHitsOther` | 63 | find another live enemy whose 16x16 box overlaps this one and |
| `UpdateOneEnemy` | 133 | activation, flat timer, grace timer, horizontal move with |
| `ResolveOneEnemy` | 322 | Mario against one enemy, in the order of Section 5.6: |
| `KickShell` | 410 | stationary shell slides away from Mario: +400, state SLIDE, |
| `AwardStomp` | 439 | hero_stomp. 11th stomp and later: 1-UP. hero_stomp is reset to 0 when Mario lands (MoveHeroY). |
| `HurtMario` | 468 | fixed). Small -> dies. |
| `DrawEnemies` | 485 | Goomba mirrors every 8 frames (walk animation). |

### MODULES 14 and 15: game states, screens, death, win, restart

| Function | Line | What it does |
|---|---|---|
| `ClearKeyHits` | 550 | from the previous screen cannot trigger the next one |
| `SetState` | 574 | change game state, clear stale key presses, run the entry |
| `ResetLevel` | 601 | enemies, Mario + camera, clock 300. Score/coins/lives kept. |
| `DrawGame` | 625 | Mario, HUD, then copy to the screen |
| `DrawBox` | 644 | Inputs  : [bp+14]=x [bp+12]=y [bp+10]=w [bp+8]=h [bp+6]=border [bp+4]=fill          Changes: none (preserved); ret 12 |
| `DrawCenter` | 674 | zero-terminated string centred horizontally; bold = 1 draws it |
| `CheckFlag` | 717 | left and right hitbox columns every 16 px of height. Outputs   : AX = 1 touching, 0 not      Changes: AX only |
| `EnterTitle` | 760 | ENTRY ACTIONS (run once by SetState, which saves/restores registers) |
| `EnterPause` | 772 | PlayFrame left in the frame buffer, then show it. |
| `EnterDying` | 782 | ~48 px (enemy / time death) or just fall (pit death: top >= 192). |
| `EnterWin` | 807 | map row of Mario's bottom edge, snap Mario to the pole. |
| `DyingFrame` | 1024 | lives - 1, then LIFE LOST or GAME OVER (Section 5.8) |
| `LifeLostFrame` | 1058 | ResetLevel and back to PLAYING |
| `WinFrame` | 1086 | LEVEL COMPLETE (Section 5.11 steps 2-4) |
| `PlaySound` | 1240 | start a PC-speaker tone (PIT channel 2, frequency = |
| `LoadHiScore` | 1281 | Missing or damaged file = high score 0. |
| `enemy_init` | 1398 | never modified; ResetEnemies copies it |
