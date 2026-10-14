# Shop visual framework V1

**WIP, NOT APPROVED. Framework only.** No runtime, no prices, no products, no Robux-for-Coins, no randomized paid items, no launch-day Robux shop assumed. Templates exist so a future shop looks like SPOOKSIDE; they are not a decision to ship one. Preview: shop row in [COMP-B](previews/COMP-B.jpg), tiles in [MKT-01](previews/MKT-01.jpg).

## Structure (when approved)

Shop is a book like the Locker: ribbons for categories, a **Featured shelf** (max 3 tiles, no timers), a **Permanent catalog** grid, and an **item detail** with the preview doorway.

## Product card

Raised paper panel · art window with the item in a candle pool · name + craft class · **price tag** (candle tag with the currency glyph). Price tag kinds: Coins · Robux (TBD) · Free reward · Group entitlement · Mastery unlock (shows the requirement, never a price).

## States

| State | Look |
|---|---|
| Default | price tag |
| Owned | "Owned" stamp, no tag |
| Equipped | "Equipped" stamp |
| Locked | padlock + requirement |
| Insufficient currency | tag stays + rose-ink "Need 420 more Coins" |
| Confirmation | modal: item art, "Buy {item} for {price}?", Buy / Cancel |
| Purchase pending | button → carved eyes "Buying…", one request |
| Purchase success | "Yours!" stamp + Equip now |
| Error | toast HIGH "Purchase didn't go through. No Coins were spent." |
| Offline | banner "The shop is resting" and the catalog read-only |
| Coming soon | carved-eyes veil |
| Bundle / set | set tile listing every item; set ownership shows "You own 2 of 4"; any proration line is plain text ("Price lowered for items you own") |
| Undo / reversal (only if the 24 h policy is adopted) | "Changed your mind? Undo within 24h" quiet link in item detail |

## Never

Discount slashes, "% OFF", "BEST VALUE", countdown timers, rarity glow, paid random rewards, paid competitive advantage.
