--!strict
-- The versioned PlayerProfile (docs/architecture/PLAYER_DATA_AND_PROGRESSION.md §2). Everything
-- monster-, attack- or mode-specific is a map keyed by catalog ids, so new content never needs a
-- schema change. Only the server writes a profile; clients get a read-only view of parts of it.

export type StatBlock = {
	Matches: number,
	Wins: number,
	Top3: number,
	Score: number,
	PossessionSeconds: number,
	LongestPossession: number,
	Grabs: number,
	Steals: number,
	ForcedDrops: number,
	ChargedThrows: number,
	FuseBursts: number,
	PerMonster: { [string]: { Seconds: number, Matches: number, Wins: number } },
	-- Per mode: Matches, Wins, Top3 plus that mode's own counters (MatchResult.Entry.modeStats).
	PerMode: { [string]: { [string]: number } },
}

export type LedgerEntry = {
	Source: string,
	At: number,
	Summary: string,
}

export type HistoryEntry = {
	MatchId: string,
	MatchType: string,
	Mode: string,
	Map: string,
	At: number,
	Placement: number,
	Score: number,
	Monster: string,
	RatingDelta: number?, -- Ranked only: the hidden rating change this match applied
}

export type Profile = {
	Version: number,
	Progression: { Level: number, XP: number, LifetimeXP: number },
	Wallet: { Coins: number, Currencies: { [string]: number } },
	Inventory: {
		Monsters: { [string]: boolean },
		Attacks: { [string]: boolean },
		Skins: { [string]: boolean },
		Cosmetics: { [string]: boolean },
	},
	Loadout: {
		Monster: string?,
		Attack: string?,
		Skin: string?,
		PerMonster: { [string]: { Attack: string?, Skin: string? } },
		-- Equipped cosmetics by slot ("Title", "Banner", "Emote:1", "AttackVFX:<attack>"...).
		Cosmetics: { [string]: string },
	},
	MonsterMastery: { [string]: { XP: number, Level: number, Claimed: { [string]: boolean } } },
	BattlePass: {
		SeasonId: string?,
		XP: number,
		Premium: boolean,
		ClaimedFree: { [string]: boolean },
		ClaimedPremium: { [string]: boolean },
		-- Earlier passes, by pass season key (Seasons/PassCatalog.rollover): their final XP and
		-- premium ownership, so a delayed premium receipt for a finished pass still grants what
		-- was earned. Additive (filled by reconcile on load), never pruned.
		History: {
			[string]: {
				XP: number,
				Premium: boolean,
				ClaimedFree: { [string]: boolean },
				ClaimedPremium: { [string]: boolean },
			},
		},
	},
	DailyRewards: { Streak: number, LastClaimDay: number },
	PlaytimeRewards: { Day: number, Seconds: number, Claimed: { [string]: boolean } },
	Challenges: {
		Daily: { PeriodId: string?, Progress: { [string]: number }, Claimed: { [string]: boolean } },
		Weekly: { PeriodId: string?, Progress: { [string]: number }, Claimed: { [string]: boolean } },
	},
	-- The first-of-the-day match bonuses (Meta/FirstOfDay, schema v5): the UTC day they belong to
	-- and the match that earned each one that day ("" = not yet earned).
	FirstOfDay: FirstOfDay,
	CareerStats: StatBlock,
	CasualStats: StatBlock,
	RankedStats: StatBlock,
	MatchHistory: { HistoryEntry },
	-- Ranked (docs/architecture/RANKED_SYSTEM.md). `MMR` is THE rating (hidden, continuous, starts
	-- at 1000); `Rank` is derived from it by Ranked/RankedMath ("Unranked" until PlacementsPlayed
	-- reaches the placement count). Matches/Wins/TopFinishes count this season's rated matches
	-- (RankedStats keeps lifetime totals). Schema v5 removed the RP / Night Fare model.
	Ranked: Ranked,
	Beginner: { Graduated: boolean, GraduatedAt: number, MatchesPlayed: number },
	Tutorial: { Completed: boolean, Steps: { [string]: boolean } },
	-- The one-time First Knock tutorial (Onboarding/Onboarding, docs/tutorial/THE_FIRST_KNOCK.md).
	-- Versions, not booleans: a later tutorial revision can be offered by raising the current
	-- version without touching completed players' history. Profiles created before the First Knock
	-- shipped are grandfathered at version 1 by migration 2, without the reward.
	Onboarding: Onboarding,
	-- How the launch roster was unlocked (Meta/MonsterRoster). Ownership itself is
	-- Inventory.Monsters; this records why each launch monster is owned, so every unlock happens
	-- once. Profiles from before roster progression own all four (migration 3, Grandfathered).
	Roster: Roster,
	-- Launch store state (Meta/LaunchStore, docs/architecture/LAUNCH_STORE.md). Ownership itself
	-- stays in Inventory.Monsters / Inventory.Cosmetics; this holds only what those cannot.
	Store: Store,
	Entitlements: { [string]: LedgerEntry },
	Settings: { [string]: any },
}

