; Patch the three repeating notes once, keeping the in-game tick cost
; identical. Use constants so a second SYS never scales them twice.
sid_tune_music .proc
    STA pal_step
    LDX #3
-   LDA pal_step
    BEQ ntsc
    LDA tuned_lo-1,X
    STA sfx.snd_pitch_tbl.lo,X
    LDA tuned_hi-1,X
    JMP store
ntsc
    LDA original_lo-1,X
    STA sfx.snd_pitch_tbl.lo,X
    LDA original_hi-1,X
store
    STA sfx.snd_pitch_tbl.hi,X
    DEX
    BNE -
    RTS
notes = ingame_notes
original_lo .byte <notes
original_hi .byte >notes
tuned_lo .byte <((notes * 1022727 + 492624) / 985248)
tuned_hi .byte >((notes * 1022727 + 492624) / 985248)
.pend

sid_output_note .proc
    LDX snd_voice_offset
    STA SID_FrqHi1,X
    LDA sid_lo
    STA SID_FrqLo1,X
    RTS
.pend

sid_vibrato .proc
    LDA pal_step
    BEQ ntsc
    LDA sid_vibrato_index,X
    RTS
ntsc
    LDA jingles.play.snd_vibrato_tbl,X
    RTS
.pend

sid_write_effect .proc
    LDY snd_sfx_freq_lo
    STY sid_lo
    JSR sid_pitch
    LDY #1
    STA (snd_voice_base_ptr),Y
    DEY
    LDA sid_lo
    STA (snd_voice_base_ptr),Y
    LDA snd_sfx_freq_lo ; retain the original filter control value
    RTS
.pend

; Five vibrato offsets, twelve notes. Scale their sums once at assembly
; time so even a double-tick PAL frame needs no runtime math for music.
sid_vibrato_index .byte 0,12,24,36,48,36,24,12
sid_pal_jingle .proc
    LDA (snd_pattern_ptr),Y
    BEQ rest
    CLC
    ADC snd_vibrato
    TAX
    LDA notes_lo-1,X
    STA sid_lo
    LDA notes_hi-1,X
    JMP write
rest
    STA sid_lo
write
    JMP sid_output_note
notes_lo
    .for vib in (0,20,60,100,120)
        .byte <(((jingle_notes+vib)*1022727+492624)/985248)
    .endfor
notes_hi
    .for vib in (0,20,60,100,120)
        .byte >(((jingle_notes+vib)*1022727+492624)/985248)
    .endfor
.pend

; Copy the SID preset backwards as on NTSC. Intercept just the oscillator
; pairs so the first attack already has the right pitch. The backwards
; copy includes voice 3 in both cases (25 bytes from $d400 for X=1,
; 18 bytes from $d407 for X=2).
sid_start_effect .proc
    LDA pal_step
    BNE copy
ntsc
    LDA (snd_sfx_ptr),Y
    DEY
    STA (snd_voice_base_ptr),Y
    BNE ntsc
    RTS
copy
    LDA (snd_sfx_ptr),Y
    DEY
    STA (snd_voice_base_ptr),Y
    CPY #2
    BEQ pair
    CPY #9
    BEQ pair
    CPY #16
    BNE copy
    CPX #1
    BNE copy
pair
    DEY
    LDA (snd_sfx_ptr),Y
    STA sid_lo
    INY
    LDA (snd_sfx_ptr),Y
    STY sid_save_y
    JSR sid_pitch.convert
    DEY
    STA (snd_voice_base_ptr),Y
    DEY
    LDA sid_lo
    STA (snd_voice_base_ptr),Y
    CPY #0
    BNE copy
    RTS
.pend

; Add round(word * (1022727 - 985248) / 985248). Split into an 8-bit
; low part and two nibbles to keep lookup tables small. Use 16 fractional
; bits and carry only once into the integer result. Preserve X and Y.
sid_pitch .proc
    STY sid_save_y
    LDY pal_step
    BNE convert
    LDY sid_save_y
    RTS
convert
    STA sid_hi
    STX sid_save_x
    AND #15
    TAX
    LDA sid_hi
    LSR A
    LSR A
    LSR A
    LSR A
    TAY
    CLC
    LDA mid0,X
    ADC top0,Y
    STA sid_frac_lo
    LDA mid1,X
    ADC top1,Y
    STA sid_frac_hi
    LDA mid2,X
    ADC top2,Y
    STA sid_delta_lo
    LDA top3,Y
    ADC #0
    STA sid_delta_hi
    LDX sid_lo
    CLC
    LDA sid_frac_lo
    ADC low0,X
    LDA sid_frac_hi
    ADC low1,X
    LDA sid_delta_lo
    ADC low2,X
    BCC +
    INC sid_delta_hi
    CLC
+   ADC sid_lo
    STA sid_lo
    LDA sid_delta_hi
    ADC sid_hi
    BCC +
    LDA #$ff
    STA sid_lo
+   LDX sid_save_x
    LDY sid_save_y
    RTS

; Half a unit minus one fractional bit compensates for rounding the
; partial products. tests/sid_pitch.py checks every possible input.
part .macro
    .for i := 0, i < \1, i += 1
        v := int((i * \2 * 37479 * 65536 + 492624) / 985248) + \3
        .byte (v >> \4) & $ff
    .endfor
.endm
low0 .part 256,1,$7fff,0
low1 .part 256,1,$7fff,8
low2 .part 256,1,$7fff,16
mid0 .part 16,256,0,0
mid1 .part 16,256,0,8
mid2 .part 16,256,0,16
top0 .part 16,4096,0,0
top1 .part 16,4096,0,8
top2 .part 16,4096,0,16
top3 .part 16,4096,0,24
.pend
    .cerror * > $a000, "SID tables overlap cartridge ROM"
