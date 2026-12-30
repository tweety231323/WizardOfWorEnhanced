; Magic Voice 251476, compressed RAM vocabulary. The normal NMI enters
; the driver at $c047. On entry here it saved A/X/Y and masked DIR.
; A positive postponed flag leaves the TPI cause for $a125 to read.
; A negative one means we already acknowledged DIR at $df87. In this
; case resume after that read or the driver will report a false end.
voice_decode .proc
    TXA
    BMI pending
    JMP $a125
pending
    LDY #0
    JMP $a13b
.pend

; Feed up to four ready nibbles during planning / initial setup.
; A channel handoff is shorter and must finish without interruption.
; Leave block expansion, word completion and banking to the driver.
voice_feed_ready .proc
    LDA mux_phase
    CMP #2
    BEQ later
    JSR $c0aa
    LDA $df87
    AND #$0c
    CMP #8
    BNE done
    LDY #0
    LDX #4
next
    ; $fd selects the high half of the current byte (0) or the
    ; low half of the next. $bd wrapping would start the slow decoder.
    LDA $fd
    BNE low
    INC $fd
    LDA ($bd),Y
    LSR
    LSR
    LSR
    LSR
    JMP send
low
    LDA $bd
    CMP #$ff
block_end
    BEQ partial
    INC $bd
    STY $fd
    LDA ($bd),Y
    AND #15
send
    STA $df80
    ORA #16
    STA $df80
    BIT $df80
    BPL full
    ; The first transfer uses the existing strobe. The firmware
    ; writes port C only BETWEEN transfers while DIR is asserted.
    LDA #$f7
    STA $df82
    DEX
    BNE next
partial
    JSR $c0c7
    DEC voice_install.postponed
    JMP $c078
done
    JSR $a130
    JMP $c05c
later
    INC voice_install.postponed
    JMP $c078
full
    JMP $c05c
.pend
voice_fifo_store = voice_feed_ready.send

voice_setup .proc
    STA $c056
    LDA pal_step
    BNE pal
    PTR_SET mux_render_irq.after_pairs+1, voice_after_pairs
    RTS
pal
    ; A PAL frame has time to expand the next block immediately.
    ; Redirect only the pointer-wrap branch, not the four-write cap.
    LDA #expand-(voice_feed_ready.block_end+2)
    JMP voice_pal_install
    .byte $60 ; retain the relative branch offset
expand
    ; Only expand in the PAL lower border, before the line-zero IRQ.
    ; During initial sprite setup the decoder must stay preemptible.
    BIT $d011
    BPL voice_feed_ready.partial
    JSR $a13b
    JMP $c05c
    .cerror expand-(voice_feed_ready.block_end+2)>127, "Block branch out of range"
.pend

; After the final pair change the VIC needs no more writes until
; line zero. Start planning earlier on short NTSC frames with speech.
; Retain the normal compare if the last handoff was itself late.
voice_after_pairs .proc
    LDA $0319
    CMP #$c0
    BNE regular
    LDA $d012
    CMP #186
    BCS regular
    LDA #192
    STA $d012
regular
    JMP mux_render_irq.resume_voice
.pend
    .cerror * > $a000, "Voice code overlaps cartridge ROM"
voice_rendering = voice_install.rendering
