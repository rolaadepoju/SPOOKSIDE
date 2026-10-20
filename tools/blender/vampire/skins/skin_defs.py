"""Palette and detail definitions for the Vampire skin variants (pure data, no bpy).

Used by build_skin.py. Hex colours are sRGB. `regions` is keyed "<part>:<material index>" (the Body mesh's
`part` and `mi` face attributes: see build_vampire_r5.PART_MATS) and gives the NEW base colour of that region; the
painted gradient, edge and cavity structure of the default's vertex colours is kept (an Oklab translation from the
region's old median to the new base), so a variant is a repaint with its own palette, not a hue shift.
Everything not listed (the eye rings and mouth `dark`, the fangs `cream`) is unchanged.

Design rules every palette keeps (docs/art/vampire/vampire-design.md section 4, art-bible section 5):
  - the face is the brightest large value; the carved-light eyes stay amber (eyelights are their own category)
  - no red, magenta, cyan, yellow or saturated orange mass (reserved signal colours)
  - nothing reads magenta under the Crooked Suburb night grade (lavender ambient, tint 240/234/255)
"""

VARIANTS = {
    "VelvetMoth": {
        "display": "Velvet Moth",
        "blend": "Vampire_VelvetMoth.blend",
        "regions": {
            # warm umber-grey coat: under the lavender night light it goes neutral, never magenta
            "coat:0": "#5E4C52",
            "cape:0": "#9A8580",  # dusty moth-wing taupe
            "cape:1": "#A99BC2",  # ash-lilac lining (the flare)
            "collar:0": "#E2D7C2",  # bone-white rolled collar
            "collar:1": "#9488A8",  # inner roll, a shade darker so the face stays brightest
            "head:0": "#C8BFD8",  # ash-lilac skin (greyer than the default moon-lilac)
            "lid:0": "#C8BFD8",
            "hands:0": "#C8BFD8",
            "ears:0": "#9A8FAA",
            "ink:0": "#2D282F",  # shoes and trousers: soot
            "curl:0": "#2D282F",
            "accent:0": "#B2704A",  # rust-copper trim (muted: never the pumpkin's saturated orange)
        },
        "hair_lo": "#2A262E",
        "hair_hi": "#4B4554",
        "hair_strand": "#7B7389",
        "hair_sheen": "#9A91A8",
        "rough": {"accent": 0.36},
    },
    "CurtainCall": {
        "display": "Curtain Call",
        "blend": "Vampire_CurtainCall.blend",
        "regions": {
            "coat:0": "#243842",  # night-teal black wool
            "cape:0": "#2F3566",  # midnight indigo
            "cape:1": "#9C8A60",  # old-gold satin lining (dusty, never signal yellow)
            "collar:0": "#363C74",
            "collar:1": "#7F7050",
            "head:0": "#CBD1E4",  # moonstone skin
            "lid:0": "#CBD1E4",
            "hands:0": "#CBD1E4",
            "ears:0": "#575D8C",
            "ink:0": "#161A2C",
            "curl:0": "#161A2C",
            "accent:0": "#D2B87E",  # champagne gilt
        },
        "hair_lo": "#15182A",
        "hair_hi": "#323858",
        "hair_strand": "#8E98BC",
        "hair_sheen": "#AEB8D6",
        "rough": {"accent": 0.24},
    },
    "SpecialHandling": {
        # Midnight Mail pass skin (tier 16, premium track): a night-freight handler.
        "display": "Special Handling",
        "blend": "Vampire_SpecialHandling.blend",
        "regions": {
            "coat:0": "#2A3552",  # postal navy wool
            "cape:0": "#34364A",  # charcoal-ink outside
            "cape:1": "#B8A880",  # envelope-paper lining (the flare), security-tint lines painted over it
            "collar:0": "#E2D7C2",  # bone collar
            "collar:1": "#A89A78",
            "head:0": "#D0D3E2",  # moonstone skin (still the brightest large value)
            "lid:0": "#D0D3E2",
            "hands:0": "#D0D3E2",
            "ears:0": "#8D8FA8",
            "ink:0": "#1C1F2E",
            "curl:0": "#1C1F2E",
            "accent:0": "#B08D4A",  # brass
        },
        "hair_lo": "#1B1F30",
        "hair_hi": "#383F5C",
        "hair_strand": "#8A93B4",
        "hair_sheen": "#A9B2D0",
        "rough": {"accent": 0.30},
    },
}

# Part ids as in build_vampire_r5.PART_MATS order (documented here so the detail hooks do not import it).
PART_ID = {
    "coat": 0,
    "cape": 1,
    "collar": 2,
    "head": 3,
    "lid": 4,
    "curl": 5,
    "hands": 6,
    "ears": 7,
    "hair": 8,
    "ink": 9,
    "eyes": 10,
    "dark": 11,
    "cream": 12,
    "accent": 13,
}
