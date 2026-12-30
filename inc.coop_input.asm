; The normal fire buttons retain their original port assignments.
; F1 and F5 let either joystick drive the yellow Worrior.
coop_mode .byte 0   ; 0 original, 1 F1, 2 F5
coop_reset
    lda #0
    sta coop_mode
    lda #5
    sta irq_timer_sec
    rts

coop_keys
    lda #$fe
    sta CIA1_JOY_KEY1
    lda CIA1_JOY_KEY2
    ldy #$7f
    sty CIA1_JOY_KEY1
    and #$70
    cmp #$60
    beq coop_f1
    cmp #$50
    beq coop_f3
    cmp #$30
    beq coop_f5
    lda irq_timer_sec
    beq coop_timeout
    jmp check_if_game_is_started._check
coop_timeout
    ldx #0
    beq coop_selected
coop_f1
    lda #1
    sta coop_mode
    ldx #$ff
    bne coop_selected
coop_f5
    lda #2
    sta coop_mode
    lda #0
    sta coop_clock
    ldx #65
-   sta coop_visits,x
    dex
    bpl -
coop_f3
    ldx #STARTING_EXTRA_LIVES
coop_selected
    jmp check_if_game_is_started._fire_pressed

coop_launch
    cpx #0
    bne coop_read
    lda coop_mode
    cmp #2
    bne coop_port
    lda #3
    sta coop_dir
    lda #$fe
    sta coop_stick
    rts

coop_move
    cpx #0
    bne coop_read
    lda coop_mode
    cmp #2
    bne coop_port
    jmp coop_think
coop_port
    lda CIA1_JOY_KEY1,x
    rts
coop_read
    lda coop_mode
    beq coop_port
    cpx #0
    beq coop_cached
    lda CIA1_JOY_KEY1
    and CIA1_JOY_KEY2
    rts
coop_cached
    lda coop_stick
    rts

coop_stick .byte $ff
coop_dir .byte 3
coop_clock .byte 0
coop_visits .fill 66,0
coop_buttons .byte $fe,$fd,$fb,$f7
coop_dx .byte 0,0,$ff,1
coop_dy .byte $ff,1,0,0
coop_step .byte -11 & 255,11,255,1
coop_score .fill 4
coop_x .byte 0
coop_y .byte 0
coop_col .byte 0
coop_row .byte 0
coop_cell .byte 0
coop_friend .byte 0
coop_range .byte 0
coop_best .byte 0
coop_choice .byte 0

; The two unused ends of the packed sprite tables also leave room for
; the PAL voice hook. Install only with the recognised Magic Voice driver.
voice_pal_install
    sta voice_feed_ready.block_end+1
    PTR_SET mux_render_irq.resume_voice+1, voice_pal_border
    rts
voice_pal_border .proc
    ; After the last channel handoff allow an extra sixteen lines for
    ; a speech block expansion coinciding with an explosion cache fill.
    lda $0319
    cmp #$c0
    bne done
    lda $d012
    cmp #198
    bcs done
    lda #204
    sta $d012
done
    jmp star_after_sprites
.pend