export type FirstOfDay = { Day: number, Keep: string, Top: string }

export type RankedSeasonRecord = { SeasonId: string, PeakRank: string, FinalRating: number }

export type Ranked = {
	SeasonId: string?,
	MMR: number,
	Rank: string,
	PlacementsPlayed: number, -- rated matches toward placement, 0..RankedMath.CONFIG.PLACEMENTS
	Matches: number, -- rated Ranked matches this season
	Wins: number,
	TopFinishes: number, -- top-3 finishes
	PeakRank: string,
	History: { RankedSeasonRecord },
}

export type Receipt = {
	Result: string, -- "granted" or a stable rejection code
	At: number,
	Kind: string, -- "monster" | "cosmetic" | "crate" | "coinPack"
	Ref: string?, -- what it granted (item id, pack id)
}

export type Store = {
	-- Equipped cosmetics per monster: monsterId -> slot -> item id (Catalog/LaunchCatalog slots).
	Equipped: { [string]: { [string]: string } },
	-- Equipped profile cosmetics (nameplate, title, badge, banner): slot -> item id.
	ProfileEquipped: { [string]: string },
	-- Mastery reward claims: monsterId -> candle ("1".."10") -> true. Earned only; never bought.
	MasteryClaims: { [string]: { [string]: boolean } },
	-- Receipts for idempotency: receipt id -> result. Robux receipts ("robux:<PurchaseId>") are
	-- permanent; request ids ("req:<id>") are compacted by age.
	Receipts: { [string]: Receipt },
	-- Crate history: how many were opened and the most recent results (newest last).
	Crate: { Opened: number, LastAt: number, Recent: { string } },
	-- Saved loadout/cosmetic presets, slot "1".."8" -> preset (Meta/LoadoutPresets). Additive: a
	-- profile saved before presets reconciles to {}. Slots 4-8 need the Wardrobe+ Game Pass to save
	-- or apply (the server checks ownership); what was saved is kept either way.
	Presets: { [string]: Preset },
	-- Profile showcase entries, in order (Meta/ProfileShowcase): "c:<cosmetic id>" or
	-- "m:<mastered monster id>". At most 3 (6 with Showcase+). Additive, reconciles to {}.
	Showcase: { string },
	-- Roblox badges CONFIRMED awarded (Meta/BadgeRules, Platform/BadgeAwarder): badge key -> server
	-- time. Written only after the award (or UserHasBadge) succeeded, so an award is retried until
	-- confirmed and never repeated. Additive, reconciles to {}.
	Badges: { [string]: number },
}

-- One saved preset: the worn monster, its equipped skin and emote slots, and the profile pieces.
export type Preset = {
	Monster: string,
	Skin: string?, -- the equipped cosmetic skin item id of Monster (nil: the default look)
	Emotes: { [string]: string }, -- emote1..emote6 -> item id
	Profile: { [string]: string }, -- nameplate / title / badge / banner -> item id
	At: number,
}

