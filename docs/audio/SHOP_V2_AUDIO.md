# Curiosity Shop v2: audio

Restrained, physical, no casino sounds (see [SHOP_PRESENTATION_V2](../design/SHOP_PRESENTATION_V2.md) "Audio hooks", [AUDIO_RUNTIME](AUDIO_RUNTIME.md)). Every cue goes through `Presentation/Audio/AudioPlayer`; nothing is uploaded and no id is invented.

## Hooks that use existing approved cues

| Moment | Cue (SoundRegistry) |
|---|---|
| open the shop / panel paper | `UI_Paper_Open` (via `Motion.panelIn`) |
| category tag change | `UI_Tab` |
| pack selected on the tray | `UI_Press_Secondary` |
| BUY pressed (the wax seal stamp), the PAID stamp, the active tag's wax dot | `UI_Stamp` (via `Motion.stamp`, masks and rate limits already in the registry) |
| purchase confirmed (server push or balance) | `UI_Success` |
| cancelled or failed prompt (the knock) | `UI_Back` |
| focus and press on tags, slots and the ticket | the existing `Ink/Feel` hover, focus and press cues |

## Missing (no cue exists; the moment stays silent)

| Moment | What it should be | Notes |
|---|---|---|
| pack lands on the pad / tray step knock | a soft wood knock | `WOOD_HEAVY` |
| coins on the pad, the confirmation hop | two or three coin clinks, grouped and never a payout roll | `UI_Coin_Gain` (`SPK_UI_Coin_Gain`) is a gain cue; it was NOT reused so no rising or payout feel is introduced |
| the VAULT's spill | one soft pour | optional |
| candle flare | a small flare whoosh | `CANDLE_FLARE` / `CANDLE_WAKE` |
| a granted receipt | the counter bell, one single note | optional |

No rising pitch ladders, no jackpot stingers, no reel sounds. Add cues through the owner-approved path (`tools/audio/apply-uploads.mjs`); nothing in the shop plays them until then.
