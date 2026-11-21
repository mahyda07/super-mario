;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;  data.inc   (Module 1)
;;  All shared variables, grouped by purpose: boot, game, hero, camera,
;;  entities, score, clock, keys, interrupt vectors.
;;
;;  .data = values that exist in the file (strings, tables)
;;  .bss  = variables. They take NO space in MARIO.COM; DOS gives us the
;;          memory and ClearVariables zeroes it at start-up.
;;
;;  Naming: a variable starts with its group (hero_, score_, key_ ...).
;;  If a module needs a private variable, define it inside that module's
;;  own file. Only SHARED variables belong here.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

section .data

hex_digits:     db "0123456789ABCDEF"   ; lookup table for PutHex16

;; Boot screen strings. Characters like 0DBh are CP437 block / box symbols.
TEXT s_title,    "S U P E R   M A R I O   E N G I N E"
TEXT s_sub1,     "16-bit Real Mode  |  NASM  |  DOSBox"
TEXT s_sub2,     "EL2003  Computer Organization and Assembly Language"
TEXT s_sub3,     "FAST-NUCES Chiniot-Faisalabad Campus  |  BCS Fall 2026"
TEXT s_module,   "MODULE 1  :  Program Skeleton and Build Setup"
TEXT s_selftest, 0FBh, " Boot self-test passed: every variable starts clean"
TEXT s_testfail, "X Boot self-test FAILED: a variable has a wrong start value"
TEXT s_segs,     0FBh, " .COM segments:"
TEXT s_cs,       "CS="
TEXT s_ds,       "DS="
TEXT s_ss,       "SS="
TEXT s_sp,       "SP="
TEXT s_video,    0FBh, " Video: text B800h now, graphics A000h in Module 2"
TEXT s_exit,     0FBh, " One exit path: Shutdown restores vectors and text mode"
TEXT s_prompt,   "Press any key to return to DOS"
TEXT s_qblock,   0DBh, "?", 0DBh
TEXT s_cloud_t,  0DCh, 0DBh, 0DBh, 0DCh
TEXT s_cloud_b,  0DBh, 0DBh, 0DBh, 0DBh, 0DBh, 0DBh, 0DBh, 0DBh
TEXT s_pipe_cap, 0DBh, 0DBh, 0DBh, 0DBh, 0DBh, 0DBh
TEXT s_pipe_bod, 0DBh, 0DBh, 0DBh, 0DBh
TEXT s_hero,     02h                    ; smiley face = our stand-in Mario
TEXT s_goomba,   06h                    ; spade symbol = a mushroom-ish Goomba
TEXT s_coin,     09h                    ; hollow circle = coin

section .bss

bss_start:                              ; ClearVariables zeroes bss_start..bss_end

;; Boot information (shown on the boot screen)
boot_sp:        resw 1                  ; SP at program entry (should be FFFEh)

;; Game state machine (Section 5.12)
game_state:     resb 1                  ; one of the STATE_ constants
state_timer:    resw 1                  ; frames left in a timed state

;; Hero (Section 5.1 / 5.2). Positions are 16.8: whole pixels (word) + fraction
;; (byte). Velocities are 8.8 signed words. See docs/CONVENTIONS.md.
hero_x:         resw 1                  ; world x, whole pixels
hero_x_sub:     resb 1                  ; world x, fraction (1/256 px)
hero_y:         resw 1                  ; y of the TOP edge, whole pixels
hero_y_sub:     resb 1
hero_prev_y:    resw 1                  ; y of the previous frame (stomp test)
hero_vx:        resw 1                  ; 8.8 signed
hero_vy:        resw 1                  ; 8.8 signed
hero_hp:        resb 1                  ; 1 or 2
hero_form:      resb 1                  ; FORM_SMALL / FORM_SUPER
hero_face:      resb 1                  ; FACE_RIGHT / FACE_LEFT
hero_pose:      resb 1                  ; POSE_ constants
hero_on_ground: resb 1                  ; 1 = standing on solid ground
hero_stomp_chain: resb 1                ; stomps since last landing
hero_invuln:    resw 1                  ; frames of invulnerability left

;; Camera (Section 5.3)
camera_x:       resw 1                  ; world x of the left screen edge

;; Entities: Goombas, Koopas, shells, mushrooms (Section 5.5)
entity_table:   resb ENTITY_SLOTS * ENTITY_SIZE

;; Score, coins, lives (Section 5.4). Score is 32-bit: two words, ADD/ADC.
score_lo:       resw 1
score_hi:       resw 1
coins:          resb 1                  ; 0..99
lives:          resb 1                  ; 0..99

;; Clock (Section 5.10)
tick_count:     resw 1                  ; incremented by the timer handler
tick_seen:      resw 1                  ; last tick the game loop handled
tick_in_second: resb 1                  ; ticks counted towards one second
time_left:      resw 1                  ; level time, 300 down to 0

;; Keyboard (Module 7): 1 = held, indexed by scan code
key_table:      resb KEY_TABLE_SIZE
key_e0_seen:    resb 1                  ; 1 = previous byte was the E0h prefix

;; Interrupt vectors we replace (Modules 7 and 8) and whether we did
old_int09:      resw 2                  ; saved keyboard vector (offset, segment)
old_int08:      resw 2                  ; saved timer vector    (offset, segment)
kbd_hooked:     resb 1                  ; 1 = our keyboard handler is installed
timer_hooked:   resb 1                  ; 1 = our timer handler is installed

bss_end:
