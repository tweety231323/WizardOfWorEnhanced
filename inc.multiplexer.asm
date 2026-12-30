; Logical VIC registers live at $4000. Only the renderer writes sprite hardware.
MUX_DOUBLE = 1
MUX_DIAGNOSTICS = 0
MUX_LEAD = 16
MUX_GAP = 16
mux_paired = $40c9
mux_pair_y = $40ca ; sorted start lines
mux_title = $4034
mux_stage = $40c0
mux_single = $40c1
mux_tint = $40b0
mux_waiting = $40b8
mux_wait_count = $4037
mux_loan_index = $4038
mux_borrowed = $403a
mux_original_msb = $403e
mux_first = $4036
mux_early = $4033
mux_free_count = $4032
mux_free = $4078
mux_phase = $4030
mux_count = $4031
mux_last = $4035
mux_slot = $4039
mux_enable = $403b
mux_msb = $403c
mux_multi = $403d
mux_order = $4040
mux_y = $4048
mux_x = $4050
mux_ptr = $4058
mux_color = $4060
mux_accent = $4068
mux_maskptr = $4070
mux_saved_enable = $4080
; Independent allocation plan: one entry per logical actor.
mux_overlay = $4083 ; 8 bytes
mux_end = $408c ; 8 channel release lines
mux_event_count = $4094
mux_event_next = $4095
mux_event_actor = $4096 ; 8 entries
mux_event_line = $409e ; 8 entries
mux_actor_line = $40a6 ; 8 entries, zero = initial
mux_candidate = $40ae
mux_plan_pos = $40af
mux_diag = $4081 ; 0 title, 2 multicolor, 5 independent, 7 fallback
mux_init .proc
    LDA #0
    LDX #$bf
-   STA $4000,X
    DEX
    CPX #$ff
    BNE -
    JMP voice_install
.pend

; Load outside the raster IRQ, with the previous actors hidden.
; The top 96 unused charset codes hold 12 sprites. Wizard and normal
; monsters are mutually exclusive in gameplay, so share 24 more slots.
mux_load_monsters .proc
    LDX #127
-   LDA mono_data,X
    STA $0d00,X
    DEX
    BPL -
    LDX #0
-   .for page := 0, page < 6, page += 1
        LDA mono_data+$300+page*$100,X
        STA $3680+page*$100,X
    .endfor
    INX
    BNE -
    LDA #0
    STA mux_stage
    RTS
.pend

mux_load_wizard .proc
    JSR load_eyes
    LDA #$80
    STA mux_stage
    LDX #0
-   .for page := 0, page < 6, page += 1
        LDA wizard_data+page*$100,X
        STA $3680+page*$100,X
    .endfor
    INX
    BNE -
    RTS
.pend

; The PRG contains all 128 masks at $2000-$3fff. Keep the two
; initial Arcade explosion bodies and the blank sprite in the tape buffer.
mux_make_masks .proc
    LDX #0
-   .for page := 0, page < 3, page += 1
        LDA mono_data+page*$100,X
        STA $0d00+page*$100,X
    .endfor
    INX
    BNE -
    LDA #$80
    STA mux_stage
    LDX #$bf
    LDA #0
-   STA $0340,X
    DEX
    CPX #$ff
    BNE -
    LDX #53
-   LDA boom_frame4,X
    STA $0340,X
    LDA boom_frame3,X
    STA $0380,X
    DEX
    BPL -
    RTS
.pend

; Cache both the logical sprite and the mask pointer. Free channels
; are popped in ascending order, with players (actors 0/1) first.
mux_prepare .proc
    LDA VIC_D015
    STA mux_saved_enable
    STA mux_enable
    LDA VIC_D010
    STA mux_original_msb
    STA mux_msb
    ; Only spark accents use Multicolor. Keep logical D01C untouched.
    LDA #0
    STA mux_multi
    JSR boom_reset
    STA mux_paired
    STA mux_candidate
    STA mux_title
    STA mux_early
    STA mux_count
    STA mux_event_count
    STA mux_event_next
    STA mux_free_count
    STA mux_last
    STA mux_plan_pos
    LDA #$ff
    STA mux_first
    LDA #5
    STA mux_diag
    LDX #7
