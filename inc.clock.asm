; 1022727/17095 Hz divided by 985248/19656 Hz is 1.19354885.
; 37/31 matches within 1 ppm. The VIC still gets one plan per video frame.
clock_init .proc
    LDA $02a6       ; KERNAL video standard, cleared by init_sid_cia_mem
    PHA
    JSR init_sid_cia_mem
    PLA
    BEQ +
    LDA #6
+   JMP sid_tune_music
.pend

; Two ticks may arrive before the main loop polls its timers. Carry the
; second one to the next poll. Avoid building up debt during long waits.
reset_player_tick .proc
    LDA pal_step
    BEQ reset
    LDA animation_timer_tbl,X
    ; A graphics refresh may delay polling. Carry just one pending
    ; step after 2-4 elapsed ticks, never after an ordinary single tick.
    CMP #$ff
    BEQ reset
    CMP #$fc
    BCC reset
carry_tick
    LDA #$ff
    STA animation_timer_tbl,X
    LDA #0           ; callers use BEQ as an unconditional branch
    RTS
reset
    LDA #0
    STA animation_timer_tbl,X
    RTS
.pend

reset_bullet_tick .proc
    LDA pal_step
    BEQ reset
    LDA bullet_move_counter
    CMP #$fe
    BNE reset
    LDA #0
    STA bullet_move_counter
    RTS
reset
    LDA #1
    STA bullet_move_counter
    RTS
.pend

; Blocking effects count logical ticks independently of the gameplay IRQ.
wait_game_tick .proc
    LDA wait_phase
    CMP #31
    BCC physical
    SBC #31
    STA wait_phase
    RTS
physical
    CLC
    ADC pal_step
    STA wait_phase
-   LDA VIC_D011
    BPL -
-   LDA VIC_D011
    BMI -
    RTS
.pend

; Enemy movement is CPU-driven. PAL spends less time per second in the
; raster multiplexer. Compensate once per actor, outside the raster IRQ.
paced_keyboard .proc
    LDA pal_step
    BEQ ready
    ; PAL compensation with the incremental sprite order cache.
    LDA lives_player2
    BMI solo
    BIT pal_step     ; three cycles of fine adjustment
    LDA #2
    BNE delay
solo
    LDA #9
delay
    SEC
-   SBC #1
    BNE -
    NOP
ready
    JMP check_keyboard
.pend

; NTSC has only 43 lines after the line-220 IRQ. A speech refill
; starting immediately before it can delay arming line zero until the
; next frame. Mask refills early after the last sprite handoff.
resume_speech_irq .proc
    LDA pal_step
    BNE enable
    LDA VIC_D012
    CMP #170
    BCS enable      ; avoid arming a raster line already passed
    PTR_SET $0314, guard
    LDA #174
    STA VIC_D012
enable
    LDA #$0c
    STA $df85
    RTS
guard
    LDA #0
    STA $df85
    PTR_SET $0314, irq_handler
    ; A long NMI can carry this guard across the regular IRQ line.
    ; Consume its pending raster flag directly in that case.
    LDA VIC_D011
    BMI late
    LDA VIC_D012
    CMP #217
    BCS late
    CMP #100
    BCC late
    LDA #1
    STA VIC_D019
    LDA #220
    STA VIC_D012
    JMP irq_return
late
    JMP mux_original_irq
.pend

    .cerror * > $a000, "Clock overlaps cartridge ROM"
