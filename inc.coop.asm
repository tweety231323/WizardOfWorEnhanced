; Only called for the blue player in F5 mode. The origin cancels the ninth
; X bit: all legal X positions are in a single 241-pixel interval.
coop_think
    lda VIC_S0X
    sec
    sbc #55
    sta coop_x
    lda VIC_S0Y
    sec
    sbc #53
    sta coop_y
    ora coop_x
    and #7
    beq coop_aligned
coop_hold
    ldx coop_dir
    lda coop_buttons,x
coop_return
    sta coop_stick
    ldx #0
    rts

coop_aligned
    lda coop_x
    lsr
    lsr
    lsr
    sta coop_col
    lda coop_y
    lsr
    lsr
    lsr
    sta coop_row
    tay
    lda screen_line_ptr.lo+1,y
    clc
    adc coop_col
    sta coop_origin_lo
    lda screen_line_ptr.hi+1,y
    adc #0
    sta coop_origin_hi
    jsr coop_guard
    ldx coop_col
    lda coop_grid,x
    bpl *+5
coop_skip_grid
    jmp coop_forward
    clc
    adc coop_rows,y
    sta coop_cell
    bmi coop_skip_grid

    ; Prefer paths not recently visited, with a bias towards a live
    ; radar contact. Never call the game's random generator.
    tay
    inc coop_clock
    lda coop_clock
    sta coop_visits,y
    lda #0
    sta coop_best
    ldx #3
-   lda #48
    sta coop_score,x
    dex
    bpl -
    jsr coop_track
    ldx coop_dir
    inc coop_score,x
    txa
    eor #1
    tax
    lda #28
    sta coop_score,x
    ldx #3
coop_rate
    jsr coop_ray
    bcc coop_next
    lda coop_range
    bne coop_pursue
    lda coop_cell
    clc
    adc coop_step,x
    cmp #66
    bcs coop_rank
    tay
    lda coop_clock
    sec
    sbc coop_visits,y
    cmp #10
    bcs coop_rank
    lda coop_visits,y
    beq coop_rank
    lda coop_score,x
    sec
    sbc #19
    sta coop_score,x
    jmp coop_rank
coop_pursue
    ; A shot or an enemy too close to turn towards is a poor escape.
    cmp #3
    bcc coop_danger
    cmp #$80
    bcs coop_danger
    cpx coop_friend
    beq coop_danger
    lda #120
    sec
    sbc coop_range
    sta coop_score,x
    jmp coop_rank
coop_danger
    lda #4
    sta coop_score,x
coop_rank
    lda coop_score,x
    cmp coop_best
    bcc coop_next
    sta coop_best
    stx coop_choice
coop_next
    dex
    bpl coop_rate
    lda coop_best
    beq coop_forward
    lda coop_choice
    sta coop_dir

; Shots use the previous successful movement heading. Check even when
; retreating, and release fire on the next tick to re-arm the trigger.
coop_forward
    lda firing_status
    beq *+5
coop_release
    jmp coop_hold
    ldx #3
-   lda actor_heading_x_tbl
    cmp coop_dx,x
    bne +
    lda actor_heading_y_tbl
    cmp coop_dy,x
    beq coop_aim
+   dex
    bpl -
    jmp coop_hold
coop_aim
    cpx coop_friend
    beq coop_release
    jsr coop_ray
    lda coop_range
    beq coop_release
    bmi coop_release
    ldx coop_dir
    lda coop_buttons,x
    and #$ef
    jmp coop_return

coop_grid .byte 0,255,255,1,255,255,2,255,255,3,255,255,4,255,255,5,255,255,6,255,255,7,255,255,8,255,255,9,255,255,10
coop_rows .byte 0,128,128,11,128,128,22,128,128,33,128,128,44,128,128,55
