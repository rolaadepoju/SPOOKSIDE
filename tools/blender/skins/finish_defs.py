"""Palettes of the nine Coin finishes (pure data, no bpy). Anchor pairs are (old colour of the default Color texture,
finish colour); see finish_lib.translate. `analyze.py` prints the default texture's dominant colours.

Rules every finish keeps (art bible section 5, docs/art/vampire/skins/README.md):
  - no red, magenta, cyan, yellow or saturated orange mass; eyes/face/glow textures stay the default's
  - the value hierarchy of the default is kept (the translation keeps the default's lightness structure)
  - nothing reads magenta or garish under the Crooked Suburb night grade (lavender ambient, tint 240/234/255)
"""

FINISHES = {
    "Werewolf": {
        "display": "Rainwalker",
        "anchors": [
            ("#624B3B", "#3F4D5C"),  # mid fur -> wet slate
            ("#78573F", "#5E6E7E"),  # sunlit fur
            ("#3E2F26", "#252F3B"),  # shadow fur
            ("#211916", "#11161D"),  # darkest
            ("#877C6C", "#7D8B97"),  # grey muzzle
            ("#CCB99C", "#B4BEC2"),  # pale chest and claws (still the brightest large value)
            ("#44434E", "#575141"),  # rag belt and patches -> muted oilskin
            ("#716E79", "#857F6A"),
            ("#3E3C44", "#2C2923"),
            ("#673E35", "#4E4136"),  # leather
            ("#501D1D", "#3E232B"),  # gum: deep muted oxblood (small)
            ("#722C2C", "#51303A"),
        ],
    },
    "Witch": {
        "display": "Tea & Ink",
        "anchors": [
            ("#5C2C4E", "#8A6A4E"),  # plum trim (magenta-leaning under the night grade) -> steeped tea
            ("#46203B", "#6A4E38"),
            ("#5F2E51", "#8F7152"),
            ("#425A5D", "#2D3850"),  # teal robe -> ink blue
            ("#364B4E", "#252E44"),
            ("#273B3F", "#1A2234"),
            ("#4C6467", "#3B4764"),
            ("#233436", "#151C2B"),
            ("#1B292B", "#0F141F"),
            ("#3F5750", "#39463F"),  # small green trim -> dull sage
            ("#D2C9B5", "#DACDB0"),  # cream (skin, brim band) -> warm parchment, still the brightest value
            ("#A39C8C", "#A6977A"),
        ],
        # the hat (above the brim) is steeped-tea brown, the robe stays ink: see finish_details.witch
        "hat_anchors": [
            ("#425A5D", "#7C5430"),
            ("#364B4E", "#62431F"),
            ("#273B3F", "#4A3019"),
            ("#4C6467", "#916737"),
            ("#233436", "#33241A"),
            ("#1B292B", "#291C12"),
            ("#5C2C4E", "#2B3652"),  # the hat band: ink blue against the tea felt
            ("#46203B", "#1E2640"),
            ("#5F2E51", "#34405F"),
            ("#3F5750", "#39463F"),
            ("#D2C9B5", "#DACDB0"),
            ("#A39C8C", "#A6977A"),
        ],
    },
    "Ghost": {
        "display": "Moonwash",
        "anchors": [
            ("#E2DFF1", "#D3E0F2"),  # lit sheet
            ("#D9D5EA", "#C4D5EC"),
            ("#C8C3D7", "#A9C0E0"),
            ("#A49FB5", "#7F9FCB"),
            ("#8F81A7", "#6588B8"),  # violet shade -> slate-blue shade
            ("#82729D", "#5679AA"),
            ("#5B526C", "#3B5680"),
        ],
    },
    "Skeleton": {
        "display": "Aged Ivory",
        "anchors": [
            ("#E9D5AD", "#D9C08E"),  # lit bone: warm ivory, never yellow
            ("#DDC9A5", "#CBB07C"),
            ("#C7B596", "#B3996A"),
            ("#B1A289", "#98805A"),
            ("#A1917C", "#7C6748"),
            ("#AD9B7B", "#86704C"),
            ("#200D1A", "#17110F"),  # sockets and gaps: soot, not plum
        ],
    },
    "Mummy": {
        "display": "Tea-Stained Linen",
        "anchors": [
            ("#FEEBAF", "#DCC59A"),  # brightest wrap highlights (the default gold is far too yellow)
            ("#F2D59F", "#CDB283"),
            ("#DEC18A", "#BC9F6E"),
            ("#DFB36C", "#AF8E5C"),
            ("#CFA35F", "#9F7D4D"),
            ("#C29D62", "#95764A"),
            ("#B99358", "#8A6C40"),
            ("#AD8953", "#7B5E36"),
            ("#997A4C", "#684F2E"),
            ("#88663F", "#58432A"),
            ("#624931", "#3F2F1E"),
            ("#F7C26F", "#B99A68"),
            ("#A39576", "#8F8670"),
            ("#2E8480", "#3F5E5A"),  # small teal bits -> muted
            ("#226965", "#2C4745"),
            ("#211229", "#1B1520"),
        ],
    },
    "Patchwork": {
        "display": "Sunday Stitch",
        "anchors": [
            ("#EAC99B", "#E3D4B8"),  # skin / cream cloth
            ("#FFDBA3", "#EFE2C6"),
            ("#AF9270", "#B3A586"),
            ("#7E6850", "#8B7F68"),
            ("#341C26", "#1C2234"),  # dark plum-brown cloth -> ink navy
            ("#281620", "#141927"),
            ("#40232B", "#242C44"),
            ("#1A0D18", "#0D111B"),
            ("#4F2C35", "#34425E"),  # wine body cloth -> church navy
            ("#4A2932", "#2F3D58"),
            ("#583136", "#3E4E6C"),
            ("#3F2215", "#6B5B48"),  # browns -> tweed
            ("#4F2C1B", "#7A6A55"),
            ("#664025", "#8A7A62"),
            ("#331A0F", "#4B3F33"),
            ("#2A150C", "#3A3128"),
            ("#3E4D49", "#5F7A68"),  # teal patch -> sage
            ("#253334", "#3C5246"),
            ("#122528", "#22332C"),
            ("#3A5950", "#6A8A72"),
        ],
    },
    "Scarecrow": {
        "display": "Blue Harvest",
        "anchors": [
            ("#312344", "#1B2840"),  # purple cloth -> faded indigo denim
            ("#3A2A52", "#213049"),
            ("#251A35", "#121A2A"),
            ("#43325B", "#2B3C58"),
            ("#432C56", "#2D3E5A"),
            ("#522F5D", "#2F4163"),
            ("#5F3769", "#374B6D"),
            ("#70437D", "#41597F"),
            ("#834F8E", "#516C94"),
            ("#453763", "#2F4262"),
            ("#9B7D53", "#A18F6B"),  # straw -> bleached oat straw (muted)
            ("#7D5E37", "#7B6A4A"),
            ("#CEAA74", "#CBB994"),
            ("#34474B", "#425447"),  # teal patch -> sage
            ("#1D3136", "#26362E"),
            ("#000000", "#000000"),
        ],
    },
    "Gargoyle": {
        "display": "Mossed Slate",
        "anchors": [
            ("#504F63", "#3F4F55"),  # violet-grey stone -> green-grey slate
            ("#5A5769", "#475A60"),
            ("#625E6D", "#506469"),
            ("#444458", "#34444A"),
            ("#6D6C81", "#5C7076"),
            ("#79788A", "#6A7E82"),
            ("#616279", "#4F656B"),
            ("#323241", "#222E33"),
            ("#8A828B", "#788884"),
            ("#79717A", "#6B7B78"),
            ("#6B6674", "#5A6B6D"),
            ("#A19492", "#8C9A92"),
            ("#CCBBA7", "#CFC8B4"),  # horn / claw bone
            ("#B8AA9C", "#B0AA98"),
            ("#5E9575", "#587A45"),  # existing green -> moss
            ("#336857", "#34502F"),
        ],
    },
    "Slime": {
        "display": "Blackberry",
        "anchors": [
            ("#0C303F", "#120F26"),
            ("#0C3E47", "#171236"),
            ("#0E4951", "#1D1745"),
            ("#11535A", "#221B4D"),
            ("#125C62", "#271F55"),
            ("#166567", "#2D245C"),
            ("#1C6E6E", "#332A66"),
            ("#327E7A", "#3D3374"),
            ("#34928D", "#483D82"),
            ("#43A39F", "#4C4086"),
            ("#32B1AA", "#574B92"),
            ("#36BCB2", "#5E529A"),
            ("#37CFBA", "#6A5FA6"),
            ("#44C4B6", "#6458A0"),
            ("#6CE1CA", "#8379BA"),
            ("#D6EFE5", "#D4CCE8"),
            ("#141729", "#0B0B18"),
        ],
    },
}