snapshot
    TXA
    ASL A
    TAY
    LDA VIC_S0X,Y
    STA mux_x,X
    LDA VIC_S0Y,Y
    STA mux_y,X
    LDA VIC_D027,X
    STA mux_color,X
    LDA #$ff
    STA mux_overlay,X
    LDA #0
    STA mux_actor_line,X
    STA mux_end,X
    STA mux_accent,X
    LDA #15
    STA mux_single,X
    LDA SPRITE_PTR,X
    STA mux_ptr,X
    CMP #$d6
    BNE *+5
    JMP blank
    LDA power_of_2_tbl,X
    AND mux_saved_enable
    BNE *+5
    JMP unused
    LDY mux_ptr,X
    CPY #$80
    BCS *+5
    JMP fallback
    CPY #$d6
    BCC *+5
    JMP fallback
    LDA color_table-$80,Y
    STA mux_tint,X
    LDA accent_table-$80,Y
    STA mux_accent,X
    LDA base_table-$80,Y
    STA mux_maskptr,X
    CMP #15
    BCS +
    LDA boom_mark,X
    JMP boom_snapshot
+   BIT mux_stage
    BMI use_single
    LDA mono_table-$80,Y
use_single
    STA mux_single,X
    LDA mux_y,X
    CMP #53
    BCS +
    LDA #1 ; short initial deadline, preserve all original sprites
    STA mux_early
    JMP fallback
+
    CMP #240
    BCS late_y
    CLC
    ADC #22
    BCC release
    LDA #$ff
release
    STA mux_end,X
    CMP mux_first
    BCS next
    STA mux_first
    JMP next
late_y
    ; monster_is_dead parks a retired monster at X/Y low = $ff/$ff.
    ; Its logical enable bit and old explosion pointer can remain set.
    ; Drop it only from this render snapshot, before the Y-wrap guard.
    CMP #$ff
    BNE fallback
    CPX #MAX_PLAYERS
    BCC fallback
    CMP mux_x,X
    BNE fallback
retire
    LDA #0
    STA mux_accent,X
    LDA #15
    STA mux_single,X
    LDA power_of_2_tbl,X
    EOR #$ff
    AND mux_saved_enable
    STA mux_saved_enable
    JMP blank
fallback
    LDA #7
    STA mux_diag
    JMP next
blank
    LDA power_of_2_tbl,X
    EOR #$ff
    AND mux_enable
    STA mux_enable
unused
    LDY mux_free_count
    TXA
    STA mux_free,Y
    INC mux_free_count
next
    DEX
    BMI *+5
    JMP snapshot
    LDA mux_early
    BNE bypass
    LDA #MUX_DOUBLE
    BEQ bypass
    LDA is_title_screen
    BEQ mux_try_pairs
    LDA mux_saved_enable
    CMP #$7f
    BNE bypass
    LDA mux_y
    CMP #216
    BNE bypass
    JMP mux_score_card
bypass
    LDA #0
    STA mux_diag
    LDA mux_saved_enable
    STA mux_enable
    RTS
.pend

; Up to four visible figures fit without reuse. Keep each detail
; directly ahead of its own body, even when two figures overlap.
; Preserve logical priority and skip disabled or blank actors.
mux_static_pairs .proc
    LDA mux_diag
    CMP #5
    BNE fallback
    LDX #0
    LDY #0
scan
    LDA mux_enable
    AND power_of_2_tbl,X
    BEQ next
    TXA
    STA mux_order,Y
    INY
next
    INX
    CPX #8
    BCC scan
    CPY #0
    BEQ fallback
    STY mux_count
    INC mux_paired
    RTS
fallback
    JMP mux_plan_raster
.pend

; Four fixed hardware pairs. For 5-8 active figures, reuse the
; first pairs as a unit rather than reserving one channel per actor.
; Check the complete schedule before switching away from the single
; sprite plan.
mux_try_pairs .proc
    LDA mux_free_count
    CMP #4
    BCS mux_static_pairs
    LDA mux_diag
    CMP #5
    BEQ *+5
    JMP reject
    JSR reuse_order
    BCS ordered
    LDX #0
sort
    LDA mux_accent,X
    BEQ next
    LDY mux_count
    LDA mux_y,X
shift
    CPY #0
    BEQ insert
    CMP mux_pair_y-1,Y
    BCS insert
    LDA mux_pair_y-1,Y
    STA mux_pair_y,Y
    LDA mux_order-1,Y
    STA mux_order,Y
    LDA mux_y,X
    DEY
    JMP shift
insert
    STA mux_pair_y,Y
    TXA
    STA mux_order,Y
    INC mux_count
next
    INX
    CPX #8
    BCC sort
    LDA mux_count
    CLC
    ADC mux_free_count
    CMP #8
    BNE reject
