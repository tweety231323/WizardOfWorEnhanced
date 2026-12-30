; The CPU sees RAM here. The VIC sees character ROM, so graphics are
; installed into the active custom charset and page two at startup.
scenery_init .proc
    JSR init_cset
    LDA #4
    STA boom_phase
    LDA #3
    STA boom_phase+1
    LDX #63
-   LDA #0
    CPX #54
    BCS +
    LDA boom_frame4+54,X
+   STA $0280,X
    LDA #0
    CPX #54
    BCS +
    LDA boom_frame3+54,X
+   STA $02c0,X
    DEX
    BPL -
    LDA #0
    LDX #127
-   STA $0c80,X
    DEX
    BPL -
    RTS
.pend

; The VIC sees character ROM at $1000. Keep two working pairs in RAM
; visible to it. Only refresh between frames, at most one copy per IRQ.
boom_phase = $40d2
boom_busy = $40d4
boom_loaded = $40d6
boom_actor = $40d7
boom_modes = $40d8
boom_contrast .proc
    LDA mux_y,X
    CMP #255
    BNE +
    CMP mux_x,X
    BNE +
    LDA #15
    RTS
+
    LDA #14
    STA $d025
    LDA #7
    STA $d026
    LDA animation_counter_tbl,X
    CMP #5
    BCC +
    LDA #4
+   LDY #0
    CMP boom_phase
    BEQ use
    INY
    CMP boom_phase+1
    BEQ use
    DEY
    BIT boom_loaded
    BMI choose
    LDY boom_busy
    BEQ +
    LDY boom_busy+1
    BNE choose
    INY
+   STA boom_phase,Y
    STX boom_actor
    TAX                  ; use the clamped phase for the copy as well
    TYA
    BEQ +
    LDY #64
+   JSR boom_copy
    LDX boom_actor
    LDY boom_busy
    JMP use
choose
    ; A third distinct phase shares the closest resident image.
    LDA animation_counter_tbl,X
    ASL A
    SEC
    SBC boom_phase
    BCC smaller
    CMP boom_phase+1
    BCC smaller
    LDA boom_phase
    CMP boom_phase+1
    BCS first
    BCC second
smaller
    LDA boom_phase
    CMP boom_phase+1
    BCC first
second
    LDY #1
    BNE use
first
    LDY #0
use
    LDA #1
    STA boom_busy,Y
    TYA
    CLC
    ADC #10
    STA mux_accent,X
    ADC #3
    STA mux_maskptr,X
    LDA boom_phase,Y
    TAY
    LDA body,Y
    STA mux_color,X
    LDA detail,Y
    STA mux_tint,X
    LDA mux_maskptr,X
    RTS
body   .byte 2,2,7,14,2
detail .byte $12,$12,2,2,14 ; bit 4 marks Multicolor, VIC reads low nibble
.pend

bonus_yellow .byte 7,7,7,7,2,7,7,7,7
bonus_blue   .byte 6,6,6,6,2,6,6,6,6

; The hardware star generator uses a 17-bit XNOR register (bits 0,12).
; Use its sequence for stationary subcell positions and independent
; brightness changes. Only decorate blank, non-walkable cells. The floor,
; bullet lanes, radar, text and all collision markers remain untouched.
scenery_draw .proc
    ; Only the corners of a 3x3 dungeon block can contain $00.
    ; Avoid scanning all 1000 cells while the level is being drawn.
    LDY #star_count-1
-   .for page := 0, page < 4, page += 1
        LDX star_offsets+page*star_count,Y
        BEQ +
        LDA $0400+page*$100,X
        BNE +
        LDA star_light+page*star_count,Y
        AND #15
        ORA #$90
        STA $0400+page*$100,X
        LDA #5
        STA $d800+page*$100,X
+
    .endfor
    DEY
    BPL -
    ; One red equipment tile per reserve. No VIC sprite budget required.
    LDA #2
    .for base in ($06f1,$06d3,$06f4,$067c,$0604,$06d0,$0658,$05e0)
        STA base+$d400+41
    .endfor
    JMP draw_score_boxes
