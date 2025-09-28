;===========================================================
;    GENSET TIMER CONTROL PROGRAM (PIC12F629)
;===========================================================

    LIST      p=12f629           ; Define processor
    #include <p12f629.inc>       ; Device-specific definitions
    errorlevel -302              ; Suppress bank selection warnings

;===========================================================
;   CONFIGURATION WORD
;===========================================================
    __CONFIG _INTRC_OSC_NOCLKOUT & _WDT_OFF & _PWRTE_ON & _MCLRE_ON & _BODEN_OFF & _CP_OFF & _CPD_OFF

;===========================================================
;   CONSTANTS
;===========================================================
; Pin assignments
CONSTANT SR1_PIN        = 0      ; SRS1 input
CONSTANT SR2_PIN        = 1      ; SRS2 input
CONSTANT TB1_PIN        = 2      ; TB1 input
CONSTANT RL1_PIN        = 4      ; Relay output
;CONSTANT WORK_PIN      = 5      ; Debug output (optional)

; Timing constants
CONSTANT PERIOD         = d'16'  ; Timer periods per second (~1s base tick)
CONSTANT SRS_COUNTDOWN  = d'10'  ; 10 seconds
CONSTANT RELAY_COUNTDOWN= d'20'  ; 20 seconds
CONSTANT TB1_COUNTDOWN  = d'1'   ; 1 second

; START_REG bit positions
CONSTANT START_STARTUP  = 0      ; Startup phase active
CONSTANT START_WORK     = 1      ; Work mode active
CONSTANT START_TB_STATUS= 2      ; TB1 status flag

;===========================================================
;   RAM VARIABLES
;===========================================================
w_temp          EQU 0x20         ; Context save: W register
status_temp     EQU 0x21         ; Context save: STATUS register
TIMER_COUNT     EQU 0x22         ; 1s software timer
SRS_COUNT       EQU 0x23         ; SRS countdown
START_REG       EQU 0x24         ; Startup/Work state register
RELAY_COUNT     EQU 0x25         ; Relay countdown
TB1_COUNT       EQU 0x26         ; TB1 countdown
GPIO_SHADDOW    EQU 0x27         ; Shadow GPIO (optional)

;===========================================================
;   RESET VECTOR
;===========================================================
    ORG 0x000
    goto start

;===========================================================
;   INTERRUPT VECTOR
;===========================================================
    ORG 0x004
    movwf   w_temp              ; Save W register
    movf    STATUS, w
    movwf   status_temp         ; Save STATUS
    call    ISR
    movf    status_temp, w
    movwf   STATUS              ; Restore STATUS
    swapf   w_temp, f
    swapf   w_temp, w           ; Restore W
    retfie

;===========================================================
;   PROGRAM START
;===========================================================
start
    ; Load factory OSCCAL value (for 4 MHz internal RC)
    call    0x3FF
    bsf     STATUS, RP0
    movwf   OSCCAL
    bcf     STATUS, RP0

;-----------------------------------------------------------
;   GPIO INITIALIZATION
;-----------------------------------------------------------
gpio_init
    bcf STATUS, RP0
    movlw 0x07
    movwf CMCON                ; Disable comparators (digital I/O)
    clrf GPIO                  ; Clear outputs

    bsf STATUS, RP0
    movlw (1<<SR1_PIN)|(1<<SR2_PIN)|(1<<TB1_PIN) ; Inputs
    movwf TRISIO               ; Other pins = outputs
    bcf STATUS, RP0

    ; Initialize counters and state
    clrf SRS_COUNT
    clrf RELAY_COUNT
    clrf START_REG
    clrf TB1_COUNT
    movlw PERIOD
    movwf TIMER_COUNT
    movlw SRS_COUNTDOWN
    movwf SRS_COUNT

    ; Fault check on startup
    btfss GPIO, SR1_PIN
    goto fault
    btfss GPIO, SR2_PIN
    goto fault

    ; No fault → enable relay, mark startup
    bsf START_REG, START_STARTUP
    bsf GPIO, RL1_PIN

;-----------------------------------------------------------
;   TIMER0 INITIALIZATION
;-----------------------------------------------------------
timer_init
    bsf STATUS, RP0
    clrf TMR0
    movlw (0<<PSA)|(1<<PS2)|(1<<PS1)|(0<<PS0) ; Prescaler = 1:256
    movwf OPTION_REG
    bcf INTCON, T0IF           ; Clear TMR0 flag
    bsf INTCON, T0IE           ; Enable TMR0 interrupt
    bsf INTCON, GIE            ; Enable global interrupts
    bcf STATUS, RP0

;===========================================================
;   MAIN LOOP
;===========================================================
main
    ; If SRS timeout expired → fault
    movf SRS_COUNT, w
    btfsc STATUS, Z
    goto fault

    ; Relay and TB1 checks (only if not in work mode)
    btfss START_REG, START_WORK
    call check_relay_timeout
    btfss START_REG, START_WORK
    call check_tb1

    ; Periodic tick handler
    movf TIMER_COUNT, w
    btfsc STATUS, Z
    call period_1sec

    goto main

;===========================================================
;   PERIODIC 1s HANDLER
;===========================================================
period_1sec
    movlw PERIOD
    movwf TIMER_COUNT

    ; Decrement SRS countdown if inputs low
    btfss GPIO, SR1_PIN
    decf SRS_COUNT, f
    btfss GPIO, SR2_PIN
    decf SRS_COUNT, f

    ; Increment relay counter during startup
    btfsc START_REG, START_STARTUP
    incf RELAY_COUNT, f

    ; Increment TB1 counter if low
    btfss GPIO, TB1_PIN
    incf TB1_COUNT
    return

;===========================================================
;   RELAY TIMEOUT CHECK
;===========================================================
check_relay_timeout
    btfsc START_REG, START_WORK
    return
    bsf STATUS, C
    movf RELAY_COUNT, w
    sublw RELAY_COUNTDOWN
    btfss STATUS, C
    goto fault
    return

;===========================================================
;   TB1 VOLTAGE CHECK
;===========================================================
check_tb1
    bcf STATUS, C
    movf TB1_COUNT, w
    sublw TB1_COUNTDOWN
    btfss STATUS, C
    goto tb1_is_on
    return

tb1_is_on
    btfss GPIO, TB1_PIN
    bsf START_REG, START_WORK
    return

;===========================================================
;   FAULT HANDLER (halts system)
;===========================================================
fault
    bcf GPIO, RL1_PIN          ; Turn off relay
    sleep                      ; Enter low-power fault loop
    goto fault

;===========================================================
;   INTERRUPT SERVICE ROUTINE
;===========================================================
ISR
    bcf INTCON, T0IF           ; Clear TMR0 interrupt flag
    decf TIMER_COUNT, f        ; Decrement software counter
    return

;===========================================================
;   END OF PROGRAM
;===========================================================
    END

