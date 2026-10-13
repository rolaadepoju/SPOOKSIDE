# Persistence Studio verification

What the headless specs cannot prove about [[PERSISTENCE]]: real `UpdateAsync` behaviour, budgets and multi-server timing. Run on the **private dev experience only**, with *Enable Studio Access to API Services* on, and `ProfileStoreConfig.STUDIO_MODE = "isolated"` set locally (never committed). None of these has been run yet.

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