.pend

; Screen codes $90-$9f replace only $00. Like $00 they block movement
; and shots, and must be ignored by the 3x3 damage scan.
scenery_hitbox .proc
    CMP #$90
    BCC original
    CMP #$a0
    BCS original
    JMP check_hitbox_of_current_actor.next_cell
original
    STY $0e
    TAY
    JMP check_hitbox_of_current_actor.resume_collision
.pend

; Refresh the original eight glyphs per video frame, using the
; pre-tick counter even when PAL is about to execute a second tick.
star_row .sfunction i, $0c80+i*8+((i*3+(i/8)*5)&7)
scenery_tick .proc
    LDX random_number
    TXA
    LSR A
    BCS odd
    .for i := 0, i < 8, i += 1
        LDA star_light+(i*13),X
        AND #($80 >> ((i*5+2)&7))
        STA star_row(i)
    .endfor
    JMP game_tick
odd
    .for i := 8, i < 16, i += 1
        LDA star_light+(i*13),X
        AND #($80 >> ((i*5+2)&7))
        STA star_row(i)
    .endfor
    JMP game_tick
.pend

star_seed := 0
star_count = 112
star_offsets
    .for page := 0, page < 4, page += 1
        .for i := 1, i < 256, i += 1
            col := (page*256+i) % 40
            row := (page*256+i) / 40
            star_seed := (star_seed >> 1) | (((star_seed ^ (star_seed >> 12) ^ 1) & 1) << 16)
            corner := row < 18 && col >= 3 && col <= 35 && col % 3 != 1 && row % 3 != 1
            margin := row < 12 && (row < 5 || row >= 10) && (col < 2 || col > 36)
            beside_radar := row >= 18 && row < 25 && ((col >= 10 && col <= 12) || (col >= 26 && col <= 28))
            .if corner || (margin && (star_seed & 1) != 0) || (beside_radar && (star_seed & 7) < 3)
                .byte i
            .endif
        .endfor
        .fill star_offsets+(page+1)*star_count-*,0
    .endfor
; Use blank cells only, also when the previous maze is visible.
star_clear
    JSR clear_screen
    JMP star_backdrop
star_ready
    JSR star_backdrop
    JMP get_ready_go_screen
star_backdrop .proc
    LDX #3
page
    LDA offsets,X
    CLC
    ADC #<star_light
    STA random+1
    LDA #>star_light
    ADC #0
    STA random+2
    TXA
    ORA #4
    STA check+2
    STA put+2
    ORA #$d8
    AND #$fb
    STA color+2
    LDY #231
    CPX #3
    BEQ check
    LDY #255
check
    LDA $0400,Y
    BNE next
    ; Score boxes recolor even blank cells in the bottom three rows.
    CPX #3
    BNE random
    CPY #112
    BCC random
    TYA
    SBC #112          ; CPY left carry set
-   SEC
    SBC #40
    BCS -
    ADC #40
    CMP #10
    BCC next
    CMP #30
    BCS next
random
    LDA star_light,Y
    CMP #$90
    BCS next
    EOR offsets,X
    AND #15
    ORA #$90
put
    STA $0400,Y
    LDA #5
color
    STA $d800,Y
next
    DEY
    BNE check
    DEX
    BPL page
    RTS
offsets .byte 0,57,127,183
.pend

star_light
    .for i := 0, i < 256+15*13, i += 1
        .for b := 0, b < 8, b += 1
            star_seed := (star_seed >> 1) | (((star_seed ^ (star_seed >> 12) ^ 1) & 1) << 16)
        .endfor
        .byte (star_seed | (star_seed >> 8)) & 255
    .endfor

    .include "inc.boom.asm"
boom_copy .proc
    LDA #$80
    STA boom_loaded
    TXA
    ASL A
    TAX
    LDA targets,X
    STA dispatch+1
    LDA targets+1,X
    STA dispatch+2
    LDX #0
dispatch
    JMP $ffff
