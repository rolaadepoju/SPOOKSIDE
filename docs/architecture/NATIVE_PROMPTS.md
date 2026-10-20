# Native prompts (Roblox growth hooks)

Roblox's own prompts, offered from the existing books. They cost no Robux, grant nothing by themselves, and fail closed: every engine call is in `pcall`, and a control stays hidden until Roblox says yes. Closes gap ledger section 3 and section 8 items 2-3 ([[GAP_LEDGER_2026-10-20]]).

| Hook | Engine members | Where the player sees it | Rule |
|---|---|---|---|
| Invite friends | `SocialService:CanSendGameInviteAsync`, `PromptGameInvite` | Social book, Friends section, "Invite friends" | Shown only when `CanSendGameInviteAsync` is true. |
| Notifications opt-in | `ExperienceNotificationService:CanPromptOptInAsync`, `PromptOptIn`, `OptInPromptClosed` | Automatic: the calm after a finished match. Manual: Rewards book "Get notified / Turn on" | Never on first join. Automatic once per session, only after a finished match, not in the first 180 s, not mid-round. Both paths share a 30 minute cooldown. |
| Join Group | `GroupService:PromptJoinAsync`, `Player:IsInGroupAsync` | Rewards book, Membership tile: "Join group" replaces CLAIM for a non-member | Only while the Hub reports group rewards live. Group id is `LiveConfig.DEFAULTS.group.rolaworksGroupId` (446344096). After joining, the tile shows CLAIM; the server still verifies membership. |
| Premium | `MarketplaceService:PromptPremiumPurchase`, `Player.MembershipType`, `Players.PlayerMembershipChanged` | Rewards book, Membership tile: "Get Premium" replaces CLAIM for a non-Premium player | Roblox's subscription prompt, not a game product. CLAIM returns once the player is Premium. |
| Favorite | none | none | No engine API: `AvatarEditorService:PromptSetFavorite` is for avatar items only. Skipped (`NativePrompts.FAVORITE_API = false`). |

## Files

- `src/shared/UX/NativePrompts.luau`: pure decisions (eligibility, cooldowns, once per session, debounce). Spec: `tests/NativePrompts.spec.luau`.
- `src/client/Controllers/NativePromptController.luau`: engine calls, cached answers, match watcher (`CasualState` attribute). `start()` only learns what Roblox allows; nothing prompts on join.
- `UI/Screens/Hub/SocialBook.luau`, `UI/Screens/Hub/RetentionPanel.luau`: the controls (Ink primitives, Theme tokens).
- `tools/tests/ui-static-checks.mjs` bans purchase prompts outside named files; `PromptPremiumPurchase` is allowed only in `NativePromptController`.

## Not verified headless

The engine behaviour (prompts opening, `Can*Async` answers, Premium/Group state refresh, the post-match opt-in timing) needs a Studio or live check with a non-member, a non-Premium and a Premium account. Roblox only shows these prompts in a published experience for most accounts.
