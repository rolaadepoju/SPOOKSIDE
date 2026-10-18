# Exports the useful capture takes as trimmed H.264 clips (1080x1920, 60 fps, no audio).
#   blender -b --factory-startup --python export_clips.py -- <out_dir>
import bpy, sys, os

OUT = sys.argv[sys.argv.index("--") + 1]
RAW = "C:/Users/rolaa/Videos/SPOOKSIDE_AD01_raw/"
FPS = 60

# name, OBS file, in, out (seconds). "USED" clips are in the edit; the others are strong alternates.
CLIPS = [
    ("01_Hook_LitFuseBurst_Crowd_USED", "AD01_2026-10-17_23-48-58.mkv", 1.2, 4.6),
    ("02_ID_Werewolf_PounceAtLens_USED", "AD01_2026-10-17_23-37-01.mkv", 0.6, 2.0),
    ("03_ID_Witch_HexGust_USED", "AD01_2026-10-17_23-37-05.mkv", 0.8, 2.3),
    ("04_ID_Ghost_Phase_USED", "AD01_2026-10-17_23-37-09.mkv", 0.8, 2.2),
    ("05_ID_Skeleton_Approach_USED", "AD01_2026-10-17_23-37-21.mkv", 0.6, 1.9),
    ("06_ID_Vampire_BatBurstAtLens_USED", "AD01_2026-10-17_23-37-26.mkv", 0.4, 1.6),
    ("07_Grab_WitchShrine_Close_USED", "AD01_2026-10-17_23-56-24.mkv", 0.0, 4.4),
    ("08_Grab_WitchShrine_Wide_alt", "AD01_2026-10-17_23-33-00.mkv", 0.8, 3.4),
    ("09_Pounce_KnockLoose_34_USED", "AD01_2026-10-17_23-33-57.mkv", 0.0, 5.6),
    ("10_Pounce_WerewolfLeapAtLens_alt", "AD01_2026-10-17_23-23-10.mkv", 5.0, 10.0),
    ("11_BatBurst_VaultSteal_USED", "AD01_2026-10-17_23-34-45.mkv", 0.5, 4.5),
    ("12_BatBurst_VaultOverShrine_Chase_alt", "AD01_2026-10-17_23-29-59.mkv", 9.5, 16.0),
    ("13_Chase_Pack34_USED", "AD01_2026-10-17_23-36-15.mkv", 0.4, 4.5),
    ("14_Chase_CloseWerewolf_USED", "AD01_2026-10-17_23-58-31.mkv", 0.0, 4.2),
    ("15_Converge_ShrineScrum_USED", "AD01_2026-10-17_23-38-42.mkv", 1.0, 5.3),
    ("16_Hero_VampireMoon_Close_USED", "AD01_2026-10-17_23-57-48.mkv", 0.0, 6.3),
    ("17_Hero_VampireMoon_PumpkinPop_alt", "AD01_2026-10-17_23-42-08.mkv", 0.0, 6.8),
]

os.makedirs(OUT, exist_ok=True)
for name, src, t_in, t_out in CLIPS:
    scn = bpy.data.scenes.new(name)
    scn.render.resolution_x, scn.render.resolution_y = 1080, 1920
    scn.render.resolution_percentage = 100
    scn.render.fps = FPS
    scn.view_settings.view_transform = "Standard"
    scn.view_settings.look = "None"
    scn.sequence_editor_create()
    ed = scn.sequence_editor
    seqs = ed.strips if hasattr(ed, "strips") else ed.sequences
    s = seqs.new_movie("m", RAW + src, 1, 1, fit_method="ORIGINAL")
    dur = s.frame_duration
    first = int(round(t_in * FPS))
    last = min(dur, int(round(t_out * FPS)))
    s.frame_start = 1 - first
    s.frame_final_start = 1
    s.frame_final_end = 1 + (last - first)
    scn.frame_start = 1
    scn.frame_end = last - first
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
    r.ffmpeg.audio_codec = "NONE"
    r.filepath = os.path.join(OUT, "SPOOKSIDE_AD01_SRC_" + name + ".mp4")
    bpy.ops.render.render(animation=True, scene=scn.name)
    print("CLIP", name, round((last - first) / FPS, 2), "s")
