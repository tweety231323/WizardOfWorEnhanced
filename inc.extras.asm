; Worluk never shares the arena with ordinary monsters. Reclaim
; two of their single-channel slots until mux_load_monsters restores them.
worluk_title
    JSR load_eyes
    LDX #7
    JMP print_radar_title
load_eyes
    LDX #127
-   LDA worluk_eyes,X
    STA $0d00,X
    DEX
    BPL -
    RTS

; In the score card channel 5 has finished its Worrior at Y=128.
; At line 160, use 1/3/5 for red, blue and yellow respectively.
worluk_card
    LDA mux_x+1
    STA $d00a
    LDA mux_y+1
    STA $d00b
    LDA #$34
    STA $07f9
    LDA #2
    STA $d028
    LDA mux_accent+1
    STA $07fb
    LDA #6
    STA $d02a
    LDA mux_maskptr+1
    STA $07fd
    LDA #7
    STA $d02c
    CLC
    RTS

; Only the ordinary live Worluk in logical slot 2 gets a third
; channel. Layer the two existing ROM masks behind its red eyes.
worluk_check
    LDA mux_count
    CMP #4
    BCS exit
    LDA mux_enable
    BEQ exit
    LDA mux_saved_enable
    AND #4
    BEQ exit
    LDA mux_ptr+2
    SEC
    SBC #$92
    CMP #2
    BCS exit
    LDY mux_overlay+2
    CPY #6
    BCS exit
    ADC #$34
    STA $07f8,Y
    LDA #2
    STA $d027,Y
    LDA mux_accent+2
    STA $07f9,Y
    LDA #6
    STA $d028,Y
    LDA mux_maskptr+2
    STA $07fe
    LDA #7
    STA $d02d
    LDA mux_x+2
    STA $d00c
    LDA mux_y+2
    STA $d00d
    LDA mux_original_msb
    AND #4
    BEQ low
    LDA mux_msb
    ORA #$40
    STA mux_msb
low
    LDA mux_enable
    ORA #$40
    STA mux_enable
exit
    JMP mux_render_irq.schedule

; A speech NMI may carry the line-220 IRQ across line zero on NTSC.
; If the line already passed before $d012 was armed, no VIC interrupt
; is pending. Commit now with the same stack as a normal raster IRQ.
finish_plan .proc
    LDA tmp_irq_ptr_save+1
    STA tmp_0014_ptr+1
    ; Read the low byte first. At 255 -> 256 the old order could
    ; combine a clear high bit with zero and render a second time.
    LDA VIC_D012
    CMP #180
    BCS regular
    BIT VIC_D011
    BMI regular
    LDA VIC_D019
    AND #1
    BNE regular
    LDA #1
    JMP mux_render_irq
regular
    JMP irq_return
.pend
