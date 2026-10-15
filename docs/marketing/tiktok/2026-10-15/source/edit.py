# SPOOKSIDE TikTok ad builder (Blender VSE, background). Usage:
#   blender -b --factory-startup --python edit.py -- <cut: hero|hook> <out.mp4> [--still <frame> <png>]
import bpy, sys, os

argv = sys.argv[sys.argv.index("--") + 1:]
CUT, OUT = argv[0], argv[1]
STILL = None
if "--still" in argv:
    i = argv.index("--still")
    STILL = (int(argv[i + 1]), argv[i + 2])

REPO = "C:/Users/rolaa/Documents/SPOOKSIDE"
SCRATCH = "C:/Users/rolaa/AppData/Local/Temp/claude/C--Users-rolaa-Documents-SPOOKSIDE/0063110c-755c-4a01-95d6-79da6cfafea9/scratchpad"
REC_NEW = "C:/Users/rolaa/Videos/2026-10-15 09-47-22.mp4"
REC_CANDLE = "C:/Users/rolaa/Videos/2026-10-15 07-43-44.mp4"
REC_MS_OLD = REPO + "/docs/recordings/2026-10-15/MonsterSelect.mp4"
LET = SCRATCH + "/ad/lettering/"
AUD = REPO + "/assets/audio/review/"
FPS = 60
W, H = 1080, 1920

scn = bpy.context.scene
scn.render.resolution_x, scn.render.resolution_y = W, H
scn.render.resolution_percentage = 100
scn.render.fps = FPS
scn.render.fps_base = 1
scn.sequence_editor_create()
ed = scn.sequence_editor
seqs = ed.strips if hasattr(ed, "strips") else ed.sequences


def F(t):
    return int(round(t * FPS)) + 1


def movie(src, src_t, at, dur, cx, ch, scale=None, push=0.0, y=0.0, crop_w=None, crop_y=(22, 22)):
    """A 9:16 crop of a 1920x1080 source centred on x=cx, placed at timeline second `at`."""
    s = seqs.new_movie("m%d" % len(seqs), src, ch, F(at), fit_method="ORIGINAL")
    sw, sh = s.elements[0].orig_width, s.elements[0].orig_height
    off = F(src_t) - 1
    s.frame_start = F(at) - off
    s.frame_final_start = F(at)
    s.frame_final_end = F(at + dur)
    k = scale or (H / (sh - crop_y[0] - crop_y[1]))
    crop_w = crop_w or int(round(W / k))
    x0 = max(0, min(sw - crop_w, int(cx - crop_w / 2)))
    x1 = min(sw, x0 + crop_w)
    s.crop.min_x, s.crop.max_x = x0, sw - x1
    s.crop.min_y, s.crop.max_y = crop_y
    t = s.transform
    t.scale_x = t.scale_y = k
    t.offset_x = -((x0 + x1) / 2 - sw / 2) * k
    t.offset_y = y + (crop_y[1] - crop_y[0]) / 2 * k
    if push:
        t.keyframe_insert("scale_x", frame=F(at)); t.keyframe_insert("scale_y", frame=F(at))
        t.scale_x = t.scale_y = k * (1 + push)
        t.offset_x = -((x0 + x1) / 2 - sw / 2) * k * (1 + push)
        t.keyframe_insert("scale_x", frame=F(at + dur)); t.keyframe_insert("scale_y", frame=F(at + dur))
        t.keyframe_insert("offset_x", frame=F(at + dur))
        t.offset_x = -((x0 + x1) / 2 - sw / 2) * k
        t.keyframe_insert("offset_x", frame=F(at))
    return s


def color(at, dur, ch, rgb):
    s = seqs.new_effect("c%d" % len(seqs), "COLOR", ch, frame_start=F(at), length=F(at + dur) - F(at))
    s.color = rgb
    return s


def word(name, at, dur, ch, width, y, x=-30, tilt=0.0, stamp=True):
    """A lettering PNG stamped in (overshoot, settle), centred at (x, y) from frame centre."""
    s = seqs.new_image("w%d" % len(seqs), LET + name + ".png", ch, F(at), fit_method="ORIGINAL")
    s.frame_final_end = F(at + dur)
    s.blend_type = "ALPHA_OVER"
    k = width / s.elements[0].orig_width
    t = s.transform
    t.offset_x, t.offset_y = x, y
    t.rotation = tilt
    if stamp:
        for fr, m in ((F(at), 1.35), (F(at) + 4, 0.94), (F(at) + 8, 1.0)):
            t.scale_x = t.scale_y = k * m
            t.keyframe_insert("scale_x", frame=fr); t.keyframe_insert("scale_y", frame=fr)
    else:
        t.scale_x = t.scale_y = k
    return s


