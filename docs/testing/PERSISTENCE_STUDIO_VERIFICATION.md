# Persistence Studio verification

What the headless specs cannot prove about [[PERSISTENCE]]: real `UpdateAsync` behaviour, budgets and multi-server timing. Run on the **private dev experience only**, with *Enable Studio Access to API Services* on, and `ProfileStoreConfig.STUDIO_MODE = "isolated"` set locally (never committed). None of checks 1–13 has been run yet (see Runs below for the local checks that have).

| # | Check | Expected |
|---|---|---|
| 1 | Play solo, change a setting, stop, play again | Setting kept; output shows `storage: datastore:SpooksideProfiles/studio (studio-isolated)` |
| 2 | Inspect the key `player_<id>` (scope `studio`) with the DataStore editor | `Data`, `Session = nil` after stop, `Meta.Writes` increasing, UserId attached to the key |
| 3 | Stay in play for 2+ minutes | One write per player per ~60 s (no extra writes when idle) |
| 4 | Two-client local server, both join | Two sessions, no warnings |
| 5 | Start a second server with the same test account while the first still holds the lease (team test or a second Studio) | Second server waits, writes a `Release` request; first server hands over within ~60 s and kicks with "opened on another server" |
| 6 | Hard-stop a server (end process) while a player is in, then rejoin | Rejoin waits ≤ `RELEASE_GRACE` (90 s) then loads the last autosave |
| 7 | Toggle *Enable Studio Access to API Services* off, play | Player is kicked with "couldn't load … (storeUnavailable…)"; no data written |
| 8 | Stop the server with several players | All sessions released in the `BindToClose` budget (`Session = nil` for each) |
| 9 | Purchase flow with a test product in the dev experience | Receipt granted only after the commit; replaying the receipt grants once |
| 10 | `DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)` in the command bar during check 3 | Budget stays well above zero |

After the place ids are set: repeat 1, 5 and 6 across Hub → Match → Hub teleports (the hand-off should usually resolve on the first or second quiet retry).

Settlement relay checks (need two servers on the private dev experience, after the place ids are set):

| # | Check | Expected |
|---|---|---|
| 11 | Ranked: leave a running match for the Hub, let the match end | Match server logs `settled <id> (relayed: detached:queued)`; within ~60 s the Hub applies it (RP drops once); `Inbox` empty in the DataStore editor after the next autosave |
| 12 | Same, but stay offline (lock free) | Match server settles it itself (`local: committed`), session released |
| 13 | Same, with *Studio Access to API Services* toggled off on the Match server at match end | `pending`, then `relayed` once access is back within 15 min; `failed` after that |

## Runs

**2026-10-13, local `production-test` place (unpublished, PlaceId 0, platform inert, session-memory backend).** No real-DataStore check (1–13) could run: an unpublished place has no DataStore access and `STUDIO_MODE` stayed `"memory"`. What did run, through the real engine and the real `MatchService`:

- Profile acquisition (memory backend): the joining player's profile is `active`; the platform is inert as configured.
- Idle (passive) official Casual match: settled once (`local: committed`), 0 XP, 0 Coins, no playtime or Mastery, base ledger key only. This run found the Career/Casual stats bug fixed in `fix: record stats only where eligibility grants them`; re-run after the fix: Career/Casual 0, the match in history.
- Engaged official Casual match (real Grab input, 9 s possession): 132 XP, 47 Coins, 40 s active-match playtime credited, 132 werewolf Mastery XP, challenges step ran, keys `base`/`progress`/`playtime`/`challenges` once each, no `boards` key (test places never write leaderboards); analytics `match_completed`, `match_rewards`, `economy_earned`, `match_settlement_routed`, `player_match_result`; full lifecycle Ending → Outro → Podium → Scoreboard → Rewards → Closed without the settlement hold engaging.
- Relay consumption through `ProfileSystem`'s registered handler: a settlement relayed to an absent user was `queued`, a second delivery `duplicate`; loading the profile applied it once (XP, Coins, 240 s playtime via the inert-place post-match step), and a re-delivery after consumption changed nothing on reload.
- No errors or warnings from the runtime in any run.
