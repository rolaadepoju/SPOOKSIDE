# Monster skin concepts

Skin taxonomy, what makes a good SPOOKSIDE skin, themed families and production-ready concept briefs for the four launch monsters. Back to [[EARLY_ACCESS_CONTENT_SLICE]]. Framework: [[COSMETIC_SYSTEM_PLAN]]. Hard rules: [rig-contract.md](../art/rig-contract.md) §1, §6–13; [art-bible.md](../art/art-bible.md) §1–5, §10–11, §17.

Tags: LOCKED / BASELINE CANDIDATE / PLACEHOLDER / NEEDS TELEMETRY / PRODUCT DECISION REQUIRED ([[COSMETIC_SYSTEM_PLAN]] header). Every brief here is a **BASELINE CANDIDATE concept**: it becomes a production asset only after concept art, a silhouette pass and the gates in [[ASSET_PRODUCTION_BACKLOG]] §2. Names are PLACEHOLDER until checked for conflicts.

## 1. Skin taxonomy: craft classes (BASELINE CANDIDATE)

| Class | What changes | What stays | Cost | Typical sources |
|---|---|---|---|---|
| **Finish** | Colour map (sometimes roughness) on an existing skin's mesh | Mesh, rig, eyes (unless paired with an eyelight) | LOW (≈1 producer-day, PLACEHOLDER) | Shop, Mastery 7, Pass |
| **Costume** | New outfit or accessory meshes on the existing body (skinned to contract bones or rigid to cosmetic sockets), new colour map, light body edits | Body sculpt, rig, clip set | MEDIUM (≈4 days) | Shop, Mastery 10, Pass, events |
| **Remake** | Re-sculpted body inside the envelope, new topology, UVs and texture; may rebuild the eye construction | Rig contract, sockets, clip set, envelope | HIGH (≈7 days) | Pass tier 50, Prestige shop |
| **Heirloom** | A Remake plus extra secondary-motion `X_` bones (within the contract's depth limits), unique eye construction, idle-only presentation flourishes, a variant ragdoll/reassembly look | Everything gameplay | VERY HIGH (≈10 days) | Prestige shop (Coins); never a lower class than anything sold for Robux |

Rules:

- **Craft parity (BASELINE CANDIDATE):** each season at least one skin of the highest class sold for Robux (the Premium pass counts) is also earnable without Robux (Coins or Mastery), so the best-made skins are never paywalled.
  - In the **lean** plan, every pass headline skin is a Costume, so Coin Costumes satisfy parity.
  - In the **full** plan, the pass's Remake (S1: Night Courier) is paired with a Coin Remake (S1: Tallow Witch); later seasons pair it with the shop's Heirloom.
- **Robux and Coins never share an item.** A skin is either in the Coin shop or in the Robux Showcase, never both ([[COIN_SINK_PLAN]] §8). The "Suitability" lines below say which catalog suits a concept; production picks one.
- **Finishes are a complement, never the content model.** A Finish is a named, authored repaint with its own value structure, not a hue rotation. Each skin gets at most three curated Finishes.
- **Budgets (PROVISIONAL, art bible §13 and rig contract §10):** about 8,000 triangles, ≤ 3 materials and ≤ 2 `SurfaceAppearance`s per skin, a 1024² colour atlas. The Werewolf default already uses 7,946 triangles, so every Werewolf Costume must buy its accessories back from the body (decimation or removed details); budget is part of the concept, not an afterthought.

## 2. What makes a good SPOOKSIDE skin (BASELINE CANDIDATE checklist)

A skin ships only if every line passes:

1. **One fantasy in five words or fewer** ("a candle-wax wolf", "the dead-letter clerk").
2. **Identity anchors kept** (§4 per monster): recognizable in flat black at phone size (rig contract §6).
3. **Carved-light eyes kept**: shape and construction may change; the luminous carved read stays (art bible §1).
4. **Envelope kept**: core and soft envelope, forward reach, ground contact (rig contract §10); carry clearance against the real mesh (Witch hat and Werewolf ears are the tight ones).
5. **No reserved signal colours** in large emissive areas; no saturated glowing orange; no flame near the carry point (it reads as a Lit Fuse).
6. **Same clip set**: plays the monster's full animation set unchanged; accessories never clip through key poses (Pounce wind-up, Hex Gust cast, Phase, Rattle Apart scatter, carry, throw, ragdoll).
7. **Painted-vinyl material language**: satin, painted gradients, baked large-form shading; no photo textures or noisy detail (art bible §4).
8. **60 / 30 / 10 detail**; one to three Curls.
9. **Sixteen-player read**: value separation from the night ground; never mistaken for another monster or for the pumpkin.
10. **Monster-specific mechanics kept**: Ghost body accepts the Phase material swap with the face opaque; Skeleton segmentation supports scatter and reassembly with no chunk interpenetration; Witch hat keeps its secondary-motion chain; Werewolf shoulders pass the deformation suite.
11. **Original**: no franchise character, brand, real person or recognizable costume of one. Not "X but Roblox".
12. **Art bible §11 self-critique** passes, including "does anything look AI-generated or asset-pack generic?"

## 3. Skin families (BASELINE CANDIDATE)

A family is a cross-monster theme. Families let a set read together in the shop and Locker, keep a season coherent and give every future monster an obvious slot.

| Family | Fantasy | Palette and materials | Role |
|---|---|---|---|
| **Midnight Mail** | the night post office: couriers, clerks, lost letters, parcels | plum wax, bone-cream paper, twine, ink postmarks, oiled leather | **Season 1 pass** ([[BATTLE_PASS_CONTENT_PLAN]]) |
| **Inkwork** | the monster as drawn by the storybook's illustrator | bone-cream paper, bold ink outlines, sparse hatching in shadow planes | **Mastery 10 standard** for every monster, now and future |
| **Tallow & Wick** | monsters poured from old candle wax | cream and amber wax, drips, curled black wicks, never lit (no flames on any skin) | Coin shop staple |
| **Attic Toys** | well-loved toys from a monster's attic: plush, tin, wood | felt, stitched seams, lithographed tin, worn paint | Coin shop; Halloween (Dust Sheet) |
| **Bone China** | glazed porcelain with gold-mended cracks | white glaze, hand-painted moon-and-bat pattern, gold seams | Prestige shop line (Heirloom) |
| **Hoarfrost** | the coldest night of the year | frosted lavender-white, icicle curls, knitted wool, warm eyes | Longest Night event |
| **Moon Garden** | night gardens: topiary, moonflowers, moths | moss, sage, moonflower cream, moth dust | Moth Moon (spring) event and shop |
| **Root Cellar** | harvest stores: husk, burlap, straw, gourds | straw gold, burlap, dried husk, muted squash | Hallows' Eve and autumn |
| **Paper Puppet** | cut-card theatre puppets with brass split pins | layered card, brass fasteners, painted backdrops | S2 pass candidate |
| **Lamplighters** | the guild that lights the neighbourhood's lanterns | brass, soot, warm glass, oilcloth | S2/S3 pass candidate |
| **Midway** | prizes and booths of a night fair | striped canvas, prize plush, painted signs | Firefly Fair; Midnight Carnival map tie-in |

Rejected or held directions: steampunk clockwork (generic, and clock faces read as timers), candy overload beyond the Ghost (sweetness fatigue), stained glass (religious connotation), real-world uniforms and police/military looks.

## 4. Concept briefs

Each brief lists: fantasy · silhouette changes · materials · signature details · carved-light eyes · animation compatibility · class · likely source · suitability (Shop / Mastery / Pass / Ranked / Premium-Robux).

### 4.1 Werewolf: The Hunchback Hunter

**Identity anchors (keep):** crescent hump above the head line, tall outward-swept ears breaking above the hump, projecting snout and jaw, huge hands and claws, sculpted fur clumps (never strands), low curl-tipped tail. Budget headroom: almost none (7,946 / 8,000).

**Night Courier** (S1 pass tier 50)
- **Fantasy:** the fastest courier in the suburb, delivering midnight letters across the rooftops.
- **Silhouette:** a leather mail satchel strapped across the hump (adds mass inside the hump line); a low crooked courier cap between the ears (ears still break above it); letters tucked into shoulder clumps; twine wrapped around the tail curl.
- **Materials:** oiled plum leather, teal-black fur, bone-cream envelopes, satin brass buckle.
- **Signature:** postmark stamps inked on the forearms; a plum wax seal on the satchel flap.
- **Eyes:** default amber carved-light, set in the cap's shadow so they read as lanterns under a brim.
- **Animation:** satchel skinned to the upper torso and hump (no physics); cap rigid to the head; check the Pounce wind-up crouch and the carry pose (satchel stays below the carry volume).
- **Class:** Remake in the full plan (shoulder clumps re-sculpted around the strap); Costume in the lean plan (satchel and cap on the default sculpt, triangles bought back from the body). **Source:** Pass premium. **Suitability:** Pass only (season exclusive).

**Tallow Wolf**
- **Fantasy:** a wolf poured from old candle wax that never quite set.
- **Silhouette:** fur clumps become thick wax clumps with drips on their tips; a squat unlit candle stub with a curled black wick on the hump; tail curl ends in a wick curl.
- **Materials:** cream-to-amber wax with translucent-looking painted edges, soot on the claws.
- **Signature:** wax drips frozen mid-run along the forearms; a thumbprint pressed into the shoulder.
- **Eyes:** warm candle amber deep in the wax, like a flame seen through a candle wall.
- **Animation:** drips are surface sculpt (no moving geometry); candle stub rigid to the upper torso, well below the carry point.
- **Class:** Costume. **Source:** Coin shop (High). **Suitability:** Coin shop or Robux Showcase (one, not both); Pass ✓.

**Plush Prowler**
- **Fantasy:** a much-loved plush wolf from the attic, one ear patched.
- **Silhouette:** clumps soften into stuffed felt lobes along stitched seams; one ear folded and patched; a tuft of stuffing curling out of the tail seam.
- **Materials:** felt in dusty plum and grey, contrasting cream stitching, a gingham patch.
- **Signature:** a cloth tag on the hip with a hand-drawn moon; mismatched button-hole stitching.
- **Eyes:** carved-light glowing through two stitched button holes.
- **Animation:** seams are sculpt and texture; the folded ear is a rigid bend of the existing ear bone; check claw readability (claws become felt points, still oversized).
- **Class:** Costume. **Source:** Coin shop (High), first preseason costume. **Suitability:** Coin shop (planned); Robux Showcase or Pass would also suit.

**Hedge Hound** (Moon Garden)
- **Fantasy:** a topiary wolf the night gardener keeps trimming and the wolf keeps un-trimming.
- **Silhouette:** clumps become sculpted leaf clumps (the existing clump language fits); moonflowers on the hump; shear-notches along the back ridge.
- **Materials:** deep moss, sage highlights, moonflower cream, a little garden twine.
- **Signature:** a garden label stake tucked behind one ear reading "DO NOT FEED".
- **Eyes:** amber lanterns glowing from inside the hedge.
- **Animation:** leaf clumps follow the existing clump bones; flowers are part of the body mesh.
- **Class:** Costume. **Source:** Moth Moon event shop. **Suitability:** Event ✓, Shop ✓.

**Inkwork Wolf** (Mastery 10)
- **Fantasy:** the wolf as the storybook illustrator drew it.
- **Silhouette:** unchanged except a crest of ink-curl fur along the back ridge and ink-drip claw tips.
- **Materials:** bone-cream paper body, bold baked ink outlines thick enough for phone size, sparse hatching only in shadow planes.
- **Signature:** the illustrator's tiny monogram on the hip; a gilded Mastery sigil on the shoulder.
- **Eyes:** bone-cream carved-light baked into the skin's own face texture.
- **Animation:** texture-led; the crest is part of the body mesh.
- **Class:** Costume. **Source:** Mastery 10 only. **Suitability:** Mastery only (never sold).
- **Readability check:** ink linework must not become noise at distance; outlines are large-shape only.

**Hoarfrost Wolf** (Longest Night)
- **Fantasy:** the wolf who refuses to stay in on the coldest night.
- **Silhouette:** frosted clump tips, icicle curls on the tail, a long knitted scarf wrapped once under the snout with short tails at the back.
- **Materials:** frost lavender-white on teal-black fur, plum wool, hints of rime on the claws.
- **Signature:** a mitten clipped to the scarf by a string.
- **Eyes:** warm amber: warm inside cold.
- **Animation:** scarf skinned to the neck and upper torso, no physics; scarf tails stay inside the soft envelope.
- **Class:** Costume. **Source:** Longest Night event shop (returns yearly). **Suitability:** Event ✓.

**Werewolf Finishes:** *Moonlit* (Mastery 7: moon-silver fur, deep teal shadows), *Ember Ash* (shop: charcoal fur with warm grey ash tips, no saturated orange), *Postmarked* (S1 Free track: ink-stamped fur patches).

### 4.2 Witch: The Hat That Walks

**Identity anchors (keep):** a creature in the shadow of an enormous crooked hat (never a girl in a costume), crescent eyes and grin, bell-shaped robe, one oversized casting hand, the hat's own secondary motion. Carry clearance under the hat is the tightest of the four (≥ 0.22 including throw and wobble).

**Dead Letter Clerk** (S1 pass tier 1)
- **Fantasy:** the creature who runs the dead-letter office and stamps every lost envelope.
- **Silhouette:** undeliverable letters poke out of the hat band (inside the hat's existing envelope; carry clearance re-checked, ≥ 0.22 including throw and wobble); a pen tucked behind the brim; robe becomes a clerk's smock with sleeve garters.
- **Materials:** teal-black felt hat, bone-cream letters, plum ink stains on the hem, brass rubber-stamp handle.
- **Signature:** the casting hand holds a rubber stamp; the hat band is a strip of postage stamps.
- **Eyes:** default crescent glow; pairs with the S1 *Sealing Wax* eyelight if eyelights ship.
- **Animation:** letters are rigid to the `X_Hat` chain so they follow hat motion; the stamp is rigid to the hand and must clear the Hex Gust cast pose.
- **Class:** Costume. **Source:** Pass premium. **Suitability:** Pass only.

**Tallow Witch**
- **Fantasy:** the hat is a tall melted candle and the witch lives in its drips.
- **Silhouette:** the hat re-sculpted as a tapering candle with a wax-drip brim and a curled, **unlit** black wick at the tip (a flame over the carry point would read as a Lit Fuse); robe pooled like melted wax at the hem.
- **Materials:** cream and dusty plum wax, soot at the wick, satin sheen on drips.
- **Signature:** a single wax thumbprint on the brim; drips frozen mid-fall.
- **Eyes:** candle-amber crescents glowing through the wax.
- **Animation:** hat keeps the three `X_Hat` bones; drips are sculpt; carry-clearance re-check on the new hat.
- **Class:** Remake. **Source:** Coin shop (Prestige). **Suitability:** Shop ✓ (Coins), Robux candidate only if an equal-class earnable exists that season.

**Mothwing Witch** (Moon Garden)
- **Fantasy:** a moth-fuzz hat that the spring moths have adopted.
- **Silhouette:** hat covered in moth fuzz with two feathery antenna Curls at the tip; robe hem scalloped like folded moth wings (no wings out).
- **Materials:** dusty lavender, cream, soft brown speckle.
- **Signature:** a tiny moth resting on the brim (part of the hat mesh).
- **Eyes:** pale moon-lavender.
- **Animation:** antennae ride the last `X_Hat` bone; carry clearance re-checked with the antennae at the hat tip (≥ 0.22).
- **Class:** Costume. **Source:** Moth Moon event. **Suitability:** Event ✓, Shop ✓.

**Husk Witch** (Root Cellar)
- **Fantasy:** a harvest witch whose hat is folded from dried corn husk.
- **Silhouette:** husk hat twisting into a curl at the tip; patched burlap robe; the casting hand a gnarled root.
- **Materials:** straw gold, burlap brown, faded plum patches.
- **Signature:** a braid of dried peppers on the hat band (muted, never saturated red).
- **Eyes:** warm old-gold crescents (check distance from Collapse yellow).
- **Animation:** root hand keeps the hand bones and finger poses.
- **Class:** Costume. **Source:** Hallows' Eve event (from 2027). **Suitability:** Event ✓.

**Inkwork Witch** (Mastery 10)
- **Fantasy:** the witch as one bold ink curl on a page.
- **Silhouette:** unchanged; the hat tip gains a single sweeping ink Curl.
- **Materials:** paper cream, ink outlines, hatched robe shadows.
- **Signature:** a gilded hat sigil on the band.
- **Eyes:** bone-cream crescents.
- **Class:** Costume. **Source:** Mastery 10 only.

**Bone China Witch** (Prestige)
- **Fantasy:** a porcelain figurine of the witch, glazed and mended.
- **Silhouette:** hat brim shaped like a crooked saucer rim; robe as a glazed porcelain bell.
- **Materials:** white glaze, hand-painted moon-and-bat pattern in ink blue-plum, gold-mended cracks.
- **Signature:** a maker's mark under the brim.
- **Eyes:** crescents glowing through thin glaze cracks (cream, small area).
- **Animation:** glaze is texture; secondary hat motion kept but slightly stiffer in the presentation profile (figurine feel).
- **Class:** Heirloom. **Source:** Prestige shop, S2 or later. **Suitability:** Shop ✓.

**Witch Finishes:** *Nightshade* (Mastery 7: deep violet hat, sage robe), *Inkcap* (shop: grey-black inkcap-mushroom felt with cream gills under the brim), *Postmarked*.

### 4.3 Ghost: The Taffy Phantom

**Identity anchors (keep):** legless teardrop body with invisible gameplay legs, huge expressive carved eyes, curling tail, stretchy taffy motion, milk-glass body, thief mitt. Phase readability: the body swaps to the cyan ForceField material while the face stays opaque; any body accessory must survive that swap or be part of the face mesh.

**Lost Letter** (S1 pass tier 30)
- **Fantasy:** the spirit of a letter that was never delivered, still looking for its address.
- **Silhouette:** a plum wax seal on the crown; the tail curl ends in a curling ribbon of twine; the mitt holds a crumpled postcard.
- **Materials:** parchment-glass body (milk glass warmed toward paper), ink address lines faintly visible inside the glass, plum wax.
- **Signature:** a postmark ring printed around the body's widest point.
- **Eyes:** default moon-mint irises.
- **Animation:** seal and ribbon are body mesh (they go see-through in Phase with the body; face stays opaque); the postcard is rigid to the mitt and must clear the glide pose.
- **Class:** Costume. **Source:** Pass premium. **Suitability:** Pass only.

**Taffy Shop**
- **Fantasy:** the Taffy Phantom taken literally: a ghost of freshly pulled taffy.
- **Silhouette:** unchanged body; a wax-paper twist wrapper at the tail tip; the mitt becomes a candy-wrapper glove.
- **Materials:** broad cream-and-plum stripes spiralling up into the tail curl (broad enough to avoid shimmer at distance), sugar sheen.
- **Signature:** a shop label on the wrapper twist: "PULLED AT MIDNIGHT".
- **Eyes:** carved eyes with sugar-crystal edges, mint irises.
- **Animation:** texture-led; wrapper rides the last tail bone.
- **Class:** Costume. **Source:** Coin shop (High), Season 1. **Suitability:** Coin shop (planned) or Robux Showcase, not both.

**Dust Sheet** (Attic Toys, Hallows' Eve)
- **Fantasy:** the ghost hiding under the attic's dust sheet, and doing it badly.
- **Silhouette:** a linen dust sheet draped over the teardrop, slightly A-line, hem ending in the tail Curl; mended patch; lace edge.
- **Materials:** dusty linen, darned patches, a cream lace hem.
- **Signature:** two cut eye-holes with carved light glowing through; a moth hole that blinks with the eyes.
- **Eyes:** carved-light through the cut holes (the classic sheet ghost read made SPOOKSIDE).
- **Animation:** drape is sculpted, skinned to the existing body and tail bones; Phase swaps the sheet with the body.
- **Class:** Remake. **Source:** Hallows' Eve event shop, from 2027 (not buildable in time for 2026). **Suitability:** Event ✓.

**Frostbreath Ghost** (Hoarfrost)
- **Fantasy:** a ghost that breathed on a cold window and stayed that way.
- **Silhouette:** frost-fern patterns, icicle tail curl, a knitted mitten on the thief hand.
- **Materials:** frosted glass, lavender-white rime, plum wool.
- **Eyes:** warm amber irises (warm inside cold).
- **Class:** Costume. **Source:** Longest Night event (later year). **Suitability:** Event ✓.

**Inkwork Ghost** (Mastery 10)
- **Fantasy:** a ghost sketched in one long ink stroke.
- **Silhouette:** unchanged; the tail curl drawn as an ink flourish.
- **Materials:** paper cream, ink outline, hatching in the lower body only.
- **Eyes:** bone-cream.
- **Readability check:** Phase still reads (ForceField swap replaces the paper body).
- **Class:** Costume. **Source:** Mastery 10 only.

**Puppet Show Ghost** (Paper Puppet)
- **Fantasy:** a cut-card ghost puppet from a toy theatre.
- **Silhouette:** layered card body; the tail as a paper concertina Curl with brass split pins.
- **Materials:** card, brass pins, painted theatre backdrop pattern inside.
- **Class:** Costume. **Source:** S2 pass candidate.

**Ghost Finishes:** *Sugar Glass* (Mastery 7: warm amber-tinted candy glass), *Smoke Quartz* (shop: smoky grey-violet glass), *Postmarked*.

### 4.4 Skeleton: The Rattle Bruiser

**Identity anchors (keep):** oversized skull and expressive jaw, barrel ribcage, chunky toy-like bones with visible gaps, ember carved-light slits, hunched knuckle stance. Segmentation must support Rattle Apart scatter and reassembly with no chunk interpenetration; every leaf bone keeps geometry (the importer prunes empty leaves).

**Parcel Post** (S1 pass tier 15)
- **Fantasy:** a bruiser who mailed himself and arrived in pieces, as usual.
- **Silhouette:** bones wrapped in brown paper and twine bands; the ribcage barrel tied like a parcel; postage stamps on the skull.
- **Materials:** kraft-paper brown, twine, ink stamps, plum wax seals at the joints.
- **Signature:** a stamp across the ribcage reading "THIS SIDE BOO".
- **Eyes:** ember slits glowing through a tear in the paper.
- **Animation:** wrappings follow each rigid segment (no cross-segment pieces, so the scatter stays clean).
- **Class:** Costume. **Source:** Pass premium. **Suitability:** Pass only.

**Wind-Up Bruiser** (Attic Toys)
- **Fantasy:** a tin wind-up toy skeleton that never stops marching.
- **Silhouette:** a large wind-up key in the back (behind the ribcage, inside the soft envelope); bones become lithographed tin with painted rivets.
- **Materials:** tin with chipped paint, cream and plum lithograph, rust spots.
- **Signature:** "MADE IN SPOOKSIDE" printed under the jaw.
- **Eyes:** ember slits as glowing slots in the tin.
- **Animation:** the key turns slowly in the idle only (presentation `X_` bone or idle-clip rotation); scatter sends tin pieces with a clatter sound variant.
- **Class:** Costume. **Source:** Coin shop (High), second preseason costume (full plan). **Suitability:** Coin shop (planned) or Robux Showcase, not both.

**Bone China Bruiser** (Prestige)
- **Fantasy:** a porcelain bruiser: the most fragile-looking fighter, which is the joke.
- **Silhouette:** unchanged segments; glazed surfaces; gold-mended cracks.
- **Materials:** white glaze, moon-and-bat pattern, gold seams.
- **Signature:** reassembly shows gold seams glinting as pieces snap together (presentation only).
- **Eyes:** ember slits through hairline cracks.
- **Animation:** Heirloom reassembly presentation variant; tinkling scatter audio.
- **Class:** Heirloom. **Source:** Prestige shop (S2+). **Suitability:** Shop ✓.

**Straw Boss** (Root Cellar)
- **Fantasy:** a scarecrow's skeleton who chased the crows off and kept the job.
- **Silhouette:** straw tufts poking from the ribcage gaps; patched burlap vest on the barrel; a short straw hat on the skull (inside the carry clearance).
- **Materials:** straw gold, burlap, faded plum patches.
- **Eyes:** ember slits.
- **Animation:** straw is rigid per segment.
- **Class:** Costume. **Source:** Hallows' Eve event (from 2027). **Suitability:** Event ✓.

**Inkwork Skeleton** (Mastery 10)
- **Fantasy:** a skeleton drawn in thick confident ink.
- **Silhouette:** unchanged; knuckles outlined like woodcut prints.
- **Materials:** paper cream, ink outlines, hatching in the cavities.
- **Eyes:** bone-cream slits.
- **Class:** Costume. **Source:** Mastery 10 only.

**Frostbite Bruiser** (Hoarfrost)
- **Fantasy:** a skeleton who went out without a coat and is very proud of it.
- **Silhouette:** short icicles under the ribs (chunky, never thin), a scarf, mittens on the fists.
- **Materials:** frosted bone, plum wool.
- **Class:** Costume. **Source:** Longest Night event (later year).

**Skeleton Finishes:** *Fossil* (Mastery 7: fossil stone bones with amber inclusions), *Bog Oak* (shop: dark stained-wood bones with cream grain), *Postmarked*.

## 5. Skins per monster: recommendation (BASELINE CANDIDATE)

| Point in time | Lean plan (per monster) | Full plan (per monster) | Notes |
|---|---|---|---|
| EA day 1 | default only | default only | Mastery and shop skins follow in weekly drops |
| End of preseason | default + Inkwork (Mastery 10) + 2 Finishes (shop, Mastery 7); one monster also has a shop Costume | as lean, plus a second shop Costume and the Longest Night skin | Mains reach Mastery 10 around day 27 ([[MASTERY_REWARD_PLAN]] §2) |
| End of Season 1 | 2–3 skins beyond default + 2 Finishes | 3–4 skins + 3–5 Finishes | Every monster gets a pass skin; the S1 shop skins go to monsters without a shop skin yet |
| End of year 1 (about Season 4) | about 6–7 skins + 3–4 Finishes | about 9–10 skins + 11–13 Finishes | Families rotate across monsters |

**Fairness rule (BASELINE CANDIDATE):** every monster gets at least one new skin from a non-Robux source (Mastery, Coin shop, event) every year. With about 6.5 eight-week seasons a year, 20 monsters need about three earnable skins a season. The full plan's shop and event skins (four a season) cover that; the lean plan's single shop Costume a season keeps up with about six monsters, so the lean plan has to grow as the roster does.

## 6. Future monsters: the skin kit a new monster ships with (BASELINE CANDIDATE)

A new monster (the roster scales to 8, 12, 20+) launches with:

- default skin (existing pipeline);
- its Mastery set ([[MASTERY_REWARD_PLAN]] §6), including its Inkwork skin and Mastery Finish;
- a place in the current family rotation (a pass skin in its launch season or the next);
- versions of every universal emote and pose already in the catalog (the backfill bill, [[ASSET_PRODUCTION_BACKLOG]] §3).

Nothing here assumes four monsters: families, classes, the Mastery set and Inkwork are per-monster patterns.