targets
    .for i := 0, i < 5, i += 1
        .word loops+i*(loops_end-loops)/5
    .endfor
loops
    .for src in (boom_frame0,boom_frame1,boom_frame2,boom_frame3,boom_frame4)
-       .for off := 0, off < 54, off += 6
            LDA src+off,X
            STA $0340+off,Y
            LDA src+54+off,X
            STA $0280+off,Y
        .endfor
        INY
        INX
        CPX #6
        BNE -
        RTS
    .endfor
loops_end
.pend
boom_copy_end

boom_bits .byte 1,4,16,64
boom_reset .proc
    STA boom_busy
    STA boom_busy+1
    STA boom_loaded
    STA mux_wait_count
    STA mux_loan_index
    STA mux_borrowed
    LDX mux_paired
    STX last_pairs
    LDX mux_count
    STX last_count
    RTS
.pend

boom_mode_y .proc
    LDA power_of_2_tbl,Y
    ORA mux_multi
    STA mux_multi
    RTS
.pend
boom_clear_x .proc
    LDA power_of_2_tbl,X
    EOR #$ff
    AND mux_multi
    STA mux_multi
    RTS
.pend
boom_overlay .proc
    LDA power_of_2_tbl,Y
    EOR #$ff
    AND mux_multi
    STA mux_multi
    LDA mux_tint,X
    CMP #$12
    BNE done
    CPX mux_slot
    BCS upper
    LDA power_of_2_tbl,X
    JMP set
upper
    LDA power_of_2_tbl,Y
set
    ORA mux_multi
    STA mux_multi
done
    RTS
.pend

; Reuse the last permutation only for an identical set of active actors.
; Most moves leave the order unchanged. Repair a crossing locally,
; breaking ties by actor number just like the full insertion sort.
last_pairs = $40dd
last_count = $40de
last_mask = $40df
reuse_order .proc
    LDA last_mask
    LDX mux_enable
    STX last_mask
    CMP last_mask
    BNE miss
    LDA last_pairs
    BEQ miss
    LDA last_count
    CMP #5
    BCC miss
    LDY #0
loop
    LDX mux_order,Y
    LDA mux_accent,X
    BEQ miss
    LDA mux_y,X
    CPY #0
    BEQ save
    CMP mux_pair_y-1,Y
    BCC cross
    BNE save
    TXA
    CMP mux_order-1,Y
    BCC cross
    LDA mux_y,X
save
    STA mux_pair_y,Y
    INY
    CPY last_count
    BNE loop
    STY mux_count
    SEC
    RTS
cross
    ; The prefix is sorted. Insert the crossing actor directly instead
    ; of rescanning the prefix or restarting the full sort after swaps.
    STY mux_candidate
shift
    LDA mux_order-1,Y
    STA mux_order,Y
    LDA mux_pair_y-1,Y
    STA mux_pair_y,Y
    DEY
    BEQ place
    LDA mux_y,X
    CMP mux_pair_y-1,Y
    BCC shift
    BNE place
    TXA
    CMP mux_order-1,Y
    BCC shift
place
    TXA
    STA mux_order,Y
    LDA mux_y,X
    STA mux_pair_y,Y
    LDY mux_candidate
    INY
    CPY last_count
    BNE loop
    STY mux_count
    SEC
    RTS
miss
    CLC
    RTS
.pend

; A hidden Garwor or Thorwor can also be hit. Publish the pointer and
; enable bit together without losing an IRQ update for another actor.
show_monster_boom .proc
    PHP
    SEI
    STA SPRITE_PTR,Y
    LDA irq_timer_frame
    STA boom_mark,Y
    LDA VIC_D015
    ORA power_of_2_tbl,Y
    STA VIC_D015
    PLP
    RTS
.pend

; One timestamp per actor. The existing game clock counts 65..1 and
; runs at roughly 60 ticks/s on both machines. Never write that clock.
boom_mark = $40e0
boom_ticks = 8
show_player_boom .proc
    STA SPRITE_PTR,X
    LDA irq_timer_frame
    STA boom_mark,X
    LDA #BOOM1               ; caller branches on nonzero
    RTS