ordered
    ; Match the earliest available pair to the next start it can
    ; reach. Unmatched actors share two fixed singles instead of
    ; cancelling switches on the other pairs.
    LDX #4
    LDY #0
window
    LDA mux_pair_y,Y
    CLC
    ADC #14  ; wake four lines before the transparent tail
    BCS split
    CMP mux_last
    BCS +
    LDA mux_last
+   CMP #211
    BCS split
    STA mux_event_line,Y
    CLC
    ADC #7   ; first reuse at Y+21
    CMP mux_pair_y,X
    BCC +
    BNE split
+   LDA mux_event_line,Y
    CLC
    ADC #3   ; consecutive updates can share the IRQ
    STA mux_last
    LDA mux_order,X
    STA mux_event_actor,Y
    INY
    JMP advance
split
    ; Allocate static slots from pair 3 downwards. Event indices
    ; remain contiguous even if a later deadline can be met.
    STY mux_event_count
    LDY mux_paired
    LDA mux_order,X
    STA mux_waiting,Y
    INC mux_paired
    LDY mux_event_count
advance
    INX
    CPX mux_count
    BCC window
    STY mux_event_count
    ; Keep adjacent channels for each intact pair, even without
    ; handoffs. A loose accent could sit behind an overlapping actor.
    CPY #0
    BNE +
    LDA mux_free_count
    BEQ reject
    JMP crowded_static
+
    INC mux_paired
    RTS
reject
    LDA #0
    STA mux_paired
    STA mux_count
    STA mux_event_count
    STA mux_last
    JMP mux_plan_raster
.pend

mux_plan_raster .proc
    LDX #0
actor
    LDA mux_accent,X
    BEQ next
    LDY mux_free_count
    BEQ deferred
    DEY
    STY mux_free_count
    LDA mux_free,Y
    STA mux_overlay,X
    TAY
    LDA mux_end,X
    STA mux_end,Y
    JMP next
deferred
    LDA mux_diag
    CMP #7
    BEQ next
    LDA mux_y,X
    CMP #220 ; return to the game IRQ before line 220
    BCS next
    SEC
    SBC #MUX_LEAD
    CMP mux_first
    BCC waiting
    BEQ waiting
    LDA mux_y,X
    ; Insertion sort just the remaining eligible overlays by Y.
    LDY mux_count
    STX mux_slot
shift
    CPY #0
    BEQ insert
    LDX mux_order-1,Y
    CMP mux_y,X
    BCS insert
    PHA
    TXA
    STA mux_order,Y
    PLA
    DEY
    JMP shift
insert
    LDX mux_slot
    TXA
    STA mux_order,Y
    INC mux_count
    JMP next
waiting
    LDY mux_wait_count
    TXA
    STA mux_waiting,Y
    INC mux_wait_count
next
    INX
    CPX #8
    BCC actor
plan
    LDY mux_plan_pos
    CPY mux_count
    BCS done
    LDX mux_order,Y
    LDA mux_y,X
    SEC
    SBC #MUX_LEAD
    STA mux_candidate
    SEC
    SBC mux_last
    BCC skip
    CMP #MUX_GAP
    BCC skip
    LDY #0
late
    LDA mux_end,Y
    CMP mux_candidate
    BCC event
    INY
    CPY #8
    BCC late
    JMP skip
event
    ; A is the last reserved line of this channel. Program the accent
    ; as soon as both DMA and the previous IRQ allow it, so actors on
    ; the same row can receive independent colors before their common Y.
    CLC
    ADC #1
    STA mux_candidate
    LDA mux_last
    CLC
    ADC #MUX_GAP
    CMP mux_candidate
    BCC +
    STA mux_candidate
+   TYA
    STA mux_overlay,X
    LDA mux_y,X
    CLC
    ADC #22
    STA mux_end,Y
    LDY mux_event_count
    TXA
    STA mux_event_actor,Y
    LDA mux_candidate
    STA mux_event_line,Y
    STA mux_actor_line,X
    STA mux_last
    INC mux_event_count
skip
    INC mux_plan_pos
    JMP plan
done
    RTS
.pend

; Fixed 7-row enemy table. Borrow the final row's channel for row 2,
; then restore it at line 200. Every reuse is at least 48 lines apart.
mux_score_card .proc
    INC mux_title
    LDX #6
-   LDA slots,X
    STA mux_overlay,X
    LDA times,X
    STA mux_actor_line,X
    DEX
    BPL -
    LDX #4
