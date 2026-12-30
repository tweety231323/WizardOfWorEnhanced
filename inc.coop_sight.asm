; Screen character under the centre is at row+1, col+4. The game
; maintains monster and projectile markers here, even during invisibility.
; Private self-modifying operands leave the interrupt scratch pointers alone.
coop_ray
    lda #0
    sta coop_range
    sta coop_distance
    lda coop_origin_lo
    clc
    adc #4
    sta coop_probe+1
    lda coop_origin_hi
    adc #0
    sta coop_probe+2
coop_advance
    inc coop_distance
    lda coop_probe+1
    clc
    adc coop_lo,x
    sta coop_probe+1
    lda coop_probe+2
    adc coop_hi,x
    sta coop_probe+2
coop_probe
    lda $ffff
    cmp #FLOOR
    beq coop_continue
    cmp #MONSTER_CENTER
    beq coop_seen
    cmp #MONSTER_HEAD
    beq coop_seen
    cmp #MONSTER_BULLET_H
    beq coop_warning
    cmp #MONSTER_BULLET_V
    beq coop_warning
    cmp #PLAYER_BULLET_H
    beq coop_continue
    cmp #PLAYER_BULLET_V
    beq coop_continue
    lda coop_distance
    cmp #2
    rts
coop_warning
    lda #$80
    bne coop_found
coop_seen
    lda coop_distance
coop_found
    sta coop_range
    sec
    rts
coop_continue
    lda coop_distance
    cmp #31
    bcc coop_advance
    rts
    .byte 0
coop_origin_lo .byte 0
coop_origin_hi .byte 0
coop_distance .byte 0
coop_lo .byte 216,40,255,1
coop_hi .byte 255,0,255,0

; Suppress shots along the partner's lane (allow some lateral motion).
; Keep Y, the screen row.
coop_guard
    ldx #$ff
    lda actor_type_tbl+1
    cmp #2
    bne coop_safe
    lda VIC_S1Y
    sec
    sbc VIC_S0Y
    clc
    adc #12
    cmp #25
    bcs coop_vertical
    ldx #2
    lda VIC_S1X
    sec
    sbc #55
    cmp coop_x
    bcc coop_safe
    inx
    bne coop_safe
coop_vertical
    lda VIC_S1X
    sec
    sbc #55
    cmp coop_x
    bcc coop_left
    sbc coop_x
    cmp #13
    bcs coop_safe
    bcc coop_same
coop_left
    sec
    sbc coop_x
    cmp #244
    bcc coop_safe
coop_same
    ldx #0
    lda VIC_S1Y
    cmp VIC_S0Y
    bcc coop_safe
    inx
coop_safe
    stx coop_friend
    rts

coop_track
    ldx #7
-   lda actor_type_tbl,x
    beq +
    bmi +
    txa
    asl
    tay
    lda VIC_S0X,y
    sec
    sbc #55
    cmp coop_x
    beq coop_track_y
    ldx #2
    bcc coop_bonus
    inx
coop_bonus
    lda #60
    sta coop_score,x
coop_track_y
    lda VIC_S0Y,y
    cmp VIC_S0Y
    beq coop_done
    ldx #0
    bcc coop_bonus_y
    inx
coop_bonus_y
    lda #60
    sta coop_score,x
coop_done
    rts
+   dex
    cpx #2
    bcs -
    rts