def wipe(at, ch):
    """The brand's ink sweep (assets/ui/wipe_ink.png) crossing the frame left to right."""
    s = seqs.new_image("ink%d" % len(seqs), REPO + "/assets/ui/wipe_ink.png", ch, F(at), fit_method="ORIGINAL")
    s.frame_final_end = F(at + 0.30)
    s.blend_type = "ALPHA_OVER"
    sw = s.elements[0].orig_width
    sh = s.elements[0].orig_height
    t = s.transform
    t.scale_x = (W * 2.6) / sw
    t.scale_y = (H * 1.2) / sh
    t.rotation = -0.06
    span = W * 2.6
    t.offset_x = -W / 2 - span / 2
    t.keyframe_insert("offset_x", frame=F(at))
    t.offset_x = W / 2 + span / 2 - W * 0.6
    t.keyframe_insert("offset_x", frame=F(at + 0.30))
    return s


def shade(at, dur):
    """An ink fade over the bottom of the frame (TikTok's caption band): hides the podium ribbon's
    player name."""
    s = seqs.new_image("shade%d" % len(seqs), SCRATCH + "/ad/shade.png", 35, F(at), fit_method="ORIGINAL")
    s.frame_final_end = F(at + dur)
    s.blend_type = "ALPHA_OVER"
    t = s.transform
    t.scale_x = W / s.elements[0].orig_width
    t.scale_y = 760 / s.elements[0].orig_height
    t.offset_y = -H / 2 + 380
    return s


def sfx(name, at, vol=0.6):
    path = AUD + name
    if not os.path.exists(path):
        print("MISSING", path)
        return None
    s = seqs.new_sound("s%d" % len(seqs), path, 60 + len([x for x in seqs if x.type == "SOUND"]) % 20, F(at))
    s.volume = vol
    return s


# Monster-select previews (the big model on the left of the screen).
MS = {
    "werewolf": (REC_NEW, 27.0),
    "ghost": (REC_MS_OLD, 14.0),
    "skeleton": (REC_NEW, 31.3),
    "witch": (REC_NEW, 34.0),
}
MS_CX = 520

if CUT == "hero":
    T = 0.0
    # 1 HOOK: Lit Fuse on the Witch's head under the shrine; it pops at ~1.4 s.
    movie(REC_NEW, 131.1, T, 1.9, 860, 1, push=0.10)
    word("ad_keep_it", T + 0.0, 1.9, 40, 820, -170)
    word("ad_if_you_can", T + 0.85, 1.05, 41, 760, -350, tilt=-0.04)
    sfx("keep/SPK_KEEP_LitFuse_Stage2_v01.wav", T, 0.55)
    sfx("keep/SPK_KEEP_LitFuse_Burst_v01.wav", T + 0.85, 0.8)
    T += 1.9
    # 2 The pumpkin back on its shrine (glowing), then the grab: it lands on her head.
    movie(REC_NEW, 118.2, T, 1.0, 760, 1)
    sfx("keep/SPK_KEEP_Pumpkin_Appear_v01.wav", T, 0.5)
    T += 1.0
    movie(REC_NEW, 122.9, T, 1.8, 820, 1, push=0.05)
    word("ad_hold_it", T + 0.35, 1.45, 40, 700, -170)
    word("ad_to_score", T + 0.6, 1.2, 41, 700, -340, tilt=0.03)
    sfx("keep/SPK_KEEP_Carry_Start_v01.wav", T + 0.35, 0.6)
    T += 1.8
    wipe(T - 0.12, 50)
    sfx("ui/SPK_UI_Press_Primary_01_v01.wav", T - 0.1, 0.5)
    # 4 PICK YOUR MONSTER: four quick previews.
    for i, m in enumerate(("werewolf", "ghost", "skeleton", "witch")):
        src, st = MS[m]
        movie(src, st, T, 0.7, MS_CX, 1, crop_y=(22, 160))
        sfx("ui/SPK_UI_Select_0%d_v01.wav" % (1 + i % 3), T, 0.5)
        if i == 0:
            word("ad_pick_your", T + 0.05, 2.75, 40, 640, -230, x=-20)
            word("ad_monster", T + 0.25, 2.55, 41, 800, -400, x=-20, tilt=-0.03)
        T += 0.7
    wipe(T - 0.12, 50)
    # 5 LIGHT YOUR CANDLES: the live Mastery moment (candle 2 lit), on a night card.
    color(T, 1.6, 1, (0.08, 0.09, 0.15))
    movie(REC_CANDLE, 674.0, T, 1.6, 1020, 2, scale=1.8, crop_w=600, crop_y=(240, 460), y=-120, push=0.05)
    word("ad_light_your", T + 0.05, 1.55, 40, 640, 620, x=0)
    word("ad_candles", T + 0.25, 1.35, 41, 780, 460, x=0, tilt=0.03)
    sfx("ui/SPK_UI_Reward_Unlock_v01.wav", T + 0.5, 0.6)
    T += 1.6
    # 5b The night town (the map intro's clock tower and moon): SPOOKSIDE's look.
    movie(REC_MS_OLD, 28.7, T, 1.5, 960, 1, push=0.06)
    sfx("match/SPK_MAP_CS_BellToll_v01.wav", T, 0.45)
    T += 1.5
    wipe(T - 0.12, 50)
    # 6 PAYOFF: the Top 3 stage, the Witch rising onto plinth 1.
    movie(REC_NEW, 301.5, T, 1.8, 960, 1, push=0.06)
    shade(T, 1.8 + 2.6)
    sfx("match/SPK_MAP_CS_BellStinger_v01.wav", T + 0.1, 0.7)
    T += 1.8
    # 7 END CARD: the stage held under the title.
    end = movie(REC_NEW, 303.3, T, 2.6, 960, 1)
    end.color_multiply = 0.45
    word("logo_spookside", T + 0.05, 2.55, 40, 900, 300, x=-20)
    word("ad_private_testing", T + 0.45, 2.15, 41, 620, 140, x=-20, stamp=False)
    word("ad_soon", T + 0.60, 2.0, 42, 300, 30, x=-20)
    sfx("ui/SPK_UI_Reward_Unlock_v01.wav", T + 0.05, 0.5)
    T += 2.6