-   LDA actors,X
    STA mux_event_actor,X
    TAY
    LDA times,Y
    STA mux_event_line,X
    DEX
    BPL -
    LDA #5
    STA mux_event_count
    RTS
slots  .byte 2,3,4,5,6,0,7
times  .byte 200,160,136,112,88,0,0
actors .byte 4,3,2,1,0
.pend

mux_render_irq .proc
    LDA #1
    STA $d019
    LDA mux_paired
    BEQ *+5
    JMP pairs
    LDA mux_phase
    CMP #1
    BNE reuse
    ; A refill can interrupt the update. Keep static bases visible.
    LDA $0319
    CMP #$c0
    BEQ +
    LDA #0
    STA $d015
+   LDX #7
single
    TXA
    ASL A
    TAY
    LDA mux_x,X
    STA $d000,Y
    LDA mux_y,X
    STA $d001,Y
    LDA mux_single,X
    STA $07f8,X
    LDA mux_color,X
    STA $d027,X
    DEX
    BPL single
    LDX #7
initial
    LDY mux_overlay,X
    BMI next
    LDA mux_actor_line,X
    BNE next
    JSR draw_overlay
    BCS next
    LDA mux_diag
    CMP #7
    BNE next
    LDA #3
    STA mux_diag
next
    DEX
    BPL initial
    LDA mux_wait_count
    BEQ schedule
    JSR lend_channels
    JMP schedule
reuse
    LDY mux_event_next
    LDX mux_event_actor,Y
    LDA mux_borrowed
    AND power_of_2_tbl,X
    BEQ +
    JSR restore_base
+   LDY mux_overlay,X
    JSR draw_overlay
    BCS +
    LDA #3
    STA mux_diag
+   INC mux_event_next
schedule
    LDX mux_event_next
    CPX mux_event_count
    BCS finish
    LDA mux_event_line,X
    STA $d012
    LDA #2
    STA mux_phase
    JMP commit
finish
    LDA #0
    STA mux_phase
    LDA #220
    STA $d012
commit
    .if MUX_DIAGNOSTICS
    LDA mux_diag
    STA $d020
    .endif
    LDA mux_msb
    STA $d010
    LDA mux_multi
    STA $d01c
    LDA mux_enable
    STA $d015
    LDA mux_phase
    BNE restore_irq
resume_voice
    ; The firmware owns $df85. Masking DIR while planning sprites
    ; starves the speech FIFO in 64E. Queue only the start of a word.
    JSR star_after_sprites
    BNE restore_irq
    LDA MV_pending
    BEQ restore_irq
    JSR magic_voice.start_word
restore_irq
    JMP irq_return

; The 20x18 masks have three empty bottom rows. Enter the IRQ
; at Y+14 and wait for the last visible row's fetch at Y+18.
pairs
    LDA mux_phase
    CMP #1
    BEQ *+5
    JMP replace
    LDA $0319
    CMP #$c0
    LDA #0
    BCS +
    STA $d015
+   STA mux_msb
    LDY mux_count
    CPY #5
    BCS full
    LDA enables-1,Y
    STA mux_enable
    DEY
    JMP first
enables .byte 3,15,63,255
full
    LDA #$ff
    STA mux_enable
    LDY #3
    LDX mux_paired
    DEX
    BEQ first
    LDA #0
    STA mux_slot
fixed
    LDX mux_order,Y
    STY mux_candidate
    TYA
    ASL A
    TAY
    JSR write_single
    LDY mux_slot
    LDX mux_waiting,Y
    INC mux_slot
    LDA mux_candidate
    ASL A
    TAY
    INY
    JSR write_single
    LDY mux_candidate
    DEY
    LDX mux_slot
    INX
    CPX mux_paired
    BCC fixed
first
    LDX mux_order,Y
    JSR write_pair
    DEY
    BPL first
    LDA mux_event_count
    BNE *+5
    JMP worluk_check
    ; Pair mode does not need the per-actor IRQ lines. Cache the
    ; successive D010 values there while there is ample raster time.
    LDA mux_msb
    STA mux_candidate
    ; NTSC can reach the first sprite while the four handoffs are
    ; still being cached. The pairs and D010 are already complete.
    LDA mux_multi
    STA $d01c
    STA boom_modes
    LDA mux_enable
    STA $d015
    LDY #0
cache
    LDX mux_event_actor,Y
    ; Compute D01C before the tightly timed pair handoff.
    LDA mux_tint,X
    CMP #$12
    LDA boom_modes,Y
    AND pair_clear,Y
    BCC +
    ORA boom_bits,Y
