# Monster Select v2 and the Locker book (hero picker)

Status: implemented on branch `worktree-agent-aecdd8bae42e55c38`; headless specs pass, **Studio verification pending** (3D hero,
clips, touch strip, controller focus). All ten launch monsters are reachable with no second page.

## What changed

| Surface | Before | Now |
|---|---|---|
| Monster Select roster | `PER_PAGE = 8` (4 compact), page dots | One roster: 5 + 5 grid, or one touch-scrolling strip on a short canvas. No pages. |
| Controller focus | Per-page rail, LB/RB | Left/right walk all ten and wrap row to row (`MonsterSelectView.neighbor`); up/down hand over to Back and READY. LB/RB still browse. |
| Hero | Static `ViewportFrame` portrait | Live 3D figure (`Presentation/HeroPreview/HeroPreviewPresenter`): equipped skin, idle loop, Select clip on preview, Ready clip on READY |
| Hero words | Name, epithet, attack card | Name, epithet, personality line, ability name + one-line explanation, Mastery candles + caption, skin, ownership, state tag |
| Locked monster | Veil with "Locked" | Previewable. Coin monsters read **600 Coins**; on a Hub **Unlock in Shop** tucks the select away and calls `Books.open("store", monsterId)`; in a Match: "Unlock in the Shop at the Hub". Level-locked monsters show "Unlocks at Level N", no price. |
| Locker | Rail of 4-8 + preview panel | `Screens/Hub/LockerBook`: same roster, 3D hero, wardrobe of what you own, EQUIP |

## Focus rule (unchanged semantics, now one door)

`MonsterSelectView.dispatch(selection, input, id)`:

| Input | Effect | Server intent |
|---|---|---|
| hover / focus | hero previews the monster | none |
| leave / blur | hero returns to the pick | none |
| click / tap / A | pick (owned only); a locked monster is previewed instead | `RequestLoadout` (debounced, existing) |
| ready | commit the pick, never the preview | `ReadyUp` (existing) |

Selecting never readies. No new server endpoints.

## Files

- `src/shared/UX/MonsterSelectView.luau`: state machine, `dispatch`, `rail`, `neighbor`, `rosterLayout`, `layout`, copy
  (`SUBTITLES`, `ABILITY_LINES`), `clipFor`.
- `src/shared/UX/RosterView.luau`: `lockInfo` / `lockInfos` (price via `Meta/MonsterStore`, Shop door only on a Hub).
- `src/shared/UX/LockerBookView.luau`: the wardrobe model over the `store.catalog` answer (owned items only; empty slots say so).
- `src/client/Presentation/HeroPreview/HeroPreviewPresenter.luau`: ViewportFrame + WorldModel figure, cached per (monster, skin);
  clips from the monster's presentation profile (`select`, `ready`, `victory`/`topKeepers`); emote clips via `EmoteClips`.
- `src/client/UI/Screens/Match/RosterStrip.luau`: the shared roster component (Monster Select and the Locker).
- `src/client/UI/Screens/Match/MonsterSelect.luau`, `MasterySelectPips.luau`, `src/client/UI/Screens/Hub/LockerBook.luau`.
- `Books.luau` keeps only the sheet and a thin `locker()` that hands itself to `LockerBook.open`.

## Clips

`select` / `ready` / `topKeepers` exist today for Vampire, Mummy, Patchwork, Scarecrow, Gargoyle and Slime. Werewolf, Witch,
Ghost and Skeleton have only `idle`: they keep their idle on preview and READY, and the Locker hides the pose buttons.
Nothing is invented; add a clip to the monster's profile and it plays.

## Verify in Studio

1. Hub: open Monster Select, hover each of the ten cards (hero swaps, Select clip where it exists, no server traffic),
   click one (PICKED stamp, `RequestLoadout` after 0.35 s), READY (stamp on button and hero, Ready clip, candle flare).
2. A locked Coin monster: tag and meta row read 600 Coins; Unlock in Shop opens the Shop at that monster.
3. Match place: the same card says "Unlock in the Shop at the Hub" and has no button.
4. Phone landscape: the strip drags with a finger; nothing is cut off; Back and READY stay reachable.
5. Controller: right/left wrap through all ten; LB/RB browse; down reaches READY.
6. Locker: all ten, EQUIP, wardrobe chips (needs `launchStore`), emote slots, Ready/Result pose buttons.
