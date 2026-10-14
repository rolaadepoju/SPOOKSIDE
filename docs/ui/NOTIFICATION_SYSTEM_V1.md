# Notification system V1

**WIP, NOT APPROVED.** Never more than two things talking at once. Preview: [NOTIF](previews/NOTIF.jpg).

| Priority | Examples | Duration | Where | Stacking / replacement | Max visible |
|---|---|---|---|---|---|
| LOW | Saved · Equipped · challenge +1 | 2.5 s | bottom-centre tag (desktop/TV), top-right (phone) | a new LOW replaces the current LOW | 1 |
| MEDIUM | Reward unlocked · Mastery milestone · Next game ready · Level up (missed) | 4 s | top-centre slip under the HUD | queues behind another MEDIUM (max 3 queued; older ones merge into "3 new rewards") | 1, plus 1 LOW |
| HIGH | Connection · Save unavailable · Purchase failed · Match unavailable | until resolved | banner across the top, or the one allowed modal | pre-empts and hides LOW/MEDIUM; never queued | 1 |

Rules:

- **During Live play:** LOW only (and gameplay tips); MEDIUM waits for results or the Hub; HIGH only for connection loss.
- Toasts never cover the HUD strip, the objective line or touch buttons.
- Same message twice within 10 s merges ("Saved").
- Every toast has an icon and words; colour is secondary.
- Reduced Motion: toasts fade, no slide.

## Error states (copy in [UI_COPY_REVIEW_V1](UI_COPY_REVIEW_V1.md))

Profile loading · profile failed · profile read-only · connection interrupted · retry · server unavailable · content unavailable · match admission closed · queue error · teleport failure (Ranked/Custom/Beginner only) · purchase failure · save pending · save failed · custom code invalid · Ranked unavailable · feature coming soon. Each is a banner, toast or (connection only) modal in one of the four tones, with a human sentence and one action. Raw codes appear only as a small support reference.

## Confirmations (only these)

Purchase · Leave match · Return to Hub mid-match (if offered) · Leave Ranked queue · Reset settings · Discard edits (Custom settings, future). Never: equipping, picking, opening panels, claiming, changing a setting.