+   STA boom_modes+1,Y
    TYA
    ASL A
    STA mux_overlay,X
    LDA mux_original_msb
    AND power_of_2_tbl,X
    BEQ clear
    LDA mux_candidate
    ORA pair_bits,Y
    JMP save
clear
    LDA mux_candidate
    AND pair_clear,Y
save
    STA mux_candidate
    STA mux_actor_line,Y
    INY
    CPY mux_event_count
    BCC cache
    LDA mux_event_line
    STA $d012
    LDA #2
    STA mux_phase
    JMP restore_irq
replace
    ; All pairs stay enabled. Only D010 and D01C change among the shared
    ; registers. Y and pointers first, X after the final visible row.
    LDY mux_event_next
wait_tail
    LDX mux_event_actor,Y
    ; Absolute stores leave enough time for back-to-back changes
    ; across a badline. Y stays the event index through the whole chain.
    JMP select_pair
pair_done
    INY
    STY mux_event_next
    CPY mux_event_count
    BCS last_pair
    LDA $d012
    CLC
    ADC #3
    CMP mux_event_line,Y
    BCS wait_tail
    LDA mux_event_line,Y
    STA $d012
    ; A voice NMI between raster IRQs must not postpone the whole
    ; frame. If the deadline passed without an IRQ, continue in place.
    CMP $d012
    BCS on_time
    LDA $d019
    AND #1
    BNE on_time
    JMP replace
on_time
    JMP restore_irq
last_pair
    LDA $d010
    STA mux_msb
    LDA $d01c
    STA mux_multi
    LDA #0
    STA mux_phase
    LDA #220
    STA $d012
after_pairs
    JMP resume_voice
select_pair
    .for pair := 0, pair < 4, pair += 1
        .if pair < 3
            CPY #pair
            BNE +
        .endif
        ; The upper sprite can finish earlier than a queued IRQ.
        LDA mux_pair_y+pair
        CLC
        ADC #17
-       CMP $d012
        BCS -
        LDA mux_y,X
        STA $d001+4*pair
        STA $d003+4*pair
        LDA mux_accent,X
        STA $07f8+2*pair
        LDA mux_maskptr,X
        STA $07f9+2*pair
        LDA boom_modes+1+pair
        STA $d01c
        LDA mux_tint,X
        STA $d027+2*pair
        LDA mux_color,X
        STA $d028+2*pair
        LDA mux_actor_line+pair
        STA $d010
        LDA mux_x,X
        STA $d000+4*pair
        STA $d002+4*pair
        JMP pair_done
+
    .endfor

write_single
    LDA mux_single,X
    STA $07f8,Y
    LDA mux_color,X
    STA $d027,Y
    LDA mux_original_msb
    AND power_of_2_tbl,X
    BEQ +
    LDA mux_msb
    ORA power_of_2_tbl,Y
    STA mux_msb
+   TYA
    ASL A
    TAY
    LDA mux_y,X
    STA $d001,Y
    LDA mux_x,X
    STA $d000,Y
    RTS

write_pair
    STY mux_slot
    TYA
    ASL A
    ASL A
    TAY
    LDA mux_y,X
    STA $d001,Y
    STA $d003,Y
    LDA mux_x,X
    STA $d000,Y
    STA $d002,Y
    TYA
    LSR A
    TAY
    LDA mux_accent,X
    BNE +
    LDA #15
+   STA $07f8,Y
    LDA mux_maskptr,X
    STA $07f9,Y
    LDA mux_tint,X
    STA $d027,Y
    CMP #$12
    BNE +
    JSR boom_mode_y
+
    LDA mux_color,X
    STA $d028,Y
    TYA
    STA mux_overlay,X
    LDY mux_slot
    LDA mux_original_msb
    AND power_of_2_tbl,X
    BEQ pair_low
    LDA mux_msb
    ORA pair_bits,Y
    JMP pair_store
pair_low
    LDA mux_msb
    AND pair_clear,Y
pair_store
    STA mux_msb
    STA $d010
    RTS
pair_bits .byte 3,12,48,192
pair_clear .byte 252,243,207,63