.pend

boom_step .proc
    INC VIC_D027,X
    ; A = current clock. Compute mark - A modulo 65.
    EOR #$ff
    SEC
    ADC boom_mark,X
    BCS +
    ADC #65
+   CMP #boom_ticks
    BCC wait
    ; Advance from the old mark so late polls never accumulate drift.
    LDA boom_mark,X
    SEC
    SBC #boom_ticks
    BCS +
    ADC #65
+   STA boom_mark,X
    SEC
wait
    RTS
.pend

; Polling the main loop can lag by a frame or two. Stop displaying
; the final sparks on time even while waiting for the death handler.
boom_snapshot .proc
    LDY animation_counter_tbl,X
    BNE draw
    LDY actor_type_tbl,X
    BNE draw
    SEC
    SBC irq_timer_frame
    BCS +
    ADC #65
+   CMP #boom_ticks+1
    BCC draw
    LDA #NO_SPRITE
    STA mux_ptr,X
    JMP mux_prepare.retire
draw
    JSR boom_contrast
    JMP mux_prepare.use_single
.pend

; The Magic Voice RAM driver saves A/X/Y just like the KERNAL IRQ.
; While its DIR source is masked, let raster writes interrupt a long
; refill. Conversely, finish a handoff already in progress before
; entering the decoder. Never open IRQs over a partially built plan.
voice_install .proc
    LDA #0
    STA rendering
    STA postponed
    LDA is_MV_missing
    BNE done
    LDX #8
-   LDA $c056,X
    CMP calls,X
    BNE done
    DEX
    BPL -
    ; The normal IRQ path has no cycles to spare on Y+22 fixtures.
    ; Install the entry/exit hooks only with a matching RAM driver.
    PTR_SET $0314, begin
    PTR_SET finish_irq+1, finish
    PTR_SET finish_plan.regular+1, finish
    PTR_SET mux_irq_exit+1, finish
    PTR_SET $fffe, banked_irq
    PTR_SET $c057, refill
    LDA #$4c
    JMP voice_setup
done
    RTS
calls .byte $20,$aa,$c0,$20,$25,$a1,$20,$c7,$c0
rendering .byte 0
postponed .byte 0
banked_irq
    PHA
    TXA
    PHA
    TYA
    PHA
begin
    INC rendering
    LDA mux_phase
    BNE +
    JMP mux_original_irq
+   JMP mux_render_irq
refill
    LDA rendering
    BNE defer
    ; A pending VIC interrupt may already be in the KERNAL prologue.
    LDA $d019
    AND #$81
    CMP #$81
    BEQ defer
    ; NTSC has only 43 lines after the game IRQ before line zero.
    ; Avoid starting a long decode just before that IRQ. Finish the
    ; current plan first, then service the request in its epilogue.
    LDA pal_step
    BNE service
    LDA mux_phase
    BNE service
    LDA $d012
    ; Allow for an earlier NTSC game IRQ after the final handoff.
    CMP #184
    BCC service
    CMP #220
    BCS service
    LDA $d01a
    AND #1
    BEQ service
defer
    JMP voice_feed_ready
finish
    DEC rendering
    LDA postponed
    BNE service
    JMP irq_return
service
    ; Save the acknowledgement state before a nested VIC IRQ.
    ; X survives the driver's bank switch and the raster handler.
    LDX postponed
    LDA #0
    STA postponed
    JSR $c0aa
    LDA mux_phase
    BNE preempt
    ; Do not stretch a refill over the long game tick.
    JMP decode
preempt
    CLI
decode
    JSR voice_decode
    SEI
    JMP $c05c
.pend

; Five to seven actors, all pairs static. Preserve logical priority,
; assigning the first 8-count actors adjacent accent/body channels.
crowded_static .proc
    JSR mux_static_pairs
    LDX #0
    LDY mux_count
-   DEY
    LDA mux_order,Y
    STA mux_waiting,X
    INX
    CPY #4
    BNE -
    RTS
.pend
