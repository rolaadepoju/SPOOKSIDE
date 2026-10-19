# Social book, party invitations and Membership claims (runtime UI)

Back to [00_HOME](../00_HOME.md). Status: built and headless-tested (`tests/SocialBook.spec.luau`); **not verified in Studio** (two clients for party and profile, phone and controller still need a hand check).

## Social book (`Screens/Hub/SocialBook` over `UX/SocialBookView`)

Door: the Social seal (bell icon, caption "Social") beside Rewards on the Hub, shown on the Hub only (the Yard has no parties or friend joins). Its dot means a party invitation is waiting. Placement is `SocialBookView.sealRect` (clear of the corner, Settings and Rewards captions, the Gate Ticket and its tabs, the thumbstick and Jump). Books id `social`; close seal / B return to the Hub; LB / RB change section.

| Section | Data | States |
|---|---|---|
| Friends | `social.friends` (once per open / Refresh); names via `SocialNames` | loading, unavailable, locked (still belongs in the Yard: list without JOIN and a locked note), empty, ready; JOIN (`social.joinFriend`) only when `canJoin` and not same server; "Same server" marker; refusal codes become calm lines |
| Party | Hub `party` (a `party` push or answer outranks it for 12 s), Hub `partyInvites` + `partyInvite` pushes (`PartyInvites`), `party.invite/accept/decline/leave/kick/transfer` | leader mark, roster, status line (idle / queued / on its way / Ranked is solo), max size from `config.settings["party.maxSize"]`, invite list = players on this server (never text entry), invitations with expiry and ACCEPT / DECLINE, Leave, leader-only Remove / Make leader |
| Here | `Players` (this server), `query.profile` per View press | public card: banner / nameplate / title / badge through `Ink/Identity`, level, rank, most-played monster, candles lit, career, last three results. Never wallet, rating, entitlements or settings |
| Boards | `query.leaderboard` once per board / scope choice, reused 30 s | Ranked (positions only, the rating is never printed), Top Keepers, This week, Level, Pumpkin time; Everyone / Friends; loading, unavailable, empty, no season, stale ("Updated N min ago") |

Joining a party is only ever the invitee's own ACCEPT; a leader can only invite (a request), Remove and Make leader. No per-frame work, no per-row requests; names resolve once per person (`UserService:GetUserInfosByUserIdsAsync`, pcall, cached, capped).

## Invitation toast (`Screens/Hub/PartyInvites`)

A `partyInvite` push shows one calm tag under the Hub root with ACCEPT / DECLINE until the player answers or the invitation runs out (a single `task.delay` to the server's expiry). A second invitation waits its turn. On a gamepad with no book or shop open, focus moves to ACCEPT and returns afterwards; under a book the invitation waits in the Party section.

## Read-only server fields

- Hub payload `partyInvites`: `{ partyId, fromUserId, expiresAt }` live invitations addressed to the player (HubState.pendingInvites).
- `query.profile` answers `{ card, candles }`: `candles` is the total Mastery candles lit across every monster.

## Membership claims (Rewards book, `RetentionView` Membership section)

Two claim slips, each shown only while the server offers it (`rewards.group.enabled` needs the `groupRewards` flag and a configured `group.rolaworksGroupId`; `rewards.premium.enabled` needs `premiumRewards`): "Join RolaWorks for the Neighbour nameplate" (`reward.group { rewardId = "founding" }`) and "Roblox Premium: Moonglow Accent" (`reward.premium { kind = "welcome" }`). The claim is the verification: the server checks membership itself and a refusal is a calm per-source line (`RetentionView.claimError`). One line each explains the round bonuses (group +10% Coins, Premium +10% Account XP); the section note says they never touch Mastery, rating or the pass. `groupRewards` and `premiumRewards` are ON; `promoRewards` stays off.
