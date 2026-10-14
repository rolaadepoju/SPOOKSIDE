# Ranked visual system V1

**WIP, NOT APPROVED. Low priority for this pass:** the locked/eligibility screen is designed; the queue, results and promotion flows are specified here but not drawn. Preview: [RK-00](previews/RK-00.jpg).

## Theme

Ranked is a **variable mode**, not a new component set: night surfaces become Ranked Deep (`#13283A`), secondary text and bars become silver. Candle still means act. Ranked is a dedicated-server mode, so travel visuals (carved-eyes travel card) are allowed here.

## The ladder (concept marks)

Bronze III · Bronze II · Bronze I · Silver · Gold · Platinum · Diamond · Master · Nightmare · Spookside Legend.

| Tiers | Silhouette | Mark |
|---|---|---|
| Bronze III–I | round seal | crescent + 1–3 pips |
| Silver, Gold | round seal | crescent |
| Platinum, Diamond | eight-point cut star seal | crescent |
| Master | a crescent moon itself | n/a |
| Nightmare | ink mask with carved candle eyes | eyes |
| Spookside Legend | full moon | the Curl |

No shields, no wings, no laurels. Shape changes at tier families so ranks read without colour.

## States and flows

| Moment | Treatment |
|---|---|
| Locked | crest with padlock + "Ranked opens at Level 10" + requirement bars from `RankedEligibility` (level, casual matches, tutorial) |
| Eligible | crest lit (moon glow), "Find a Ranked match" ticket in silver-edged candle |
| Queue | ticket with elapsed time, Leave queue (danger, confirmation) |
| Found | "Match found" stamp + travel card |
| RP gain / loss | "+18 RP" candle / "−12 RP" moon text on the results sheet; bar animates forward only, a loss shows a new bar position without a backwards slide |
| Promotion | the new mark stamps over the old (≤ 3 s), skippable |
| Demotion | quiet: new mark shown, no animation, "Back to Silver. You'll climb again." |
| Unavailable | info banner "Ranked is resting. Casual is open." |

**No in-match rank markers.** Ranks appear on profiles, results and the Ranked screen only.