; Only lend channels whose owners already have their own IRQ.
; Do not delay the first sprite DMA for an optional extra layer.
lend_channels
    LDY mux_loan_index
    CPY mux_event_count
    BCS stop
    LDA $d012
    CMP #41
    BCS stop
    LDX mux_wait_count
    BEQ stop
    DEX
    LDA mux_waiting,X
    TAX
    LDA mux_y,X
    CLC
    ADC #22
    CMP mux_event_line,Y
    BCS later
    DEC mux_wait_count
    LDA mux_event_actor,Y
    STA mux_overlay,X
    TAY
    JSR draw_overlay
    BCS lend_channels
    LDY mux_slot
    LDA power_of_2_tbl,Y
    ORA mux_borrowed
    STA mux_borrowed
later
    INC mux_loan_index
    JMP lend_channels
stop
    RTS

; Always restore the owner's complete bitmap before testing its own
; accent. The logic can already be changing the next frame's D010.
restore_base
    JSR boom_clear_x
    TXA
    ASL A
    TAY
    LDA mux_x,X
    STA $d000,Y
    LDA mux_y,X
    STA $d001,Y
    LDA mux_single,X
    STA $07f8,X
    LDA mux_color,X
    STA $d027,X
    LDA mux_original_msb
    EOR mux_msb
    AND power_of_2_tbl,X
    EOR mux_msb
    STA mux_msb
    RTS

draw_overlay
    STY mux_slot
    LDA mux_title
    BEQ gameplay
    CPX #0
    BEQ *+5
    JMP ready
    LDA mux_y
    STA $d001
    JMP ready
gameplay
    ; A split sprite can lose foreground priority to another actor.
    ; Keep both single sprites when the visible bounds intersect.
    ; The arcade bitmaps occupy 20x18 pixels inside the 24x21 sprites.
    ; Only the legacy fallback draws independent accents. Shared
    ; overlap checks make room for the four timed pair routines.
    STX mux_candidate
    LDY #7
other
    LDA mux_x,X
    SEC
    SBC mux_x,Y
    CLC
    ADC #19
    CMP #39
    BCS skip_other
    CPY mux_candidate
    BEQ skip_other
    LDA mux_y,X
    SEC
    SBC mux_y,Y
    CLC
    ADC #17
    CMP #35
    BCS skip_other
    LDA mux_saved_enable
    AND power_of_2_tbl,Y
    BEQ skip_other
    LDA mux_ptr,Y
    CMP #$d6
    BEQ skip_other
    ; Low bytes alone alias actors on opposite sides of the maze.
    LDA mux_original_msb
    AND power_of_2_tbl,X
    BEQ low_other
    LDA mux_original_msb
    AND power_of_2_tbl,Y
    BNE cancel
    LDA mux_x,Y
    CMP #237
    BCS cancel
    BCC skip_other
low_other
    LDA mux_original_msb
    AND power_of_2_tbl,Y
    BEQ cancel
    LDA mux_x,X
    CMP #237
    BCS cancel
skip_other
    DEY
    BPL other
    ; Abort a delayed switch if DMA left too little time to commit.
    LDA mux_phase
    CMP #2
    BNE ready
    LDA mux_y,X
    SEC
    SBC $d012
    BCC cancel
    CMP #5
    BCS ready
cancel
    LDA #$ff
    STA mux_overlay,X
    SEC
    RTS
ready
    LDY mux_slot
    LDA mux_enable
    ORA power_of_2_tbl,Y
    STA mux_enable
    LDA mux_msb
    AND power_of_2_tbl,X
    BEQ low
    LDA mux_msb
    ORA power_of_2_tbl,Y
    JMP set
low
    LDA power_of_2_tbl,Y
    EOR #$ff
    AND mux_msb
set
    STA mux_msb
    TYA
    ASL A
    TAY
    LDA mux_x,X
    STA $d000,Y
    LDA mux_y,X
    STA $d001,Y
    LDY mux_slot
    JSR boom_overlay
    ; The lower numbered channel wins. It must carry the detail,
    ; otherwise the full silhouette would hide it.
    CPX mux_slot
    BCC detail_first
    LDA mux_maskptr,X
    STA $07f8,X
    LDA mux_accent,X
    STA $07f8,Y
    LDA mux_tint,X
    STA $d027,Y
    CLC
    RTS
detail_first
    LDA mux_title
    BEQ +
    CPX #1
    BNE +
    JMP worluk_card
+   LDA mux_maskptr,X
    STA $07f8,Y
    LDA mux_color,X
    STA $d027,Y
    LDA mux_accent,X
    STA $07f8,X
    LDA mux_tint,X
    STA $d027,X
    CLC
    RTS
.pend

    .cerror * > $a000, "PRG data outside BASIC RAM"

mux_irq_exit = mux_render_irq.restore_irq
mux_pair_done = mux_render_irq.pair_done
