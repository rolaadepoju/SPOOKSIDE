--!strict
-- Server-only place-role table: which PlaceId plays Router, Beginner, Hub and Match. EMPTY on
-- purpose: the developer fills in the real ids of the private dev experience (never guessed in
-- code). While it is empty, or while this place's id is not listed, the platform system stays
-- inert: no remotes, no MemoryStore traffic, no receipt handler.
--
-- Example (do not commit fake ids):
--   return table.freeze({ Router = <id>, Beginner = <id>, Hub = <id>, Match = <id> })

return table.freeze({} :: { [string]: number })
