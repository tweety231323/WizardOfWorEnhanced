; Keep keyboard scanning out of the game tick and initial sprite setup.
star_tick .proc
    LDA star_mask
    BEQ hidden
    JMP scenery_tick
hidden
    ; Keep the SID and speech IRQ timing independent of F7. Repeat
    ; the indexed reads, including any page crossings, without stores.
    LDX random_number
    TXA
    LSR A
    BCS odd
even
    .for i := 0, i < 8, i += 1
        LDA star_light+(i*13),X
    .endfor
    JMP delay
odd
    .for i := 8, i < 16, i += 1
        LDA star_light+(i*13),X
    .endfor
    JMP delay
delay
    ; 8 omitted AND/STA pairs cost 48 cycles. BEQ used one extra.
    LDY #8
loop
    DEY
    BNE loop
    NOP
    NOP
    NOP
    JMP game_tick
    .cerror (>loop) != (>(loop+3)), "Star delay crosses page"
    .cerror (>odd) != (>even), "Star parity branch crosses page"
.pend

; Only the last sprite IRQ reaches this hook. Return the original
; module flag in A for the pending-word check in mux_render_irq.
star_after_sprites .proc
    JSR star_keyboard
    LDA is_MV_missing
    RTS
.pend

; RUN/STOP waits with raster IRQs disabled. Keep the existing resume keys.
star_pause .proc
    TXA
    PHA
    TYA
    PHA
    JSR star_keyboard
    PLA
    TAY
    PLA
    TAX
    LDA CIA1_JOY_KEY2
    RTS
.pend

; F7 is PA0 / PB3. Ignore a low PB3 after restoring the column:
; joystick 1 right shares the line. Never latch joystick 2 inputs
; into the output register when restoring the interrupted key scan.
star_keyboard .proc
    LDA CIA1_JOY_KEY1
    ORA #$1f
    TAY
    LDX #$fe
    STX CIA1_JOY_KEY1
    LDA #8
    AND CIA1_JOY_KEY2
    STY CIA1_JOY_KEY1
    BNE released
    LDA #8
    BIT CIA1_JOY_KEY2
    BEQ done
    LDA star_down
    BNE done
    INC star_down
    LDA star_mask
    EOR #1
    STA star_mask
    ; Zero hides the entire field without changing screen codes. One
    ; immediately restores a dot even while the animation is paused.
    .for i := 0, i < 8, i += 1
        STA star_row(i)
        STA star_row(i+8)
    .endfor
done
    RTS
released
    LDA #0
    STA star_down
    RTS
.pend
star_mask .byte 1
star_down .byte 0
    .cerror * > $a000, "F7 code overlaps cartridge ROM"
