; High scores on the left, controls on the right. Draw after the
; ordinary title text so its Magic Voice call still runs exactly once.
title_controls .proc
    jsr high_score.print
    .enc "2x1"

    line .macro row, col, color, label
        ldx #len(\label)-1
-       ldy text,x
        lda print_2x1_letter.top_char,y
        sta $0400+40*\row+\col,x
        lda print_2x1_letter.bottom_char,y
        sta $0428+40*\row+\col,x
        lda #\color
        .if \row != 6
            cpx #2
            bcs +
            lda #1
+
        .endif
        sta $d800+40*\row+\col,x
        sta $d828+40*\row+\col,x
        dex
        bpl -
        jmp skip
text    .text \label
skip
    .endm

    .line  6,23,10,"controls"
    .line  9,18,14,"f1 one player"
    .line 12,18,14,"f3 two players"
    .line 15,18, 7,"f5 computer partner"
    .line 18,18,14,"f7 toggle stars"
    rts
.pend
