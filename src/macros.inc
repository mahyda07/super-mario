;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;  macros.inc   (Module 1)
;;  Small helpers that make the project rules easy to follow:
;;    - every procedure preserves the registers it does not return
;;    - inputs travel on the stack, pushed left to right, callee cleans up
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; PROC_BEGIN : first line of a procedure that takes stack parameters.
;; After it, BP points at the saved BP, so:  [bp+2] = return address,
;; [bp+4] = LAST pushed argument, [bp+6] = the one before it, and so on.
%macro PROC_BEGIN 0
    push bp                 ; keep the caller's BP
    mov  bp, sp             ; BP = fixed reference point into the stack
%endmacro

;; PROC_END n : last line of a procedure; n = number of arguments it took.
;; RET n pops the return address AND throws the n arguments away, so the
;; caller never has to clean up (this is the "callee cleans" rule).
%macro PROC_END 1
    pop  bp
    ret  (%1) * 2
%endmacro

;; SAVE r1, r2, ... : push the registers in the order given.
%macro SAVE 1-*
  %rep %0
    push %1
    %rotate 1
  %endrep
%endmacro

;; RESTORE r1, r2, ... : give the SAME list as SAVE; it pops in reverse order.
%macro RESTORE 1-*
  %rep %0
    %rotate -1
    pop %1
  %endrep
%endmacro

;; CALLP proc, arg1, arg2, ... : push the arguments left to right, then call.
;; Example:  CALLP FillText, 0, 0, 80, 25, ' ', ATTR_SKY
%macro CALLP 2-*
    %rotate 1
  %rep %0 - 1
    push word %1
    %rotate 1
  %endrep
    call %1
%endmacro

;; TEXT label, "string", bytes... : zero-terminated string in the data section.
;; Raw numbers can be mixed in for the CP437 box and block characters.
%macro TEXT 2+
%1: db %2, 0
%endmacro

;; EXPECT_BYTE / EXPECT_WORD var, value : used by SelfTest. Adds 1 to BX
;; when the variable does not hold the expected value.
%macro EXPECT_BYTE 2
    cmp byte [%1], %2
    je  %%ok
    inc bx
%%ok:
%endmacro

%macro EXPECT_WORD 2
    cmp word [%1], %2
    je  %%ok
    inc bx
%%ok:
%endmacro