elif CUT == "hook":
    T = 0.0
    movie(REC_NEW, 122.9, T, 1.0, 820, 1, push=0.05)
    word("ad_steal_the", T + 0.0, 2.3, 40, 700, -170)
    word("ad_pumpkin", T + 0.35, 1.95, 41, 860, -350, tilt=-0.03)
    sfx("keep/SPK_KEEP_Carry_Start_v01.wav", T + 0.35, 0.6)
    T += 1.0
    movie(REC_NEW, 131.6, T, 1.3, 860, 1, push=0.08)
    sfx("keep/SPK_KEEP_LitFuse_Burst_v01.wav", T + 0.35, 0.8)
    T += 1.3
    wipe(T - 0.12, 50)
    for i, m in enumerate(("werewolf", "ghost", "skeleton", "witch")):
        src, st = MS[m]
        movie(src, st, T, 0.45, MS_CX, 1, crop_y=(22, 160))
        sfx("ui/SPK_UI_Select_0%d_v01.wav" % (1 + i % 3), T, 0.5)
        T += 0.45
    wipe(T - 0.12, 50)
    movie(REC_NEW, 301.5, T, 1.8, 960, 1, push=0.06)
    shade(T, 1.8 + 1.9)
    sfx("match/SPK_MAP_CS_BellStinger_v01.wav", T + 0.1, 0.7)
    T += 1.8
    end = movie(REC_NEW, 303.3, T, 1.9, 960, 1)
    end.color_multiply = 0.45
    word("logo_spookside", T + 0.05, 1.85, 40, 900, 300, x=-20)
    word("ad_private_testing", T + 0.4, 1.5, 41, 620, 140, x=-20, stamp=False)
    word("ad_soon", T + 0.55, 1.35, 42, 300, 30, x=-20)
    sfx("match/SPK_MAP_CS_BellToll_v01.wav", T + 0.05, 0.6)
    T += 1.9

if CUT == "cover":
    T = 0.0
    movie(REC_NEW, 129.2, T, 0.5, 850, 1, scale=1920 / (1080 - 22 - 215), crop_y=(22, 215), y=-60)
    shade(T, 0.5)
    word("logo_spookside", T, 0.5, 41, 960, -560, x=0, stamp=False)
    T += 0.5

scn.frame_start = 1
scn.frame_end = F(T) - 1
print("CUT", CUT, "seconds", round(T, 2), "frames", scn.frame_end)

if STILL:
    scn.render.image_settings.file_format = "PNG"
    scn.frame_set(STILL[0])
    scn.render.filepath = STILL[1]
    bpy.ops.render.render(write_still=True)
else:
    r = scn.render
    try:
        r.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    r.image_settings.file_format = "FFMPEG"
    r.ffmpeg.format = "MPEG4"
    r.ffmpeg.codec = "H264"
    r.ffmpeg.constant_rate_factor = "HIGH"
    r.ffmpeg.ffmpeg_preset = "GOOD"
    r.ffmpeg.gopsize = 30
    r.ffmpeg.audio_codec = "AAC"
    r.ffmpeg.audio_bitrate = 192
    r.ffmpeg.audio_channels = "STEREO"
    r.filepath = OUT
    bpy.ops.render.render(animation=True)
    print("WROTE", OUT)
