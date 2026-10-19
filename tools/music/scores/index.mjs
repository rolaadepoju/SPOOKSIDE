// Registry of every cue: stem -> builder returning the cue definition.
import { hub } from "./hub.mjs";
import { yard } from "./yard.mjs";
import { shop } from "./shop.mjs";
import { keepHot, keepNormal } from "./keep.mjs";
import { monsterSelect } from "./monsterselect.mjs";
import { ranked } from "./ranked.mjs";
import { STINGS } from "./stings.mjs";

export const CUES = {
	SS_Hub_Theme: hub,
	SS_Yard_Theme: yard,
	SS_Keep_Normal: keepNormal,
	SS_Keep_Hot: keepHot,
	SS_Shop_Theme: shop,
	SS_MonsterSelect: monsterSelect,
	SS_Ready_Sting: STINGS.SS_Ready_Sting,
	SS_Results_TopKeepers: STINGS.SS_Results_TopKeepers,
	SS_Results_Finish: STINGS.SS_Results_Finish,
	SS_Results_Practice: STINGS.SS_Results_Practice,
	SS_Ranked_Theme: ranked,
	// optional stings
	SS_LevelUp_Sting: STINGS.SS_LevelUp_Sting,
	SS_Unlock_Sting: STINGS.SS_Unlock_Sting,
	SS_Mastery_Sting: STINGS.SS_Mastery_Sting,
	SS_RankUp_Sting: STINGS.SS_RankUp_Sting,
	SS_Graduation_Sting: STINGS.SS_Graduation_Sting,
};
