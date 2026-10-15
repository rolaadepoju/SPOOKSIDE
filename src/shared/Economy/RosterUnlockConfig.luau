--!strict
-- The launch roster's unlock path (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §2.1). Rules
-- live in Meta/MonsterRoster; these are the canonical numbers:
--
--   The First Knock  the player picks ONE starter: the only launch monster owned afterwards
--   Level 2          choose one of the remaining three
--   Level 3          choose one of the remaining two
--   Level 4          the last remaining one unlocks by itself
--   Level 5          graduation: the whole launch roster is owned (also the safety net for anyone
--                    who reaches Level 5 with a choice still open)
--
-- The launch four are never sold: they cost no Coins and no Robux, and nothing here can name a
-- price. Profiles that existed before roster progression own all four (ProfileMigrations step 3).

local Tuning = require(script.Parent.Tuning)

return Tuning.deepFreeze({
	-- The launch roster, by MonsterCatalog id (catalog order decides how they are listed).
	LAUNCH = { "werewolf", "witch", "ghost", "skeleton" },
	-- Account levels at which the player chooses the next launch monster.
	CHOICE_LEVELS = { 2, 3 },
	-- The account level at which the last remaining launch monster unlocks automatically.
	FINAL_LEVEL = 4,
	-- The account level by which every launch monster is owned (Beginner graduation).
	COMPLETE_LEVEL = 5,
	-- What a launch monster costs. Always zero: the launch four are earned by playing.
	COINS = 0,
	ROBUX = 0,

	STATUS = {
		LAUNCH = "LOCKED",
		CHOICE_LEVELS = "LOCKED",
		FINAL_LEVEL = "LOCKED",
		COMPLETE_LEVEL = "LOCKED",
		COINS = "LOCKED",
		ROBUX = "LOCKED",
	},
})