export type Roster = {
	-- Launch monster id → how it was unlocked: "starter" (The First Knock or the first pick),
	-- "level2" / "level3" (the player's choice), "level4" (the last one, automatic), "level5"
	-- (graduation completes the roster) or "legacy" (owned before roster progression).
	Unlocked: { [string]: string },
	Grandfathered: boolean,
}

export type Onboarding = {
	TutorialVersionCompleted: number, -- 0 = never completed
	TutorialRewardVersionClaimed: number, -- 0 = no tutorial reward claimed
	FirstMonsterChoice: string?, -- the monster picked in the Monster Hall (presentation only)
	CompletedAt: number, -- server time of completion, 0 if never
	Grandfathered: boolean, -- marked complete by migration (existed before the tutorial)
	-- The Hub first-visit pointer after graduation (Onboarding/HubPointer): the revision of the
	-- pointer sequence this player has finished or skipped. 0 = never shown. Migration 8 sets it
	-- for everyone already graduated, so only players who graduate after it shipped see it.
	HubPointerVersionSeen: number,
	-- What's New (Onboarding/WhatsNew): announcement id -> server time it was dismissed. Optional:
	-- nil until the first dismissal, so it needs no migration and old ids are never removed.
	AnnouncementsSeen: { [string]: number }?,
}

local ProfileSchema = {}

ProfileSchema.VERSION = 8
ProfileSchema.MATCH_HISTORY_LIMIT = 20 -- TUNABLE

function ProfileSchema.newStatBlock(): StatBlock
	return {
		Matches = 0,
		Wins = 0,
		Top3 = 0,
		Score = 0,
		PossessionSeconds = 0,
		LongestPossession = 0,
		Grabs = 0,
		Steals = 0,
		ForcedDrops = 0,
		ChargedThrows = 0,
		FuseBursts = 0,
		PerMonster = {},
		PerMode = {},
	}
end

-- A fresh Ranked block. Literal values (Profile must not depend on Ranked/RankedMath, which reads
-- profiles); tests/Ranked.spec.luau checks they agree with RankedMath.CONFIG.
function ProfileSchema.newRanked(): Ranked
	return {
		SeasonId = nil,
		MMR = 1000,
		Rank = "Unranked",
		PlacementsPlayed = 0,
		Matches = 0,
		Wins = 0,
		TopFinishes = 0,
		PeakRank = "Unranked",
		History = {},
	}
end

function ProfileSchema.newStore(): Store
	return {
		Equipped = {},
		ProfileEquipped = {},
		MasteryClaims = {},
		Receipts = {},
		Crate = { Opened = 0, LastAt = 0, Recent = {} },
		Presets = {},
		Showcase = {},
		Badges = {},
	}
end

function ProfileSchema.newFirstOfDay(): FirstOfDay
	return { Day = 0, Keep = "", Top = "" }
end

local function periodic(): {
	PeriodId: string?,
	Progress: { [string]: number },
	Claimed: { [string]: boolean },
}
	return { PeriodId = nil, Progress = {}, Claimed = {} }
end

-- A brand-new profile at the current version.
function ProfileSchema.default(): Profile
	return {
		Version = ProfileSchema.VERSION,
		Progression = { Level = 1, XP = 0, LifetimeXP = 0 },
		Wallet = { Coins = 0, Currencies = {} },
		Inventory = { Monsters = {}, Attacks = {}, Skins = {}, Cosmetics = {} },
		Loadout = { Monster = nil, Attack = nil, Skin = nil, PerMonster = {}, Cosmetics = {} },
		MonsterMastery = {},
		BattlePass = {
			SeasonId = nil,
			XP = 0,
			Premium = false,
			ClaimedFree = {},
			ClaimedPremium = {},
			History = {},
		},
		DailyRewards = { Streak = 0, LastClaimDay = 0 },
		PlaytimeRewards = { Day = 0, Seconds = 0, Claimed = {} },
		Challenges = { Daily = periodic(), Weekly = periodic() },
		FirstOfDay = ProfileSchema.newFirstOfDay(),
		CareerStats = ProfileSchema.newStatBlock(),
		CasualStats = ProfileSchema.newStatBlock(),
		RankedStats = ProfileSchema.newStatBlock(),
		MatchHistory = {},
		Ranked = ProfileSchema.newRanked(),
		Beginner = { Graduated = false, GraduatedAt = 0, MatchesPlayed = 0 },
		Tutorial = { Completed = false, Steps = {} },
		Onboarding = {
			TutorialVersionCompleted = 0,
			TutorialRewardVersionClaimed = 0,
			FirstMonsterChoice = nil,
			CompletedAt = 0,
			Grandfathered = false,
			HubPointerVersionSeen = 0,
		},
		-- A brand-new player owns no monster until The First Knock's starter pick.
		Roster = { Unlocked = {}, Grandfathered = false },
		Store = ProfileSchema.newStore(),
		Entitlements = {},
		Settings = {},
	}
end

return table.freeze(ProfileSchema)
