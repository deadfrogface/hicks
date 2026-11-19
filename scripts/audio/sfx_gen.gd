## SfxGen – deterministic procedural generators for every HICKS! sound.
## Used by bake_audio.gd (writes res://audio/*.wav) and by sfx.gd as runtime fallback.
## Each variant key ("shot_v1", "hicks_p2_v3", ...) is seeded by hash(key), so baking
## and fallback synthesis produce identical audio.
extends RefCounted

const Synth = preload("res://scripts/audio/synth.gd")

const NAMES := ["hicks", "shot", "hit", "chili", "water", "burp", "explode", "enemy_die", "boss",
	"igel_fart", "igel_roll", "frog_yawn", "frog_suck", "frog_snap", "combo", "life_lost", "boss_stinger", "game_over", "victory",
	"llama_spit", "puddle_splat", "puddle_step", "elite_spawn", "elite_hit", "elite_die", "elite_tell", "elite_stomp",
	"ui_move", "ui_select", "ui_back", "ui_error", "ui_pause", "ui_unpause",
	"mega_hicks", "overheat",
	"mole_dig", "mole_emerge", "mole_warn", "mole_burp",
	"announce_wave", "announce_boss", "announce_last_player", "announce_revive",
	"highscore", "barrel_hit", "barrel_break", "crate_hit", "crate_break", "combo_tick",
	"mint_spawn", "mint_frost_hit", "mint_die", "emote",
	"whale_suck", "whale_steam", "whale_spawn", "whale_spout", "whale_hit", "whale_die", "whale_stinger",
	"whale_dive", "whale_crash",
	"sprint_start", "pickup", "pickle_pickup",
	"pretzel_whistle", "pretzel_die", "pretzel_spawn", "pretzel_hit", "pretzel_dash", "pretzel_rage",
	"chain_zap", "chain_chord", "tutorial_prompt", "tutorial_done", "tutorial_hint",
	"grill_burn", "stall_creak", "stall_crash",
	"grillmeister_throw", "grillmeister_sizzle", "grillmeister_intro", "grillmeister_die", "grillmeister_hit",
	"grillmeister_tell", "revive",
	"ice_slide", "softserve_shot", "softserve_hit", "scoop_roll", "scoop_split", "scoop_die",
	"softserve_tell", "scoop_spawn",
	"arena_kueche", "arena_nachtmarkt", "arena_eisdiele",
	"eiskoenig_intro", "eiskoenig_frost_tell", "eiskoenig_frost", "eiskoenig_throw", "eiskoenig_hit", "eiskoenig_die",
	"suppenkasper_intro", "suppenkasper_throw", "suppenkasper_splash", "suppenkasper_steam_tell", "suppenkasper_steam",
	"suppenkasper_hit", "suppenkasper_die",
	"zuckerwatte_intro", "zuckerwatte_tell", "zuckerwatte_puff", "zuckerwatte_hit", "zuckerwatte_split",
	"zuckerwatte_die", "zuckerwatte_flock_die",
	"perk_offer", "perk_pick", "perk_timeout",
	"stats_tick", "stats_done", "miniboss_rage",
	"versus_round_start", "versus_round_win", "versus_round_draw", "versus_match_win",
	"popcorn_spawn", "popcorn_tell", "popcorn_pop", "popcorn_hit", "popcorn_die",
	"rutschkugel_spawn", "rutschkugel_tell", "rutschkugel_roll", "rutschkugel_bounce", "rutschkugel_hit",
	"rutschkugel_die",
	"powerup_turbo", "powerup_schild", "shield_break",
	"zapfenmoewe_spawn", "zapfenmoewe_tell", "zapfenmoewe_hit", "zapfenmoewe_die", "eiszapfen_tell", "eiszapfen_impact",
	"mod_eiszeit", "mod_nachtschicht", "mod_glaskanone", "mod_dauerhicks", "mod_turbo", "mod_gurkenregen", "mod_generic",
	"laternengeist_spawn", "laternengeist_blink", "laternengeist_tell", "laternengeist_shot", "laternengeist_hit", "laternengeist_die", "laternengeist_ember_hit",
	"go_record", "go_mvp", "versus_match_draw", "vs_podium", "boss_tell", "boss_lock", "boss_phase", "boss_spiess", "boss_spiess_hit", "jump", "land", "chili_pickup", "water_pickup", "stomp", "fall_respawn", "plat_step", "kn_crouch", "kn_jump", "kn_land", "jump_pad",
	"gr_spawn", "gr_dig", "gr_crack", "gr_burst", "gr_grab", "gr_release", "gr_die",
	"gr_break", "wave_zombies", "wave_geister",
	"elite_walze_tell", "elite_walze", "elite_boeller_tell", "elite_boeller", "elite_frost_tell", "elite_frost",
	"edge_teeter", "fall_warn", "drop_ping", "heartbeat", "ui_join", "ui_leave", "title_hic"]
## Player voices P1..P4 – pitch AND timbre differ (formants, waveform, envelope, vibrato,
## rasp/nasal/sub, consonant click, double-hiccup odds). HICKS_PITCH mirrors "pitch".
##   P1 "hic"  mid, round      P2 "hiip" high, squeaky, fast vibrato
##   P3 "hupp" low, buzzy/dark, sub, often double   P4 "heck" nasal, raspy, sharp "ck"
const PLAYER_VOICES := [
	{"name": "hic", "pitch": 1.0, "f0": [165.0, 205.0], "glide": [0.6, 1.0], "vowels": [[330.0, 2100.0], [380.0, 1900.0]],
		"f1_glide": 1.35, "saw": 0.6, "duty": [0.25, 0.35], "vib": [0.0, 0.02], "vib_rate": [18.0, 24.0],
		"attack": 0.006, "decay": 0.35, "dur": [0.15, 0.21], "stop": [0.75, 0.85], "double": 0.15,
		"double_pitch": 1.12, "double_gap": 1.15, "rasp": 0.0, "nasal": 0.0, "sub": 0.0,
		"click": 0.45, "click_cut": 0.3, "click_len": 0.003, "whistle": 1.0, "f2_gain": 1.4},
	{"name": "hiip", "pitch": 1.45, "f0": [180.0, 220.0], "glide": [1.1, 1.6], "vowels": [[270.0, 2800.0], [300.0, 3100.0]],
		"f1_glide": 1.2, "saw": 0.3, "duty": [0.1, 0.16], "vib": [0.04, 0.07], "vib_rate": [28.0, 36.0],
		"attack": 0.004, "decay": 0.15, "dur": [0.2, 0.27], "stop": [0.84, 0.92], "double": 0.1,
		"double_pitch": 1.2, "double_gap": 1.1, "rasp": 0.0, "nasal": 0.0, "sub": 0.0,
		"click": 0.3, "click_cut": 0.5, "click_len": 0.002, "whistle": 1.25, "f2_gain": 2.2},
	{"name": "hupp", "pitch": 0.68, "f0": [160.0, 200.0], "glide": [0.15, 0.4], "vowels": [[330.0, 800.0], [380.0, 900.0]],
		"f1_glide": 1.1, "saw": 0.9, "duty": [0.4, 0.5], "vib": [0.0, 0.01], "vib_rate": [8.0, 12.0],
		"attack": 0.012, "decay": 0.55, "dur": [0.13, 0.18], "stop": [0.62, 0.72], "double": 0.3,
		"double_pitch": 0.95, "double_gap": 1.3, "rasp": 0.0, "nasal": 0.0, "sub": 1.0,
		"click": 0.8, "click_cut": 0.08, "click_len": 0.006, "whistle": 0.75, "f2_gain": 0.5},
	{"name": "heck", "pitch": 1.15, "f0": [235.0, 275.0], "glide": [0.4, 0.7], "vowels": [[560.0, 1800.0], [520.0, 1700.0]],
		"f1_glide": 1.25, "saw": 0.5, "duty": [0.4, 0.48], "vib": [0.02, 0.04], "vib_rate": [10.0, 14.0],
		"attack": 0.005, "decay": 0.3, "dur": [0.14, 0.2], "stop": [0.7, 0.8], "double": 0.2,
		"double_pitch": 1.05, "double_gap": 1.15, "rasp": 0.35, "nasal": 0.5, "sub": 0.0,
		"click": 0.8, "click_cut": 0.7, "click_len": 0.005, "whistle": 1.1, "f2_gain": 2.0},
]
const HICKS_PITCH := [1.0, 1.45, 0.68, 1.15]
const HICKS_PLAYERS := 4
const HICKS_VARIANTS := 7
const PICKLE_VARIANTS := 6
const SFX_VARIANTS := 3
## Sounds with a different variant count. "combo" variants are levels 1..8 (rising pitch).
const VARIANT_COUNT := {"shot": 7, "combo": 8, "boss_stinger": 4, "game_over": 1, "victory": 1,
	"ui_move": 4, "ui_select": 1, "ui_back": 1, "ui_error": 1, "ui_pause": 1, "ui_unpause": 1,
	"ui_join": 4, "ui_leave": 4, "title_hic": 3,   # ui_join/ui_leave v = pid
	"mega_hicks": 8,   # player p uses variants 2p, 2p+1 (voice pitch per player)
	"overheat": 8,     # v = 2*player + urgent (0 = >=70 % steam burst, 1 = >=90 % kettle + alarm)
	"mole_dig": 3, "mole_emerge": 3, "mole_warn": 2, "mole_burp": 3,
	"announce_wave": 8,          # v = wave-1 (key/intensity rise), beyond 8: pitch_scale
	"announce_boss": 1,
	"announce_last_player": 5,   # v = player (hicks colour), 4 = neutral
	"announce_revive": 5,
	"highscore": 1, "combo_tick": 2,
	"stats_done": 2,
	"gr_crack": 2, "wave_zombies": 1, "wave_geister": 1,
	"elite_walze_tell": 2, "elite_boeller_tell": 2, "elite_frost_tell": 2,
	"edge_teeter": 3, "fall_warn": 2, "drop_ping": 6, "heartbeat": 3,   # drop_ping v = 2*type + k (chili/water/other)   # Kanten-Wackeln / Absturz-Pfeifen (sfx.gd _update_edge)   # world elites (world_elite.gd): tells exact tell length
	"go_record": 1, "go_mvp": 4, "versus_match_draw": 1, "vs_podium": 3, "boss_tell": 3, "boss_lock": 2, "boss_phase": 3, "boss_spiess": 2, "boss_spiess_hit": 3, "jump": 4, "land": 6, "chili_pickup": 3, "water_pickup": 3, "stomp": 3, "fall_respawn": 1, "plat_step": 12, "kn_crouch": 3, "kn_jump": 3, "kn_land": 3, "jump_pad": 3,   # go_mvp v = pid; vs_podium v0 low/1 2nd/2 winner; boss_tell v0 generic/1 slam/2 suck
	"mod_eiszeit": 1, "mod_nachtschicht": 1, "mod_glaskanone": 1, "mod_dauerhicks": 1, "mod_turbo": 1, "mod_gurkenregen": 1, "mod_generic": 1,
	"versus_round_start": 4,   # v0-2 = "3","2","1", v3 = "LOS!"
	"versus_round_win": 4,     # v = winner pid (voice colour)
	"versus_match_win": 4,     # v = winner pid   # v0 normal, v1 "big" (record run)
	"emote": 12,
	"whale_stinger": 4,
	"pickle_pickup": 8,
	"chain_chord": 3,      # v = chain length - 2 (2: fifth, 3: major triad, 4: maj9 + glitter arp), in C
	"tutorial_prompt": 2, "tutorial_done": 1,
	"ice_slide": 3, "softserve_shot": 3, "softserve_hit": 3, "scoop_roll": 3, "scoop_split": 3, "scoop_die": 3,
	"softserve_tell": 3, "scoop_spawn": 3,
	"zuckerwatte_intro": 2,    # v0 W8 (night_s0, A), v1 W23 (night_s6, +6)
	"suppenkasper_intro": 2,   # v0 W4 (A), v1 W19 (D, endless key)
	"eiskoenig_intro": 2,   # v1 a whole tone higher (second appearance, W29)
	"arena_kueche": 7, "arena_nachtmarkt": 7, "arena_eisdiele": 7,   # v = endless stage 0..6 (key + tempo of the target music)
	"revive": 3,           # rising hiccup arp + warm pad swell (~1 s); player colour via pitch at runtime
	"grillmeister_intro": 2}   # v = 2*player + k (player voice "ääh-sauer")   # v = phase-1 (wasabi whale boss)   # v = 3*player + k: k0 "hic-hic-HUI!" yodel, k1 giggle, k2 raspberry blubb (player voice)   # combo_tick: v0 plain, v1 glitter (pitch per level at runtime)     # 0,1 = warning (>=70 %), 2,3 = urgent (>=90 %)
## Loudness targets (dBFS, short-term max RMS over 50 ms windows; peaks soft-limited to -0.45 dBFS).
## Music is measured as whole-loop RMS and sits below SFX (runtime music_volume_db adds more).
const LOUDNESS_DB := {
	"voice": -12.0,    # hicks, burp, life_lost, frog_yawn
	"impact": -12.0,   # shot, hit, explode, enemy_die, frog_snap, igel_roll, boss
	"ambient": -14.0,  # chili, water, igel_fart, frog_suck
	"ui": -15.0,       # combo
	"jingle": -13.0,   # boss_stinger, game_over, victory
	"music": -17.0,    # loops (whole-loop RMS); fight stems share the full-mix gain
	"ambient_loop": -28.0,  # arena ambience bed (whole-loop RMS), well below the music
	"steam_loop": -21.0,    # per-player overheat hiss loop (whole-loop RMS)
	"kettle_loop": -20.0,   # per-player >=90 % kettle whistle + alarm loop
	"dazed_loop": -22.0,
	"frost_loop": -24.0,
	"suck_loop": -20.0,
	"sprint_loop": -27.0,
	"slide_loop": -27.0,    # ice slide loop (eisdiele, per sliding player)
	"roll_loop": -25.0,
	"hiss_loop": -26.0,
	"cloud_loop": -27.0, "wind_loop": -29.0,
	"irrlicht_loop": -27.0,
	"turbo_loop": -29.0,     # versus turbo power-up active (per player)
	"schild_loop": -31.0,    # versus shield active (per player)  # lantern ghost will-o'-wisp orb hum (per orb, positional)
	"stats_loop": -22.0,    # game-over / stats screen loop (calm, whole-loop RMS)
	"mb_layer": -21.0,      # mini-boss music layer (whole-loop RMS), sits on top of the arena music    # zuckerwatte sticky cloud loop     # suppenkasper steam zone hiss loop     # scoop buddy rolling loop
	"grill_loop": -24.0,    # grill plate sizzle loop (hazard)   # per-player sprint pant + tippy-steps loop (quiet, not annoying)     # wasabi whale suction loop (boss attack, must read clearly)    # per-player frost status loop (whole-loop RMS)    # burp mole dazed loop (birdies + whimper), whole-loop RMS
}
const CATEGORY := {
	"hicks": "voice", "burp": "voice", "life_lost": "voice", "frog_yawn": "voice",
	"shot": "impact", "hit": "impact", "explode": "impact", "enemy_die": "impact",
	"frog_snap": "impact", "igel_roll": "impact", "boss": "impact",
	"chili": "ambient", "water": "ambient", "igel_fart": "ambient", "frog_suck": "ambient",
	"combo": "ui", "boss_stinger": "jingle", "game_over": "jingle", "victory": "jingle",
	"llama_spit": "voice", "puddle_splat": "impact", "puddle_step": "ambient",
	"elite_spawn": "jingle", "elite_hit": "impact", "elite_die": "impact", "elite_tell": "voice", "elite_stomp": "impact",
	"mega_hicks": "impact", "overheat": "ambient",
	"highscore": "jingle", "barrel_hit": "impact", "barrel_break": "impact", "crate_hit": "impact",
	"crate_break": "impact", "combo_tick": "ui",
	"emote": "voice", "mint_spawn": "ambient",
	"whale_suck": "ambient", "whale_steam": "ambient", "whale_spawn": "voice", "whale_spout": "ambient",
	"whale_hit": "impact", "whale_die": "impact", "whale_stinger": "jingle",
	"whale_dive": "ambient", "whale_crash": "impact",
	"sprint_start": "ambient", "pickup": "ambient", "pickle_pickup": "voice",
	"chain_zap": "impact", "chain_chord": "jingle", "tutorial_prompt": "ui", "tutorial_done": "ui", "tutorial_hint": "ui",
	"revive": "jingle",
	"arena_kueche": "jingle", "arena_nachtmarkt": "jingle", "arena_eisdiele": "jingle",
	"eiskoenig_intro": "jingle", "eiskoenig_frost_tell": "ambient", "eiskoenig_frost": "ambient",
	"eiskoenig_throw": "ambient", "eiskoenig_hit": "impact", "eiskoenig_die": "impact",
	"suppenkasper_intro": "jingle", "suppenkasper_throw": "ambient", "suppenkasper_splash": "impact",
	"suppenkasper_steam_tell": "ambient", "suppenkasper_steam": "ambient", "suppenkasper_hit": "impact",
	"suppenkasper_die": "impact",
	"zuckerwatte_intro": "jingle", "zuckerwatte_tell": "ambient", "zuckerwatte_puff": "ambient",
	"zuckerwatte_hit": "impact", "zuckerwatte_split": "impact", "zuckerwatte_die": "impact",
	"zuckerwatte_flock_die": "ui",
	"perk_offer": "jingle", "perk_pick": "ui", "perk_timeout": "ui",
	"versus_round_start": "ui", "versus_round_win": "jingle", "versus_round_draw": "jingle", "versus_match_win": "jingle",
	"stats_tick": "ui", "stats_done": "ui", "miniboss_rage": "voice",
	"gr_break": "impact", "wave_zombies": "jingle", "wave_geister": "jingle",
	"edge_teeter": "ambient", "fall_warn": "ambient", "drop_ping": "ui", "heartbeat": "ambient",
	"elite_walze_tell": "voice", "elite_walze": "impact", "elite_boeller_tell": "voice", "elite_boeller": "impact", "elite_frost_tell": "voice", "elite_frost": "impact",
	"gr_spawn": "voice", "gr_dig": "impact", "gr_crack": "ambient", "gr_burst": "impact", "gr_grab": "voice", "gr_release": "voice", "gr_die": "impact",
	"go_record": "jingle", "go_mvp": "ui", "versus_match_draw": "jingle", "vs_podium": "ui", "boss_tell": "voice", "boss_lock": "impact", "boss_phase": "impact", "boss_spiess": "impact", "boss_spiess_hit": "impact", "jump": "ui", "land": "impact", "chili_pickup": "ui", "water_pickup": "ui", "stomp": "impact", "fall_respawn": "ui", "plat_step": "ui", "kn_crouch": "voice", "kn_jump": "voice", "kn_land": "impact", "jump_pad": "impact",
	"popcorn_spawn": "voice", "popcorn_tell": "ambient", "popcorn_pop": "impact", "popcorn_hit": "impact", "popcorn_die": "impact",
	"rutschkugel_spawn": "voice", "rutschkugel_tell": "ambient", "rutschkugel_roll": "ambient", "rutschkugel_bounce": "impact",
	"rutschkugel_hit": "impact", "rutschkugel_die": "impact",
	"mod_eiszeit": "jingle", "mod_nachtschicht": "jingle", "mod_glaskanone": "jingle", "mod_dauerhicks": "jingle",
	"mod_turbo": "jingle", "mod_gurkenregen": "jingle", "mod_generic": "jingle",
	"zapfenmoewe_spawn": "voice", "zapfenmoewe_tell": "voice", "zapfenmoewe_hit": "impact", "zapfenmoewe_die": "impact",
	"eiszapfen_tell": "ambient", "eiszapfen_impact": "impact",
	"powerup_turbo": "ui", "powerup_schild": "ui", "shield_break": "impact",
	"laternengeist_spawn": "voice", "laternengeist_blink": "voice", "laternengeist_tell": "ambient", "laternengeist_shot": "impact", "laternengeist_hit": "impact",
	"laternengeist_die": "impact", "laternengeist_ember_hit": "impact",
	"ice_slide": "ambient", "softserve_shot": "impact", "softserve_hit": "impact", "scoop_roll": "ambient",
	"scoop_split": "impact", "scoop_die": "impact", "softserve_tell": "ambient", "scoop_spawn": "voice",
	"grill_burn": "ambient", "stall_creak": "ambient", "stall_crash": "impact",
	"grillmeister_throw": "ambient", "grillmeister_sizzle": "ambient", "grillmeister_intro": "jingle",
	"grillmeister_die": "impact", "grillmeister_hit": "impact", "grillmeister_tell": "ambient",
	"pretzel_whistle": "voice", "pretzel_die": "impact", "pretzel_spawn": "voice", "pretzel_hit": "impact",
	"pretzel_dash": "ambient", "pretzel_rage": "voice", "mint_frost_hit": "impact", "mint_die": "impact",
	"announce_wave": "jingle", "announce_boss": "jingle", "announce_last_player": "jingle", "announce_revive": "jingle",
	"mole_dig": "ambient", "mole_emerge": "impact", "mole_warn": "ambient", "mole_burp": "impact",
	"ui_move": "ui", "ui_select": "ui", "ui_back": "ui", "ui_error": "ui", "ui_pause": "ui", "ui_unpause": "ui",
	"ui_join": "ui", "ui_leave": "ui", "title_hic": "ui",
}
const PEAK_CEILING := 0.95

## Music: every track is 8 bars x 16 steps; value = samples per 16th step @ 22050 Hz
## (title ~138 BPM, fight ~165 BPM, boss phases ~150/170/189/210 BPM).
const MUSIC_STEPS := 128
const MUSIC_TRACKS := {
	"title": 5000, "fight": 2000,   # title: STEP = one 8th @ ~132 BPM -> 16 bars
	"fight_base": 2000, "fight_lead": 2000, "fight_extra": 2000, "fight_gag": 2000,
	"fight_heat": 2000,  # heat layer: latin/chili percussion + mariachi chip trumpets
	"fight_chili": 2000, "fight_water": 2000,  # rhythm stems: chili perc / water pluck, faded by player count
	"boss_p1": 2200, "boss_p2": 1950, "boss_p3": 1750, "boss_p4": 1575,
	"boss_p1_chili": 2200, "boss_p2_chili": 1950, "boss_p3_chili": 1750, "boss_p4_chili": 1575,
	"boss_p1_water": 2200, "boss_p2_water": 1950, "boss_p3_water": 1750, "boss_p4_water": 1575,
	"ambient": 2100,   # arena ambience loop (~12.2 s), not a music track
	"steam": 1000,     # overheat hiss loop (~5.8 s), not a music track
	"kettle": 1000,    # overheat kettle/alarm loop (~5.8 s), not a music track
	"mole_dazed": 350,
	"frost": 700,      # frost status loop (~4.1 s), not a music track
	# endless mode (wave 11+): stage N = +N semitones, +6N BPM over fight (165.4 BPM); full mix + heat stem
	"endless_s1": 1930, "endless_s2": 1864, "endless_s3": 1803, "endless_s4": 1746, "endless_s5": 1693, "endless_s6": 1642,
	"endless_s1_heat": 1930, "endless_s2_heat": 1864, "endless_s3_heat": 1803, "endless_s4_heat": 1746,
	"endless_s5_heat": 1693, "endless_s6_heat": 1642,
	"endless_s1_chili": 1930, "endless_s2_chili": 1864, "endless_s3_chili": 1803, "endless_s4_chili": 1746,
	"endless_s5_chili": 1693, "endless_s6_chili": 1642,
	"endless_s1_water": 1930, "endless_s2_water": 1864, "endless_s3_water": 1803, "endless_s4_water": 1746,
	"endless_s5_water": 1693, "endless_s6_water": 1642,
	# wasabi whale boss (wave 15): heavier/slower than boss_p*, D "in" pentatonic, taiko, wobble bass
	"whale_p1": 2600, "whale_p2": 2400, "whale_p3": 2200, "whale_p4": 2000,
	"whale_p1_chili": 2600, "whale_p2_chili": 2400, "whale_p3_chili": 2200, "whale_p4_chili": 2000,
	"whale_p1_water": 2600, "whale_p2_water": 2400, "whale_p3_water": 2200, "whale_p4_water": 2000,
	"whale_suck_loop": 700,
	"grill_sizzle_loop": 600,   # grill sizzle loop (~3.5 s)
	"ambient_night": 2100,      # night market ambience (~12.2 s), replaces "ambient" in arena nachtmarkt
	# night market arena: fight/endless variants (same tempo/structure, heat stem shared with endless_sN/fight)
	"night_s0": 2000, "night_s1": 1930, "night_s2": 1864, "night_s3": 1803, "night_s4": 1746, "night_s5": 1693, "night_s6": 1642,
	# ice cream parlour arena (W21+): celesta/glockenspiel variants, same tempo grid
	"ice_s0": 2000, "ice_s1": 1930, "ice_s2": 1864, "ice_s3": 1803, "ice_s4": 1746, "ice_s5": 1693, "ice_s6": 1642,
	"ambient_ice": 2100,        # eisdiele ambience (~12.2 s): fridge hum + waffle cracks
	"ambient_wind": 2100,       # Hoehenwind (~12.2 s, seamless): fades in while players stand on tier-2 platforms
	"ice_slide_loop": 600,      # ice slide loop (~3.5 s)
	"scoop_roll_loop": 600,
	"steam_hiss_loop": 600,
	"zw_cloud_loop": 600,
	"turbo_loop": 300, "schild_loop": 300,   # versus power-up loops (~1.74 s)
	"laternengeist_irrlicht_loop": 600,   # lantern ghost orb hum (~3.5 s)
	# mini-boss music layers (sample-locked extra stem of the arena music, same tempo/key/stage):
	# mb_sk (Suppenkasper, kueche), mb_zw (Zuckerwatte-Zausel) + mb_gm (Grillmeister, nachtmarkt), mb_ek (Eiskoenig, eisdiele)
	"mb_sk_s0": 2000, "mb_sk_s1": 1930, "mb_sk_s2": 1864, "mb_sk_s3": 1803, "mb_sk_s4": 1746, "mb_sk_s5": 1693, "mb_sk_s6": 1642,
	"mb_zw_s0": 2000, "mb_zw_s1": 1930, "mb_zw_s2": 1864, "mb_zw_s3": 1803, "mb_zw_s4": 1746, "mb_zw_s5": 1693, "mb_zw_s6": 1642,
	"mb_gm_s0": 2000, "mb_gm_s1": 1930, "mb_gm_s2": 1864, "mb_gm_s3": 1803, "mb_gm_s4": 1746, "mb_gm_s5": 1693, "mb_gm_s6": 1642,
	"mb_ek_s0": 2000, "mb_ek_s1": 1930, "mb_ek_s2": 1864, "mb_ek_s3": 1803, "mb_ek_s4": 1746, "mb_ek_s5": 1693, "mb_ek_s6": 1642,
	# theme-wave layers (same slot): mb_zh ZOMBIE-HORDE, mb_gs GEISTERSTUNDE
	"mb_zh_s0": 2000, "mb_zh_s1": 1930, "mb_zh_s2": 1864, "mb_zh_s3": 1803, "mb_zh_s4": 1746, "mb_zh_s5": 1693, "mb_zh_s6": 1642,
	"mb_gs_s0": 2000, "mb_gs_s1": 1930, "mb_gs_s2": 1864, "mb_gs_s3": 1803, "mb_gs_s4": 1746, "mb_gs_s5": 1693, "mb_gs_s6": 1642,
	# eisdiele wave accents (same slot, only the stage that wave plays): W11 i1, W12 i2, W13 i3, W14 wv (whale pre-roll)
	"mb_i1_s2": 1864, "mb_i2_s2": 1864, "mb_i3_s3": 1803, "mb_wv_s3": 1803,       # zuckerwatte sticky cloud loop (~3.5 s)     # suppenkasper steam zone loop (~3.5 s)     # scoop buddy rolling loop (~3.5 s)
	"versus_s0": 1879, "versus_s1": 1879, "versus_s2": 1879,   # versus duel music: 16th @ 176 BPM, s0 neutral / s1 lead / s2 match point
	"versus_chili": 1879, "versus_water": 1879,
	"stats_loop": 5600,   # game-over stats screen: STEP = one 8th @ ~118 BPM, 16 bars (~32.5 s), calm
	"sprint_p0": 300, "sprint_p1": 300, "sprint_p2": 300, "sprint_p3": 300,   # sprint loops (~1.74 s) per voice   # suction loop (~4.1 s), not a music track; pitch rises at runtime # burp mole dazed loop (~2.03 s), not a music track
}
const BOSS_PHASES := 4
## Boss key per phase in semitones over E (P3 F, P4 F#); stingers use the same root.
const BOSS_TRANSPOSE := [0, 0, 1, 2]
## Fight stems (baked as fight_<stem>.wav), in the order they fade in with the waves.
const FIGHT_STEMS := ["base", "lead", "extra", "gag"]
## Extra fight stem, not part of the wave layers / full mix: faded in by player heat (>= 70 %).
const HEAT_STEM := "heat"
const CHILI_STEM := "chili"
const WATER_STEM := "water"
const RHYTHM_GAIN := 1.15  # chili/water stems stay under the lead, no bass
const ENDLESS_STAGES := 6
## Wasabi whale boss key per phase (semitones over D); same phase count as BOSS_PHASES.
const WHALE_TRANSPOSE := [0, 0, 1, 3]
## Japanese "in" (miyako-bushi) scale: 1 b2 4 5 b6
const IN_SCALE := [0, 1, 5, 7, 8]
## Steps per beat per music track (title STEP = 8th, all others = 16th) – used by Sfx beat clock.
const STEPS_PER_BEAT := {"title": 2, "stats_loop": 2}
const HEAT_GAIN := 1.8   # heat stem level vs the other stems (~ lead stem loudness)


## All variant keys of non-hiccup sounds, grouped: {"shot": ["shot_v0", ...], ...}
static func sfx_keys() -> Dictionary:
	var d := {}
	for n in NAMES:
		if n == "hicks":
			continue
		var arr := []
		for v in VARIANT_COUNT.get(n, SFX_VARIANTS):
			arr.append("%s_v%d" % [n, v])
		d[n] = arr
	return d


## Hiccup keys per player: [["hicks_p0_v0", ...], ...]
static func hicks_keys() -> Array:
	var out := []
	for p in HICKS_PLAYERS:
		var arr := []
		for v in HICKS_VARIANTS:
			arr.append("hicks_p%d_v%d" % [p, v])
		out.append(arr)
	return out


## Pickle-mode hiccup keys per player: [["hicks_pickle_p0_v0", ...], ...]
static func hicks_pickle_keys() -> Array:
	var out := []
	for p in HICKS_PLAYERS:
		var arr := []
		for v in PICKLE_VARIANTS:
			arr.append("hicks_pickle_p%d_v%d" % [p, v])
		out.append(arr)
	return out


## Generate the float buffer for a variant key (e.g. "boss_v2", "hicks_p1_v4").
func make(key: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	if key.begins_with("hicks_pickle_p"):
		var pp := key.split("_")   # hicks, pickle, pN, vM
		var h := _gen_hicks_pickle(rng, int(pp[2].substr(1)), int(pp[3].substr(1)))
		return Synth.fade_tail(Synth.loudness(Synth.fade_head(h, 0.0005), LOUDNESS_DB.voice, PEAK_CEILING), 0.005)
	if key.begins_with("hicks_p"):
		var parts := key.split("_")   # hicks, pN, vM
		var p := int(parts[1].substr(1))
		var v := int(parts[2].substr(1))
		var h := _gen_hicks(rng, HICKS_PITCH[p % HICKS_PITCH.size()], p, v)
		return Synth.fade_tail(Synth.loudness(Synth.fade_head(h, 0.0005), LOUDNESS_DB.voice, PEAK_CEILING), 0.005)
	var cut := key.rfind("_v")
	var sname := key.substr(0, cut)
	var vv := int(key.substr(cut + 2))
	if not has_method("_gen_" + sname):
		push_warning("SfxGen: no generator for '%s'" % key)
		return Synth.buf(0.05)
	var b: PackedFloat32Array = call("_gen_" + sname, rng, vv)
	Synth.normalize(b)
	Synth.fade_head(b)
	Synth.loudness(b, LOUDNESS_DB[CATEGORY.get(sname, "impact")], PEAK_CEILING)
	return Synth.fade_tail(b)


func make_wav(key: String) -> AudioStreamWAV:
	return Synth.to_wav(make(key))


## Music loop as looping AudioStreamWAV (call from main thread).
func make_music_wav(track: String = "title") -> AudioStreamWAV:
	return Synth.pcm_to_wav(render_music_pcm(track), true)


# ---------------------------------------------------------------- generators

## Hiccup: glottal click, voiced "ick/hup" with formants and upward pitch glide,
## abrupt glottal stop, tiny "k" click. Sometimes a double "hic-hic".
func _gen_hicks(rng: RandomNumberGenerator, mul: float, player: int, variant: int) -> PackedFloat32Array:
	var vc: Dictionary = PLAYER_VOICES[player % PLAYER_VOICES.size()]
	var dr: Array = vc.dur
	var style := variant % 7
	# Distinct transients per variant (voice colour stays in PLAYER_VOICES):
	# 0 short click, 1 soft/long vowel, 2 sharp "ck", 3 scoop, 4 wide double, 5 breathy late k, 6 tight grace-note
	var dur_mul: float = [1.0, 1.18, 0.82, 1.08, 1.0, 1.12, 0.88][style]
	var dur: float = rng.randf_range(float(dr[0]), float(dr[1])) * dur_mul
	var double := style == 4 or style == 6
	var total: float = dur * (2.15 if style == 4 else (1.45 if style == 6 else 1.0)) + 0.05
	var out := Synth.buf(total)
	var one := _hicks_once(rng, mul, player, dur, style)
	Synth.mix_into(out, one, 0)
	if double:
		var gap: float = 0.028 if style == 6 else float(vc.double_gap) * dur
		var two := _hicks_once(rng, mul * float(vc.double_pitch) * (1.06 if style == 6 else 1.0), player, dur * (0.55 if style == 6 else 0.8), style)
		Synth.mix_into(out, two, int(gap * Synth.RATE), 0.72 if style == 6 else 0.8)
	return Synth.fade_tail(Synth.normalize(out, 0.92), 0.005)


## One hiccup in player `player`'s voice (see PLAYER_VOICES); `mul` = pitch multiplier.
## `style` 0..6 shapes the transient (onset click, glide, stop, consonant) without changing the voice.
func _hicks_once(rng: RandomNumberGenerator, mul: float, player: int, dur: float, style: int = 0) -> PackedFloat32Array:
	var R := Synth.RATE
	var vc: Dictionary = PLAYER_VOICES[player % PLAYER_VOICES.size()]
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0: float = rng.randf_range(vc.f0[0], vc.f0[1]) * mul
	var glide: float = rng.randf_range(vc.glide[0], vc.glide[1])     # how far the pitch shoots up
	var vib_rate: float = rng.randf_range(vc.vib_rate[0], vc.vib_rate[1])
	var vib_depth: float = rng.randf_range(vc.vib[0], vc.vib[1])
	var stop_at: float = rng.randf_range(vc.stop[0], vc.stop[1])     # glottal stop position
	var duty: float = rng.randf_range(vc.duty[0], vc.duty[1])
	var saw: float = vc.saw
	var rasp: float = vc.rasp
	var sub: float = vc.sub
	var attack: float = vc.attack
	var decay: float = vc.decay
	var cut: float = vc.click_cut
	var klen: float = vc.click_len
	# style-shaped transients (click / glide / stop / breath) – pitch/formants stay with the voice
	var click_g := 1.0
	var onset := 0.7
	var breath := 0.0
	if style == 1:
		attack *= 1.8
		click_g = 0.45
		onset = 0.35
		glide *= 0.75
	elif style == 2:
		attack *= 0.55
		click_g = 1.45
		onset = 1.0
		stop_at = minf(stop_at, 0.72)
		cut = minf(cut + 0.15, 0.95)
	elif style == 3:
		glide = minf(glide * 1.35, 1.25)
		attack *= 1.15
		click_g = 0.8
	elif style == 5:
		breath = 0.22
		click_g = 0.7
		stop_at = clampf(stop_at + 0.08, 0.55, 0.88)
		klen *= 1.25
	elif style == 6:
		attack *= 0.7
		click_g = 1.2
		onset = 0.9
	var ph := 0.0
	var sub_v := PackedFloat32Array()
	sub_v.resize(n)
	var odd := false
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f := f0 * (1.0 + glide * pow(k, 0.55)) * (1.0 + vib_depth * sin(TAU * vib_rate * t))
		var prev_ph := ph
		ph = fmod(ph + f / R, 1.0)
		var s := Synth.osc(3, ph, 0.5, f / R) * saw + (Synth.osc(1, ph, duty, f / R) - (2.0 * duty - 1.0)) * (1.0 - saw)   # DC-free pulse
		if rasp > 0.0:
			# scratchy: period-doubling (every other cycle quieter) + breath noise
			if ph < prev_ph:
				odd = not odd
			s *= 1.0 - rasp * (0.6 if odd else 0.0)
			s += rng.randf_range(-1.0, 1.0) * rasp * 0.35
		var e := minf(t / attack, 1.0)
		if k > stop_at:
			e *= maxf(0.0, 1.0 - (k - stop_at) / 0.04 * dur)  # abrupt choke
			e *= maxf(0.0, 1.0 - (t - stop_at * dur) / 0.006)
		else:
			e *= 1.0 - decay * k
		src[i] = s * e + (rng.randf_range(-1.0, 1.0) * breath * e * 0.45 if breath > 0.0 else 0.0)
		sub_v[i] = sin(TAU * ph * 0.5) * e if sub > 0.0 else 0.0
	var vowels: Array = vc.vowels
	var vw: Array = vowels[rng.randi() % vowels.size()]
	var f1: float = vw[0] * rng.randf_range(0.9, 1.12) * sqrt(mul)
	var f2: float = vw[1] * rng.randf_range(0.9, 1.1) * sqrt(mul)
	var a := Synth.resonate(src, f1, f1 * float(vc.f1_glide), 90.0)
	var b := Synth.resonate(src, f2, f2 * 1.15, 160.0)
	var nas := Synth.resonate(src, 260.0, 280.0, 60.0) if float(vc.nasal) > 0.0 else PackedFloat32Array()
	var out := PackedFloat32Array()
	out.resize(n + int(0.03 * R))
	for i in n:
		out[i] = a[i] * (1.0 - 0.5 * float(vc.nasal)) + b[i] * 0.7 * float(vc.f2_gain) + src[i] * 0.04
		if nas.size() > 0:
			out[i] += nas[i] * float(vc.nasal) * 0.8
		out[i] += sub_v[i] * sub * 0.03
	# normalise voiced part before adding clicks so click level is predictable
	Synth.normalize(out, 0.8)
	# glottal onset click (style: soft vs sharp transient)
	for i in int(0.004 * R):
		out[i] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / (0.0012 * R)) * 0.7 * onset
	out[0] += 0.6 * onset
	# consonant click right after the stop: "c"/"p"/"k" (brightness + length per voice)
	var kpos := int(stop_at * dur * R + 0.004 * R)
	var lp := 0.0
	for i in int(klen * 4.0 * R):
		if kpos + i < out.size():
			var w := rng.randf_range(-1.0, 1.0)
			lp += (w - lp) * cut
			var x := (w - lp) if cut > 0.2 else lp * 3.0
			out[kpos + i] += x * exp(-float(i) / (klen * R)) * float(vc.click) * click_g
	return out


func _gen_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	# 7 transients so 4P dauerfeuer doesn't turn into a machine gun. Same ~0.14 s / impact loudness.
	# 0 tight click+sweep, 1 airy puff, 2 woody thump, 3 bright spit, 4 double-tick, 5 wet pop, 6 thin zip
	var style := v % 7
	var b := Synth.buf(0.15)
	match style:
		0:
			Synth.mix_into(b, Synth.sweep(0.13, rng.randf_range(1200.0, 1550.0), rng.randf_range(200.0, 300.0), 1, 0.0015, 0.045, 0.45), 0, 1.0)
			Synth.mix_into(b, Synth.noise(0.028, 0.0006, 0.008, 0.85, rng), 0, 0.55)
			b[0] += 0.55
		1:
			Synth.mix_into(b, Synth.noise(0.07, 0.002, 0.028, 0.7, rng), 0, 0.85)
			Synth.mix_into(b, Synth.sweep(0.11, rng.randf_range(900.0, 1200.0), rng.randf_range(160.0, 240.0), 2, 0.003, 0.055, 0.3), 0, 0.45)
		2:
			Synth.mix_into(b, Synth.sweep(0.12, rng.randf_range(280.0, 360.0), rng.randf_range(90.0, 140.0), 0, 0.001, 0.05), 0, 0.9)
			Synth.mix_into(b, Synth.noise(0.035, 0.0008, 0.012, 0.45, rng), 0, 0.4)
			b[0] += 0.35
		3:
			Synth.mix_into(b, Synth.sweep(0.10, rng.randf_range(1700.0, 2200.0), rng.randf_range(400.0, 600.0), 1, 0.001, 0.03, 0.2), 0, 1.0)
			Synth.mix_into(b, Synth.noise(0.022, 0.0004, 0.006, 0.95, rng), 0, 0.65)
			b[0] += 0.7
		4:
			Synth.mix_into(b, Synth.sweep(0.06, rng.randf_range(1300.0, 1600.0), rng.randf_range(280.0, 400.0), 1, 0.001, 0.02, 0.35), 0, 0.85)
			Synth.mix_into(b, Synth.noise(0.018, 0.0005, 0.006, 0.8, rng), 0, 0.5)
			var t2 := int(0.028 * Synth.RATE)
			Synth.mix_into(b, Synth.sweep(0.07, rng.randf_range(1100.0, 1400.0), rng.randf_range(220.0, 320.0), 1, 0.001, 0.025, 0.3), t2, 0.7)
			Synth.mix_into(b, Synth.noise(0.016, 0.0005, 0.005, 0.8, rng), t2, 0.4)
			b[0] += 0.45
			if t2 < b.size():
				b[t2] += 0.4
		5:
			Synth.mix_into(b, Synth.sweep(0.13, rng.randf_range(700.0, 900.0), rng.randf_range(140.0, 200.0), 0, 0.0015, 0.05), 0, 0.7)
			var pop := Synth.resonate(Synth.noise(0.05, 0.0005, 0.015, 0.6, rng), 900.0, 500.0, 200.0)
			Synth.mix_into(b, pop, 0, 0.7)
			b[0] += 0.5
		6:
			Synth.mix_into(b, Synth.sweep(0.11, rng.randf_range(2000.0, 2600.0), rng.randf_range(600.0, 900.0), 3, 0.0008, 0.035, 0.15), 0, 0.85)
			Synth.mix_into(b, Synth.noise(0.016, 0.0003, 0.005, 1.0, rng), 0, 0.35)
	return b


func _gen_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.noise(0.13, 0.001, 0.035, rng.randf_range(0.3, 0.6), rng)
	Synth.mix_into(b, Synth.sweep(0.12, rng.randf_range(220.0, 300.0), 60.0, 0, 0.001, 0.04), 0, 0.9)
	return b


## Chili: sizzle + crackles + rising "whee" whistle.
func _gen_chili(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var dur := 0.5
	var b := Synth.noise(dur, 0.02, 0.25, 0.9, rng)
	for i in b.size():
		b[i] *= 0.35
	for c in 14:
		var at := rng.randi_range(0, b.size() - 400)
		for j in 120:
			b[at + j] += rng.randf_range(-1.0, 1.0) * exp(-j / 25.0) * 0.8
	Synth.mix_into(b, Synth.sweep(0.35, rng.randf_range(500.0, 700.0), rng.randf_range(1500.0, 2100.0), 2, 0.02, 0.2), int(0.05 * Synth.RATE), 0.6)
	return b


## Water: a few bubbly bloops (sine with fast upward glide) + gulp.
func _gen_water(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.42)
	var at := 0
	for k in rng.randi_range(3, 4):
		var f := rng.randf_range(350.0, 700.0)
		var bub := Synth.sweep(rng.randf_range(0.06, 0.1), f, f * rng.randf_range(1.8, 2.6), 0, 0.003, 0.035)
		Synth.mix_into(b, bub, at, rng.randf_range(0.6, 1.0))
		at += int(rng.randf_range(0.06, 0.1) * Synth.RATE)
	return b


## Burp: low buzzy voiced sound with jittery pitch, formant, and wobble.
func _gen_burp(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.45, 0.7)
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(70.0, 100.0)
	var ph := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.02
		var f := f0 * (1.0 + 0.25 * sin(PI * k) - 0.3 * k) * (1.0 + jit * 0.25)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.03, 1.0) * (1.0 - k) * (0.75 + 0.25 * sin(TAU * 11.0 * t))
		src[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.7 + Synth.osc(1, ph, 0.3, f / R) * 0.3) * e
	var a := Synth.resonate(src, 500.0, 350.0, 120.0)
	var c := Synth.resonate(src, 1100.0, 800.0, 200.0)
	for i in n:
		src[i] = a[i] + c[i] * 0.5 + src[i] * 0.05
	return src


func _gen_explode(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.noise(1.0, 0.003, 0.28, rng.randf_range(0.08, 0.15), rng)
	Synth.mix_into(b, Synth.noise(0.25, 0.001, 0.06, 0.7, rng), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.6, rng.randf_range(110.0, 150.0), 30.0, 0, 0.002, 0.2), 0, 1.2)
	return b


## Enemy death: comic descending "wah-wah-waaah" square arpeggio.
func _gen_enemy_die(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.42)
	var base := rng.randf_range(600.0, 900.0)
	var steps := [1.0, 0.84, 0.67, 0.5]
	for i in steps.size():
		var f: float = base * steps[i]
		var seg := Synth.sweep(0.1 if i < 3 else 0.15, f, f * 0.9, 1, 0.002, 0.06, 0.25)
		Synth.mix_into(b, seg, int(i * 0.075 * Synth.RATE), 0.8)
	Synth.mix_into(b, Synth.noise(0.05, 0.001, 0.015, 0.6, rng), 0, 0.4)
	return b


## Boss: big detuned growl/roar with pitch drop + noise.
func _gen_boss(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.3
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var f0 := rng.randf_range(65.0, 90.0)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f := f0 * (1.4 - 0.7 * k) * (1.0 + 0.04 * sin(TAU * 7.0 * t))
		p1 = fmod(p1 + f / R, 1.0)
		p2 = fmod(p2 + f * 1.013 / R, 1.0)
		p3 = fmod(p3 + f * 0.497 / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.2
		var e := minf(t / 0.08, 1.0) * pow(1.0 - k, 1.5)
		b[i] = (Synth.osc(3, p1, 0.5, f / R) + Synth.osc(3, p2, 0.5, f * 1.013 / R) + Synth.osc(1, p3, 0.5, f * 0.497 / R) * 0.8 + lp * 0.8) * e
	return Synth.resonate(b, 700.0, 400.0, 300.0)


## Pups-Igel fart: buzzy flapping low tone + turbulence. v0 short "pfft", v1 long "prrrt", v2 squeaky "pweee".
func _gen_igel_fart(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur: float = [0.28, 0.75, 0.55][v % 3] * rng.randf_range(0.9, 1.15)
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var f0 := rng.randf_range(70.0, 110.0) * (1.6 if v == 2 else 1.0)
	var f_end: float = f0 * [0.8, 1.15, 2.6][v % 3]
	var flap0 := rng.randf_range(28.0, 45.0)
	var ph := 0.0
	var fph := 0.0
	var lp := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.05
		var f := lerpf(f0, f_end, k * k) * (1.0 + jit * 0.3)
		ph = fmod(ph + f / R, 1.0)
		fph = fmod(fph + flap0 * (1.0 - 0.4 * k) / R, 1.0)
		var flap := 0.55 + 0.45 * Synth.osc(1, fph, 0.6, flap0 * (1.0 - 0.4 * k) / R)          # lip flapping
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.015, 1.0) * (1.0 - pow(k, 3.0))
		b[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.6 + Synth.osc(1, ph, 0.2, f / R) * 0.3 + lp * 0.5) * flap * e
	var f1 := Synth.resonate(b, 400.0, 300.0 if v != 2 else 900.0, 150.0)
	for i in n:
		b[i] = f1[i] + b[i] * 0.15
	# little "pt" at the start
	for i in int(0.006 * R):
		b[i] += rng.randf_range(-1.0, 1.0) * exp(-float(i) / (0.0015 * R)) * 0.5
	return b


## Igel roll: short wooden double-clack, repeatable.
func _gen_igel_roll(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.09)
	for c in 2:
		var click := Synth.noise(0.03, 0.0005, 0.004, 0.9, rng)
		var f := rng.randf_range(1100.0, 2200.0)
		var res := Synth.resonate(click, f, f * 0.95, 220.0)
		Synth.mix_into(b, res, int((c * rng.randf_range(0.035, 0.05)) * Synth.RATE), 1.0 - 0.3 * c)
	return b


## Gähn-Frosch yawn: low voiced "haaaoouuh" with opening/closing formants + breath.
func _gen_frog_yawn(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.9, 1.3)
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(85.0, 130.0)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f := f0 * (1.0 + 0.5 * sin(PI * minf(k * 1.3, 1.0))) * (1.0 + 0.015 * sin(TAU * 5.0 * t))
		ph = fmod(ph + f / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.4
		var e := minf(t / 0.12, 1.0) * minf((1.0 - k) / 0.25, 1.0)
		src[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.7 + lp * (0.25 + 0.4 * k)) * e
	# formants: F1 opens (300->850) then closes, done in two halves
	var half := n / 2
	var a := Synth.resonate(src.slice(0, half), 320.0, 850.0, 110.0)
	var c := Synth.resonate(src.slice(half), 850.0, 380.0, 110.0)
	a.append_array(c)
	var f2 := Synth.resonate(src, 900.0, 1250.0, 180.0)
	for i in n:
		src[i] = a[i] + f2[i] * 0.5 + src[i] * 0.03
	return src


## Gähn-Frosch suck: slurpy noise with rising resonance and gurgle, ends with a pop.
func _gen_frog_suck(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.4, 0.6)
	var b := Synth.noise(dur, 0.05, dur, 0.8, rng)
	var gurgle := rng.randf_range(14.0, 26.0)
	for i in b.size():
		var t := float(i) / R
		b[i] *= 0.6 + 0.4 * sin(TAU * gurgle * t) * sin(TAU * 3.0 * t)
	var r := Synth.resonate(b, rng.randf_range(250.0, 400.0), rng.randf_range(1400.0, 2000.0), 90.0)
	var out := Synth.buf(dur + 0.08)
	Synth.mix_into(out, Synth.normalize(r, 0.8), 0)
	Synth.mix_into(out, Synth.sweep(0.05, 300.0, 1200.0, 0, 0.001, 0.015), int(dur * R), 0.9)
	return out


## Gähn-Frosch snap: sharp click + fast tongue "thwip" down + jaw clack.
func _gen_frog_snap(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.18)
	Synth.mix_into(b, Synth.sweep(0.08, rng.randf_range(1400.0, 2000.0), 200.0, 0, 0.001, 0.03), 0, 0.8)
	var thw := Synth.resonate(Synth.noise(0.08, 0.001, 0.03, 1.0, rng), 3000.0, 600.0, 400.0)
	Synth.mix_into(b, Synth.normalize(thw, 0.6), 0)
	var clack := Synth.resonate(Synth.noise(0.04, 0.0005, 0.006, 1.0, rng), 900.0, 850.0, 150.0)
	Synth.mix_into(b, Synth.normalize(clack, 0.9), int(0.07 * Synth.RATE))
	return b


## Combo ping: bell-ish two-note blip; variant v = combo level-1 (pentatonic, rising).
func _gen_combo(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var degrees := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
	var base: float = 76.0 + degrees[mini(v, degrees.size() - 1)]
	var b := Synth.buf(0.35)
	var n1 := Synth.sweep(0.25, Synth.midi_hz(base), Synth.midi_hz(base), 0, 0.001, 0.08)
	var n1s := Synth.sweep(0.12, Synth.midi_hz(base), Synth.midi_hz(base), 1, 0.001, 0.03, 0.25)
	Synth.mix_into(b, n1, 0, 0.8)
	Synth.mix_into(b, n1s, 0, 0.25)
	var n2 := Synth.sweep(0.25, Synth.midi_hz(base + 7), Synth.midi_hz(base + 7), 0, 0.001, 0.09)
	Synth.mix_into(b, n2, int(0.05 * Synth.RATE), 0.7)
	if v >= 4:   # sparkle for high combos
		Synth.mix_into(b, Synth.sweep(0.1, Synth.midi_hz(base + 12), Synth.midi_hz(base + 24), 2, 0.001, 0.04), int(0.09 * Synth.RATE), 0.3)
	return b


## Life lost: sad descending trombone "wah wah wahhh" with vibrato on the last note.
func _gen_life_lost(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var start := rng.randf_range(58.0, 62.0)
	var notes := [start, start - 1.0, start - 2.0, start - 3.0]
	var lens := [0.2, 0.2, 0.2, 0.6]
	var total := 0.0
	for l in lens:
		total += l
	var n := int(total * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	var i := 0
	for j in notes.size():
		var m := int(lens[j] * R)
		for q in m:
			if i >= n:
				break
			var t := float(q) / R
			var vib := 0.0
			if j == 3:
				vib = 0.025 * sin(TAU * 6.0 * t) * minf(t / 0.15, 1.0)
			var f := Synth.midi_hz(notes[j]) * (1.0 + vib) * (1.0 - 0.03 * float(q) / m * (1 if j == 3 else 0))
			ph = fmod(ph + f / R, 1.0)
			var e := minf(t / 0.03, 1.0) * minf(float(m - q) / (0.04 * R), 1.0)
			src[i] = Synth.osc(3, ph, 0.5, f / R) * e
			i += 1
	var a := Synth.resonate(src, 600.0, 450.0, 140.0)
	var c := Synth.resonate(src, 1100.0, 900.0, 220.0)
	for k in n:
		src[k] = a[k] + c[k] * 0.6 + src[k] * 0.04
	return src


## Boss phase stinger, variant v = phase-1 (1..2 s): timpani hits + brass-ish square chord
## stab that climbs with the phase, a cymbal swell and a cheeky hiccup at the end.
func _gen_boss_stinger(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var phase := v + 1
	var dur := 1.2 + 0.2 * phase
	var b := Synth.buf(dur)
	var root: int = 40 + BOSS_TRANSPOSE[v % 4]      # same key as the target phase
	# timpani hits (phase count)
	for h in phase:
		var t_at := int(h * 0.12 * R)
		Synth.mix_into(b, Synth.sweep(0.35, Synth.midi_hz(root), Synth.midi_hz(root - 5), 0, 0.002, 0.12), t_at, 0.9)
		Synth.mix_into(b, Synth.noise(0.06, 0.001, 0.015, 0.5, rng), t_at, 0.3)
	# chord stab (root, minor third, tritone) as detuned squares
	var stab_at := int(phase * 0.12 * R)
	var chord := [root + 12, root + 15, root + 18, root + 24]
	for ci in chord.size():
		var f := Synth.midi_hz(chord[ci])
		var len_s := dur - phase * 0.12 - 0.05
		var tone := Synth.sweep(len_s, f, f * (1.0 + 0.02 * phase), 1, 0.01, 0.35 + 0.1 * phase, 0.3)
		var tone2 := Synth.sweep(len_s, f * 1.006, f * 1.006 * (1.0 + 0.02 * phase), 1, 0.01, 0.35 + 0.1 * phase, 0.45)
		Synth.mix_into(b, tone, stab_at, 0.22)
		Synth.mix_into(b, tone2, stab_at, 0.15)
	# cymbal swell into the stab
	var sw := Synth.noise(phase * 0.12 + 0.02, phase * 0.12, 0.02, 1.0, rng)
	Synth.mix_into(b, sw, 0, 0.25)
	# hiccup punchline
	Synth.mix_into(b, Synth.sweep(0.08, 450.0 + 120.0 * phase, 1300.0 + 200.0 * phase, 1, 0.002, 0.03, 0.3), int((dur - 0.15) * R), 0.5)
	return b


## Game-over jingle (~3 s, not looping): sad chromatic "wah wah wah wahhh", sinking bass,
## then a tiny embarrassed hiccup.
func _gen_game_over(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.6)
	var mel := [67, 66, 65, 64]
	var lens := [0.36, 0.36, 0.36, 1.3]
	var at := 0.0
	for i in mel.size():
		var n := int(lens[i] * R)
		var tone := PackedFloat32Array()
		tone.resize(n)
		var ph := 0.0
		for q in n:
			var t := float(q) / R
			var f := Synth.midi_hz(mel[i])
			if i == 3:
				f *= 1.0 + 0.03 * sin(TAU * 5.5 * t) * minf(t / 0.2, 1.0) - 0.04 * t / lens[i]
			else:
				f *= 1.0 - 0.05 * t / lens[i]     # each note sags ("wah")
			ph = fmod(ph + f / R, 1.0)
			var e := minf(t / 0.02, 1.0) * minf(float(n - q) / (0.05 * R), 1.0) * (0.8 + 0.2 * sin(PI * minf(t / 0.3, 1.0)))
			tone[q] = (Synth.osc(1, ph, 0.25, f / R) * 0.6 + Synth.osc(3, ph, 0.5, f / R) * 0.4) * e
		Synth.mix_into(b, tone, int(at * R), 0.5)
		var bass := Synth.sweep(lens[i] - 0.02, Synth.midi_hz(mel[i] - 24), Synth.midi_hz(mel[i] - 25), 2, 0.01, lens[i] * 0.8)
		Synth.mix_into(b, bass, int(at * R), 0.6)
		Synth.mix_into(b, Synth.sweep(0.12, 150.0, 45.0, 0, 0.001, 0.05), int(at * R), 0.5)
		at += lens[i]
	# embarrassed hiccup + smaller echo
	Synth.mix_into(b, Synth.sweep(0.08, 520.0, 1400.0, 1, 0.002, 0.03, 0.3), int((at + 0.15) * R), 0.55)
	Synth.mix_into(b, Synth.sweep(0.06, 620.0, 1600.0, 1, 0.002, 0.025, 0.3), int((at + 0.42) * R), 0.3)
	# soft A-minor pillow under the hiccups: the final E resolves into the stats loop (A minor)
	var pil := int((at - 0.1) * R)
	Synth.mix_into(b, _soft_pad([57.0, 60.0, 64.0], int(0.9 * R), 0.25, 0.5), pil, 0.22)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(76), 0.6), int((at + 0.62) * R), 0.12)
	return Synth.fade_tail(b, 0.08)


## Soft detuned sine/triangle pad (chord in MIDI notes), attack/release in seconds.
func _soft_pad(notes: Array, samples: int, att: float, rel: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var phs := []
	for i in notes.size() * 2:
		phs.append(float(i) * 0.37)
	for q in samples:
		var t := float(q) / R
		var e := minf(t / att, 1.0) * minf(float(samples - q) / (rel * R), 1.0)
		var v := 0.0
		for i in notes.size():
			var f := Synth.midi_hz(notes[i])
			for d in 2:
				var k := i * 2 + d
				phs[k] = fmod(phs[k] + f * (1.0 + (0.003 if d == 0 else -0.003)) / R, 1.0)
				v += sin(TAU * phs[k]) * 0.7 + Synth.osc(2, phs[k]) * 0.3
		b[q] = v * e / float(notes.size() * 2)
	return b


## Stats-screen tick (count-up numbers): short wood/glass blip, pitch rises at runtime.
func _gen_stats_tick(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.09)
	Synth.mix_into(b, Synth.sweep(0.05, 1760.0 + 60.0 * v, 1700.0 + 60.0 * v, 0, 0.001, 0.03), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.008, 1.0, rng), 3500.0, 3000.0, 1500.0), 0, 0.25)
	return Synth.fade_tail(b, 0.01)


## Stats done: two-note music-box "ding-ding" (v1: + sparkle and fifth, record run).
func _gen_stats_done(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(76), 0.8), 0, 0.5)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(81), 0.9), int(0.11 * R), 0.55)
	Synth.mix_into(b, _bell(Synth.midi_hz(93), 0.9, 0.35), int(0.11 * R), 0.12)
	if v == 1:
		for i in 4:
			Synth.mix_into(b, _musicbox(Synth.midi_hz([84, 88, 91, 96][i]), 0.4), int((0.22 + 0.06 * i) * R), 0.22)
	return Synth.fade_tail(b, 0.05)


## Mini-boss rage phase ("WUT!"): angry low growl rising + brass tritone stab + steam blast.
func _gen_miniboss_rage(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var f0 := 70.0 + 8.0 * v
	var growl := Synth.sweep(0.6, f0, f0 * 1.9, 1, 0.02, 0.25, 0.5)
	for q in growl.size():   # rough: amplitude flutter + soft clip
		growl[q] = tanh(growl[q] * 2.5 * (0.75 + 0.25 * sin(TAU * 31.0 * float(q) / R)))
	Synth.mix_into(b, Synth.resonate(growl, 650.0, 900.0, 260.0), 0, 0.5)   # "aaah" formant
	Synth.mix_into(b, growl, 0, 0.25)
	var root: int = 50 + int([0, 1, 3][v % 3])
	for n in [root, root + 6, root + 12]:
		Synth.mix_into(b, _tuba(Synth.midi_hz(n), int(0.32 * R)), int(0.12 * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.32, 0.28, 0.03, 1.0, rng), 900.0, 5200.0, 1800.0), 0, 0.3)   # riser
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.01, 0.35, 1.0, rng), 4200.0, 2600.0, 2200.0), int(0.32 * R), 0.22)
	Synth.mix_into(b, Synth.sweep(0.22, 120.0, 40.0, 0, 0.003, 0.12), int(0.3 * R), 0.55)   # bass hit on the peak
	return Synth.fade_tail(b, 0.05)


## Victory jingle (~2.3 s): upward arpeggio, trill, major chord, proud hiccup.
func _gen_victory(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	var arp := [60, 64, 67, 72, 76, 79]
	for i in arp.size():
		Synth.mix_into(b, _chip_note(Synth.midi_hz(arp[i]), int(0.11 * R), 1, 0.25, false), int(i * 0.09 * R), 0.45)
	var t0 := 0.6
	for i in 6:   # trill
		Synth.mix_into(b, _chip_note(Synth.midi_hz(84 if i % 2 == 0 else 86), int(0.06 * R), 1, 0.125, false), int((t0 + i * 0.06) * R), 0.35)
	var c0 := t0 + 0.4
	for n in [72, 76, 79, 84]:
		Synth.mix_into(b, Synth.sweep(1.1, Synth.midi_hz(n), Synth.midi_hz(n), 1, 0.01, 0.5, 0.5), int(c0 * R), 0.18)
	Synth.mix_into(b, Synth.sweep(1.1, Synth.midi_hz(48), Synth.midi_hz(48), 2, 0.01, 0.6), int(c0 * R), 0.6)
	Synth.mix_into(b, Synth.sweep(0.15, 160.0, 45.0, 0, 0.001, 0.06), int(c0 * R), 0.7)
	Synth.mix_into(b, Synth.sweep(0.08, 600.0, 1600.0, 1, 0.002, 0.03, 0.3), int((c0 + 1.05) * R), 0.5)
	return b


## Spuck-Lama: throat-clearing gurgle that rises ("hhrrrk"), then a wet "pfft" spit.
func _gen_llama_spit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var g_len := rng.randf_range(0.28, 0.42) + 0.05 * v
	var b := Synth.buf(g_len + 0.3)
	# gurgle: noise -> rising resonance, chopped at 18..30 Hz
	var gur := Synth.noise(g_len, 0.04, g_len, 0.7, rng)
	var rate := rng.randf_range(18.0, 30.0)
	for i in gur.size():
		var t := float(i) / R
		gur[i] *= 0.45 + 0.55 * absf(sin(PI * rate * t))
	var f0 := rng.randf_range(250.0, 380.0)
	var gr := Synth.resonate(gur, f0, f0 * rng.randf_range(2.5, 3.5), 120.0)
	Synth.mix_into(b, Synth.normalize(gr, 0.7), 0)
	# short throaty voiced "hk" at the end of the gurgle
	Synth.mix_into(b, Synth.sweep(0.06, 140.0, 260.0, 3, 0.005, 0.03), int((g_len - 0.06) * R), 0.35)
	# wet pfft: bright noise burst + lip pop + droplets
	var at := int((g_len + 0.02) * R)
	var pf := Synth.noise(0.16, 0.002, 0.045, 1.0, rng)
	var pfr := Synth.resonate(pf, rng.randf_range(2500.0, 3500.0), 1500.0, 900.0)
	Synth.mix_into(b, Synth.normalize(pfr, 0.9), at)
	Synth.mix_into(b, Synth.sweep(0.03, 900.0, 300.0, 0, 0.001, 0.01), at, 0.5)
	for d in 3:
		var df := rng.randf_range(900.0, 1800.0)
		Synth.mix_into(b, Synth.sweep(0.035, df, df * 1.8, 0, 0.001, 0.012), at + int(rng.randf_range(0.04, 0.2) * R), 0.25)
	return b


## Puddle lands: soft low thump + wet splash + a few droplets.
func _gen_puddle_splat(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	Synth.mix_into(b, Synth.sweep(0.12, rng.randf_range(120.0, 160.0), 50.0, 0, 0.002, 0.04), 0, 0.8)
	var sp := Synth.noise(0.3, 0.002, 0.08, 0.9, rng)
	var spr := Synth.resonate(sp, rng.randf_range(1800.0, 2600.0), 500.0, 700.0)
	Synth.mix_into(b, Synth.normalize(spr, 0.8), 0)
	for d in rng.randi_range(3, 5):
		var df := rng.randf_range(700.0, 1600.0)
		Synth.mix_into(b, Synth.sweep(0.04, df, df * 2.0, 0, 0.001, 0.014), int(rng.randf_range(0.06, 0.4) * R), rng.randf_range(0.2, 0.4))
	return b


## Stepping into / bubbling puddle: short squelch + 2-3 bubbles (alias: puddle_sizzle).
func _gen_puddle_step(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.28)
	var sq := Synth.noise(0.12, 0.005, 0.04, 0.8, rng)
	var sqr := Synth.resonate(sq, rng.randf_range(400.0, 600.0), rng.randf_range(1200.0, 1700.0), 150.0)
	Synth.mix_into(b, Synth.normalize(sqr, 0.8), 0)
	for d in rng.randi_range(2, 3):
		var df := rng.randf_range(400.0, 900.0)
		Synth.mix_into(b, Synth.sweep(0.05, df, df * 2.3, 0, 0.002, 0.016), int(rng.randf_range(0.05, 0.2) * R), 0.4)
	return b


## Elite spawn (~0.95 s): short menacing accent – detuned minor-b5 riser (0.4 s) into a gong
## (low boom + inharmonic metal) with a falling glitter spray. v = root/gong pitch.
func _gen_elite_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var swell_len := 0.4
	var root: float = 45.0 + [0.0, 1.0, -2.0][v % 3]
	for n in [0.0, 3.0, 6.0, 12.0]:
		var f := Synth.midi_hz(root + n)
		var tone := PackedFloat32Array()
		tone.resize(int(swell_len * R))
		var p1 := 0.0
		var p2 := 0.0
		for i in tone.size():
			var k := float(i) / tone.size()
			p1 = fmod(p1 + f * (1.0 + 0.06 * k) / R, 1.0)
			p2 = fmod(p2 + f * 1.01 * (1.0 + 0.06 * k) / R, 1.0)
			tone[i] = (Synth.osc(3, p1, 0.5, f * (1.0 + 0.06 * k) / R) + Synth.osc(3, p2, 0.5, f * 1.01 * (1.0 + 0.06 * k) / R)) * pow(k, 1.6)
		Synth.mix_into(b, tone, 0, 0.11)
	Synth.mix_into(b, Synth.resonate(Synth.noise(swell_len, swell_len, 0.01, 0.6, rng), 500.0, 3800.0, 400.0), 0, 1.6)
	var hit_at := int(swell_len * R)
	Synth.mix_into(b, Synth.sweep(0.3, 100.0, 38.0, 0, 0.002, 0.1), hit_at, 0.8)
	var g0: float = [210.0, 236.0, 187.0][v % 3]
	Synth.mix_into(b, _metal(rng, g0, 0.18), hit_at, 0.32)                 # gong body
	Synth.mix_into(b, _metal(rng, g0 * 3.1, 0.07), hit_at, 0.18)           # gong edge
	for i in 7:   # glitter: falling high pings
		var f := 4200.0 - 360.0 * i + rng.randf_range(-120.0, 120.0)
		Synth.mix_into(b, Synth.sweep(0.06, f, f * 0.98, 0, 0.001, 0.035), hit_at + int((0.03 + 0.045 * i) * R), 0.11 - 0.01 * i)
	return Synth.fade_tail(b, 0.04)


## Inharmonic metallic ring (bell/plate partials).
func _metal(_rng: RandomNumberGenerator, f0: float, decay: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(decay * 3.0)
	var ratios := [1.0, 2.76, 5.40, 8.93]
	var amps := [1.0, 0.6, 0.4, 0.25]
	for j in ratios.size():
		var f: float = f0 * ratios[j]
		var dj: float = decay / (1.0 + j * 0.7)
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * amps[j] * exp(-t / dj)
	return b


## Elite hit: armour "klong" – anvil-like inharmonic ring (clearly metallic, longer than a normal
## hit), bright tick on top, small thump underneath. v = plate pitch (3 variants).
func _gen_elite_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.32)
	var f0: float = [620.0, 760.0, 540.0][v % 3] * rng.randf_range(0.98, 1.02)
	Synth.mix_into(b, _metal(rng, f0, 0.07), 0, 0.55)
	Synth.mix_into(b, _metal(rng, f0 * 2.13, 0.035), 0, 0.3)
	Synth.mix_into(b, Synth.sweep(0.015, 6000.0, 5200.0, 0, 0.0005, 0.005), 0, 0.3)   # tick
	Synth.mix_into(b, Synth.sweep(0.08, 170.0, 70.0, 0, 0.001, 0.03), 0, 0.5)
	return Synth.fade_tail(b, 0.03)


## Gold elite tell (0.6 s, ends on the stomp): rising golden shimmer + ratcheting metal ticks.
func _gen_elite_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.58)
	var f0: float = [880.0, 932.0, 830.0][v % 3]
	var sh := Synth.sweep(0.56, f0, f0 * 2.0, 2, 0.3, 0.03)
	for q in sh.size():   # tremolo shimmer
		sh[q] *= 0.6 + 0.4 * sin(TAU * (8.0 + 14.0 * float(q) / sh.size()) * float(q) / R)
	Synth.mix_into(b, sh, 0, 0.3)
	for i in 5:
		Synth.mix_into(b, _metal(rng, f0 * (1.5 + 0.25 * i), 0.02), int(0.12 * i * R), 0.12 + 0.03 * i)
	return Synth.fade_tail(b, 0.01)


## Gold elite stomp: heavy thud + shockwave whoosh + gold ring.
func _gen_elite_stomp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.8)
	Synth.mix_into(b, Synth.sweep(0.35, 95.0 + 8.0 * v, 34.0, 0, 0.002, 0.14), 0, 0.9)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.02, 0.3, 1.0, rng), 1800.0, 300.0, 700.0), 0, 0.5)
	Synth.mix_into(b, _metal(rng, [330.0, 370.0, 294.0][v % 3], 0.16), 0, 0.22)
	Synth.mix_into(b, Synth.noise(0.05, 0.001, 0.02, 0.6, rng), 0, 0.35)
	return Synth.fade_tail(b, 0.04)


## ---- Welt-Elites (world_elite.gd, ab W6): tells end right at the action (TELL walze 0.8 / boeller 0.85 / frost 0.7 s).
## NUDELHOLZ-ELITE tell (0.78 s): wooden roll-pin wind-up – low rumble rising, wood clacks accelerating, whistle up at the end.
func _gen_elite_walze_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var k: float = [1.0, 1.06][v % 2]
	var rum := Synth.sweep(0.78, 55.0 * k, 150.0 * k, 3, 0.25, 0.4)
	Synth.mix_into(b, Synth.resonate(rum, 300.0, 700.0, 250.0), 0, 0.55)
	Synth.mix_into(b, Synth.sweep(0.78, 50.0 * k, 90.0 * k, 0, 0.3, 0.3), 0, 0.35)
	var t := 0.0
	var gap := 0.16
	while t < 0.62:
		var wb := _woodblock(gap < 0.08)
		Synth.mix_into(b, wb, int(t * R), 0.35 + 0.25 * t)
		t += gap
		gap = maxf(0.045, gap * 0.78)
	Synth.mix_into(b, Synth.sweep(0.22, 900.0 * k, 2200.0 * k, 0, 0.05, 0.12), int(0.55 * R), 0.22)
	return Synth.fade_tail(b, 0.02)


## NUDELHOLZ-ELITE charge (0.45 s sprint + hit): rolling wooden grind (18 Hz roll), rumble, crash at the end.
func _gen_elite_walze(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var gr := Synth.resonate(Synth.noise(0.47, 0.01, 0.35, 0.7, rng), 450.0 + 60.0 * v, 900.0, 500.0)
	for q in gr.size():
		gr[q] *= 0.55 + 0.45 * sin(TAU * (16.0 + 4.0 * float(q) / gr.size() + v) * float(q) / R)
	Synth.mix_into(b, gr, 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.47, 70.0 + 6.0 * v, 95.0, 3, 0.02, 0.4), 0, 0.25)
	var hit := int(0.44 * R)
	Synth.mix_into(b, Synth.sweep(0.32, 120.0 - 10.0 * v, 38.0, 0, 0.001, 0.12), hit, 0.95)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0005, 0.04, 1.0, rng), 1400.0, 700.0, 900.0), hit, 0.55)
	Synth.mix_into(b, _woodblock(true), hit, 0.4)
	return Synth.fade_tail(b, 0.05)


## BOELLER-ELITE tell (0.83 s): fuse hiss with sparks, brighter + denser towards the bang.
func _gen_elite_boeller_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var hs := Synth.noise(0.83, 0.03, 0.83, 1.0, rng)
	var n := hs.size()
	for q in n:
		var k := float(q) / n
		hs[q] *= (0.35 + 0.65 * k) * (0.8 + 0.2 * sin(TAU * 31.0 * float(q) / R))
	Synth.mix_into(b, Synth.resonate(hs, 3500.0 + 300.0 * v, 6500.0, 2500.0), 0, 0.55)
	for i in 34:
		var tk := pow(rng.randf(), 0.6) * 0.8   # sparks: more towards the end
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.008, 0.0003, 0.003, 1.0, rng), rng.randf_range(4000.0, 8000.0), 5000.0, 1500.0), int(tk * R), rng.randf_range(0.25, 0.55))
	Synth.mix_into(b, Synth.sweep(0.83, 1200.0 + 80.0 * v, 2600.0, 0, 0.4, 0.1), 0, 0.06)   # faint rising whistle
	return Synth.fade_tail(b, 0.01)


## BOELLER-ELITE bang: hard crack + chest boom (bass budget) + firecracker pops + smoke hiss tail.
func _gen_elite_boeller(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	Synth.mix_into(b, Synth.noise(0.06, 0.0002, 0.018, 1.0, rng), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.45, 130.0 + 12.0 * v, 32.0, 0, 0.001, 0.16), 0, 1.1)
	Synth.mix_into(b, Synth.noise(0.7, 0.002, 0.22, 0.12, rng), 0, 0.6)
	for i in 5 + v:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0003, 0.007, 1.0, rng), rng.randf_range(1800.0, 3500.0), 1500.0, 1200.0), int(rng.randf_range(0.12, 0.6) * R), rng.randf_range(0.25, 0.5))
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.05, 0.3, 0.8, rng), 2500.0, 1200.0, 2000.0), int(0.15 * R), 0.12)
	return Synth.fade_tail(b, 0.05)


## FROST-ELITE tell (0.68 s): ice crystals growing – ascending glass chimes accelerating + creaking ice.
func _gen_elite_frost_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	var notes := [76, 79, 83, 86, 88, 91, 95, 98]
	var t := 0.0
	var gap := 0.11
	var i := 0
	while t < 0.6 and i < notes.size():
		Synth.mix_into(b, _bell(Synth.midi_hz(notes[i] + (1 if v == 1 else 0)), 0.25, 0.08), int(t * R), 0.16 + 0.03 * i)
		t += gap
		gap = maxf(0.05, gap * 0.85)
		i += 1
	var cr := Synth.resonate(Synth.noise(0.68, 0.2, 0.3, 1.0, rng), 1800.0, 5200.0, 600.0)
	for q in cr.size():
		cr[q] *= 0.5 + 0.5 * sin(TAU * 23.0 * float(q) / R)
	Synth.mix_into(b, cr, 0, 0.3)
	Synth.mix_into(b, Synth.sweep(0.68, 2000.0 + 100.0 * v, 4200.0, 0, 0.5, 0.05), 0, 0.05)
	return Synth.fade_tail(b, 0.01)


## FROST-ELITE nova: whoosh outwards, shattering ice, low thump, glassy ring-out.
func _gen_elite_frost(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.sweep(0.35, 105.0 + 8.0 * v, 40.0, 0, 0.001, 0.13), 0, 0.85)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.005, 0.25, 1.0, rng), 4000.0, 900.0, 1500.0), 0, 0.6)
	for i in 14:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0002, 0.006, 1.0, rng), rng.randf_range(3000.0, 9000.0), 4000.0, 1200.0), int(rng.randf_range(0.0, 0.35) * R), rng.randf_range(0.2, 0.5))
	Synth.mix_into(b, _bell(Synth.midi_hz(95 + [0, 2, -2][v % 3]), 0.8, 0.35), int(0.03 * R), 0.12)
	Synth.mix_into(b, _bell(Synth.midi_hz(88 + [0, 2, -2][v % 3]), 0.8, 0.4), int(0.06 * R), 0.1)
	return Synth.fade_tail(b, 0.05)


## Kante: kurzes Wackeln - wobbling whistle (8-10 Hz vibrato) + tiny wood/boot creak, soft and short.
func _gen_edge_teeter(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	var f0: float = [1250.0, 1400.0, 1120.0][v % 3]
	var vib: float = [8.0, 9.5, 7.0][v % 3]
	var ph := 0.0
	var n := int(0.46 * R)
	for i in n:
		var t := float(i) / R
		var f := f0 * (1.0 + 0.07 * sin(TAU * vib * t)) * (1.0 - 0.12 * t)
		ph = fmod(ph + f / R, 1.0)
		var env := minf(t / 0.04, 1.0) * exp(-t / 0.22)
		b[i] += (sin(TAU * ph) + 0.15 * sin(TAU * 2.0 * ph)) * env * 0.5
	var cr := Synth.resonate(Synth.noise(0.12, 0.005, 0.06, 1.0, rng), 600.0 + 80.0 * v, 900.0, 300.0)
	for i in cr.size():
		cr[i] *= 0.6 + 0.4 * sin(TAU * 38.0 * float(i) / R)
	Synth.mix_into(b, cr, 0, 0.35)
	return Synth.fade_tail(b, 0.03)


## Absturz: falling wind whistle - resonant noise sweeping down + descending whistle, fades in.
func _gen_fall_warn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var hs := Synth.resonate(Synth.noise(0.88, 0.25, 0.6, 1.0, rng), 2600.0 + 200.0 * v, 800.0, 500.0)
	Synth.mix_into(b, hs, 0, 0.6)
	var wh := Synth.sweep(0.86, 1900.0 + 150.0 * v, 650.0, 0, 0.3, 0.5)
	Synth.mix_into(b, wh, 0, 0.18)
	return Synth.fade_tail(b, 0.06)


## Elite death: explosion + descending metallic ring + low comic "wah".
func _gen_elite_die(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	Synth.mix_into(b, Synth.noise(0.8, 0.002, 0.2, rng.randf_range(0.12, 0.2), rng), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.5, 140.0, 35.0, 0, 0.002, 0.18), 0, 1.0)
	var ring := _metal(rng, rng.randf_range(500.0, 700.0), 0.25)
	Synth.mix_into(b, ring, int(0.03 * R), 0.35)
	var base := rng.randf_range(350.0, 450.0)
	for i in 3:
		var f: float = base * [1.0, 0.8, 0.6][i]
		Synth.mix_into(b, Synth.sweep(0.14 if i < 2 else 0.3, f, f * 0.88, 1, 0.003, 0.08 if i < 2 else 0.15, 0.3), int((0.12 + i * 0.12) * R), 0.35)
	return b


## ---- UI (Build design pass a7319bd/ce97a89/de90848: warm chili/orange/gold pills, pop-in cards, bubbles).
## Sound family: round wooden marimba "pops" in C-major pentatonic + bubble blips, nothing harsh/chippy-thin.
## ui_move (= ui_nav): tiny soft marimba tick, 4 pentatonic pitches (no-repeat bag in Sfx), very short.
func _gen_ui_move(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var f := Synth.midi_hz([84, 86, 88, 91][v % 4])
	var b := Synth.buf(0.07)
	Synth.mix_into(b, _marimba(f, int(0.06 * R)), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.012, f * 2.0, f * 2.4, 0, 0.0005, 0.004), 0, 0.15)   # tiny tap
	return Synth.fade_tail(b, 0.02)


## UI confirm (ui_select / ui_confirm): bubble "pop" + marimba up a major third + fifth sparkle (card pop-in).
func _gen_ui_select(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.26)
	Synth.mix_into(b, Synth.sweep(0.04, 380.0, 900.0, 0, 0.001, 0.015), 0, 0.5)   # pop
	Synth.mix_into(b, _marimba(Synth.midi_hz(79), int(0.12 * R)), int(0.015 * R), 0.6)
	Synth.mix_into(b, _marimba(Synth.midi_hz(84), int(0.18 * R)), int(0.07 * R), 0.65)
	Synth.mix_into(b, _bell(Synth.midi_hz(103), 0.14, 0.04), int(0.07 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## UI back: soft muffled two-note marimba fall + little "pff" (card slides away).
func _gen_ui_back(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.24)
	Synth.mix_into(b, _marimba(Synth.midi_hz(81), int(0.1 * R)), 0, 0.6)
	Synth.mix_into(b, _marimba(Synth.midi_hz(74), int(0.16 * R)), int(0.06 * R), 0.55)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.005, 0.03, 0.6, rng), 1200.0, 600.0, 600.0), int(0.04 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## UI error: rounded low "nuh-uh" (two short dull marimba thuds, second lower) + a tiny hiccup at the end.
func _gen_ui_error(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	Synth.mix_into(b, _marimba(Synth.midi_hz(55), int(0.09 * R)), 0, 0.8)
	Synth.mix_into(b, _marimba(Synth.midi_hz(54), int(0.12 * R)), int(0.11 * R), 0.8)
	Synth.mix_into(b, Synth.sweep(0.04, 500.0, 1100.0, 1, 0.001, 0.015, 0.3), int(0.24 * R), 0.12)
	return Synth.fade_tail(b, 0.03)


## Spieler tritt bei (Inputs.player_joined): his own hiccup (player voice/pitch) + rising arpeggio in his key.
## v = pid.
func _gen_ui_join(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := v % PLAYER_VOICES.size()
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, 0.11), 0.55), 0)
	var root: int = 72 + [0, 4, -5, 2][p]
	var notes := [0, 4, 7, 12]
	for i in notes.size():
		Synth.mix_into(b, _marimba(Synth.midi_hz(root + notes[i]), int(0.16 * R)), int((0.13 + 0.05 * i) * R), 0.4 + 0.05 * i)
	Synth.mix_into(b, _bell(Synth.midi_hz(root + 24), 0.2, 0.06), int(0.3 * R), 0.12)
	return Synth.fade_tail(b, 0.04)


## Spieler geht (Inputs.player_left): falling arpeggio in his key + small sad hiccup. v = pid.
func _gen_ui_leave(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := v % PLAYER_VOICES.size()
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(0.5)
	var root: int = 72 + [0, 4, -5, 2][p]
	var notes := [12, 7, 4, 0]
	for i in notes.size():
		Synth.mix_into(b, _marimba(Synth.midi_hz(root + notes[i] - 5), int(0.14 * R)), int((0.05 * i) * R), 0.45)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 0.85, p, 0.09), 0.35), int(0.24 * R))
	return Synth.fade_tail(b, 0.04)


## Titel-Logo huepft (title.gd hic): tiny "hic!" blip, a different one each time (3 v), soft.
func _gen_title_hic(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.14)
	var f: float = [520.0, 600.0, 460.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.07, f, f * 2.3, 1, 0.002, 0.028, 0.3), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.sweep(0.07, f, f * 2.3, 2, 0.002, 0.03), 1400.0, 2200.0, 500.0), 0, 0.4)
	return Synth.fade_tail(b, 0.02)


## UI: pause – falling "bloop" ending in a tiny hiccup.
func _gen_ui_pause(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	Synth.mix_into(b, Synth.sweep(0.18, 900.0, 300.0, 2, 0.002, 0.08), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.05, 500.0, 1200.0, 1, 0.001, 0.02, 0.3), int(0.2 * R), 0.35)
	return b


## UI: unpause – rising "bloop".
func _gen_ui_unpause(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.22)
	Synth.mix_into(b, Synth.sweep(0.18, 300.0, 1000.0, 2, 0.002, 0.08), 0, 0.9)
	return b


## Voiced tone in player p's timbre: f_curve(k 0..1) -> Hz, vowel formants glide (f1a,f2a) -> (f1b,f2b).
func _voiced(rng: RandomNumberGenerator, p: int, dur: float, f_curve: Callable, f1a: float, f2a: float,
		f1b: float, f2b: float, vib_depth := 0.03, vib_rate := 6.0, trem := 0.0, trem_rate := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	var duty: float = (float(vc.duty[0]) + float(vc.duty[1])) * 0.5
	var saw: float = vc.saw
	var rasp: float = vc.rasp
	var odd := false
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var f: float = f_curve.call(k) * (1.0 + vib_depth * sin(TAU * vib_rate * t) * minf(t / 0.08, 1.0))
		var prev := ph
		ph = fmod(ph + f / R, 1.0)
		var x := Synth.osc(3, ph, 0.5, f / R) * saw + (Synth.osc(1, ph, duty, f / R) - (2.0 * duty - 1.0)) * (1.0 - saw)
		if rasp > 0.0:
			if ph < prev:
				odd = not odd
			x *= 1.0 - rasp * (0.5 if odd else 0.0)
			x += rng.randf_range(-1.0, 1.0) * rasp * 0.25
		var e := minf(t / 0.012, 1.0) * minf((dur - t) / 0.05, 1.0)
		if trem > 0.0:
			e *= 1.0 - trem * (0.5 + 0.5 * sin(TAU * trem_rate * t))
		src[i] = x * e
	var a := Synth.resonate(src, f1a, f1b, 90.0)
	var b := Synth.resonate(src, f2a, f2b, 170.0)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = a[i] + b[i] * 0.6 * float(vc.f2_gain) + src[i] * 0.05
	return Synth.normalize(out, 0.85)


## Emote taunt in player voice. v = 3*player + k.
##   k0 "hic-hic-HUI!": two hiccups + yodel flip (chest -> head voice), "u" -> "i"
##   k1 giggle: 6-7 fast falling "hi-hi-hi" hiccups with breathy gaps
##   k2 raspberry: tongue-out lip trill "pfrrrt" + bubbly "blubb-blubb" + cheeky hic
func _gen_emote(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 3) % PLAYER_VOICES.size()
	var k := v % 3
	var vc: Dictionary = PLAYER_VOICES[p]
	var mul: float = HICKS_PITCH[p]
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul
	var vw: Array = vc.vowels[0]
	var b := Synth.buf(1.25)
	match k:
		0:
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, 0.11), 0.6), 0)
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 1.15, p, 0.11), 0.7), int(0.16 * R))
			var lo := f0 * 1.05
			var hi := f0 * rng.randf_range(1.85, 2.05)
			var fc := func(x: float) -> float:
				if x < 0.2: return lo
				if x < 0.27: return lerpf(lo, hi, smoothstep(0.2, 0.27, x))
				return hi * (1.0 - 0.18 * maxf(0.0, x - 0.8) / 0.2)
			var hui := _voiced(rng, p, 0.6, fc, 320.0 * sqrt(mul), 800.0 * sqrt(mul), float(vw[0]) * 0.9, float(vw[1]) * 1.1, 0.035, 6.5)
			Synth.mix_into(b, hui, int(0.36 * R), 1.0)
		1:
			var at := 0.0
			var cnt := 6 + rng.randi() % 2
			for i in cnt:
				var m := mul * lerpf(1.4, 0.95, float(i) / (cnt - 1)) * rng.randf_range(0.97, 1.03)
				var h := Synth.normalize(_hicks_once(rng, m, p, rng.randf_range(0.055, 0.075)), rng.randf_range(0.55, 0.8))
				Synth.mix_into(b, h, int(at * R))
				Synth.mix_into(b, Synth.noise(0.05, 0.005, 0.03, 0.7, rng), int((at + 0.06) * R), 0.12)   # breath
				at += rng.randf_range(0.075, 0.095)
			# final squeal
			var sq := func(x: float) -> float: return f0 * 1.6 * (1.0 + 0.35 * sin(PI * x))
			Synth.mix_into(b, _voiced(rng, p, 0.22, sq, 300.0, 2600.0, 280.0, 3000.0, 0.06, 14.0), int((at + 0.02) * R), 0.7)
		2:
			var lipf := 85.0 * sqrt(mul)
			var lf := func(x: float) -> float: return lipf * (1.0 + 0.25 * sin(PI * x))
			var rr := _voiced(rng, p, 0.42, lf, 450.0, 1100.0, 380.0, 900.0, 0.08, 9.0, 0.85, 27.0)
			var spit := Synth.noise(0.42, 0.005, 0.3, 0.6, rng)
			for i in spit.size():
				spit[i] *= 0.5 + 0.5 * sin(TAU * 27.0 * float(i) / R)
			Synth.mix_into(b, rr, 0, 0.9)
			Synth.mix_into(b, spit, 0, 0.25)
			var at := int(0.47 * R)
			for i in 3:
				var f := f0 * rng.randf_range(1.2, 1.5) * (1.0 - 0.15 * i)
				Synth.mix_into(b, Synth.sweep(rng.randf_range(0.07, 0.09), f * 1.8, f, 0, 0.003, 0.04), at, 0.7)
				at += int(rng.randf_range(0.08, 0.1) * R)
			Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul * 1.25, p, 0.1), 0.7), at + int(0.03 * R))
	return b


## Whale suck one-shot (~1.6 s): roaring intake whose pitch and band rise, whirlpool swirl, gulp.
func _gen_whale_suck(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.5 + 0.15 * v
	var n := int(dur * R)
	var b := Synth.buf(dur + 0.25)
	var lp := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var ph := 0.0
	var swirl := rng.randf_range(5.0, 8.0)
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * (0.03 + 0.12 * k)
		var fc := (250.0 + 900.0 * k * k) * (1.0 + 0.25 * sin(TAU * swirl * t))
		var r := 0.98
		var y := w * 0.06 + 2.0 * r * cos(TAU * fc / R) * y1 - r * r * y2
		y2 = y1
		y1 = y
		ph = fmod(ph + (45.0 + 60.0 * k) / R, 1.0)
		var e := minf(t / 0.3, 1.0) * minf((dur - t) / 0.08, 1.0)
		b[i] = (lp * 3.0 + y * 0.8 + sin(TAU * ph) * 0.3) * e
	# gulp at the end
	Synth.mix_into(b, Synth.sweep(0.18, 220.0, 70.0, 0, 0.004, 0.07), n - int(0.04 * R), 0.8)
	return b


## Wasabi meets water: hot sizzle + bubbling, then a long sharp "Tssss".
func _gen_whale_steam(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.2 + 0.1 * v
	var b := Synth.buf(dur)
	# sharp hiss: highpassed noise, bright band ~6 kHz, slow decay
	var hiss := Synth.noise(dur - 0.05, 0.015, 0.45, 1.0, rng)
	var prev := 0.0
	for i in hiss.size():
		var x := hiss[i]
		hiss[i] = x - prev
		prev = x
	Synth.mix_into(b, hiss, 0, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(dur - 0.1, 0.02, 0.4, 1.0, rng), 5200.0 + 400.0 * v, 6800.0, 1500.0), int(0.03 * R), 0.6)
	# sizzle crackles
	for c in 22:
		var at := rng.randi_range(0, int(0.6 * R))
		for j in 90:
			if at + j < b.size():
				b[at + j] += rng.randf_range(-1.0, 1.0) * exp(-j / 18.0) * 0.5
	# bubbling
	var at2 := int(0.05 * R)
	for q in 6 + v:
		var fb := rng.randf_range(300.0, 650.0)
		Synth.mix_into(b, Synth.sweep(rng.randf_range(0.05, 0.08), fb, fb * 2.3, 0, 0.003, 0.025), at2, 0.35)
		at2 += int(rng.randf_range(0.04, 0.08) * R)
	return b


## Whale surfaces: water surge + splash, then a long whale call (glide up/down, formant, vibrato).
func _gen_whale_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.25, 0.3, 0.6, rng), 300.0, 900.0, 500.0), 0, 1.4)     # surge
	Synth.mix_into(b, Synth.noise(0.5, 0.005, 0.18, 0.9, rng), int(0.32 * R), 0.6)                           # splash
	var f0: float = rng.randf_range(150.0, 190.0) * float([1.0, 0.85, 1.15][v % 3])
	var dur := 1.6
	var src := PackedFloat32Array()
	src.resize(int(dur * R))
	var ph := 0.0
	for i in src.size():
		var t := float(i) / R
		var k := float(i) / src.size()
		var f: float = f0 * (1.0 + 0.7 * sin(PI * minf(k * 1.3, 1.0))) * (1.0 + 0.015 * sin(TAU * 5.5 * t))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.15, 1.0) * minf((dur - t) / 0.4, 1.0)
		src[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.4 + sin(TAU * ph) * 0.6) * e
	var call := Synth.resonate(src, 500.0, 800.0, 200.0)
	for i in call.size():
		call[i] = call[i] + src[i] * 0.25
	Synth.mix_into(b, Synth.normalize(call, 0.8), int(0.45 * R), 1.0)
	return b


## Blowhole fountain: pressure "pfff" burst + rising rush + droplets raining down.
func _gen_whale_spout(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.01, 0.25, 1.0, rng), 700.0, 2600.0 + 300.0 * v, 900.0), 0, 1.6)
	Synth.mix_into(b, Synth.noise(0.12, 0.001, 0.05, 0.4, rng), 0, 0.6)    # pfff onset
	for d in 26:
		var at := int(rng.randf_range(0.45, 1.5) * R)
		var fd := rng.randf_range(1200.0, 2600.0)
		Synth.mix_into(b, Synth.sweep(0.03, fd, fd * 1.5, 0, 0.001, 0.01), at, rng.randf_range(0.1, 0.25))
	return b


## Rubbery hollow thud + squelch.
func _gen_whale_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.25, 140.0 + 20.0 * v, 60.0, 0, 0.001, 0.08)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.001, 0.04, 0.6, rng), 900.0, 400.0, 300.0), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.1, 320.0, 700.0, 0, 0.004, 0.04), int(0.05 * Synth.RATE), 0.35)   # squish
	return b


## Whale defeated: long sinking moan, big splash, bubbles and a steam tail.
func _gen_whale_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.8)
	var ph := 0.0
	var dur := 1.8
	var f0: float = rng.randf_range(210.0, 250.0) * float([1.0, 0.9, 1.1][v % 3])
	var src := PackedFloat32Array()
	src.resize(int(dur * R))
	for i in src.size():
		var t := float(i) / R
		var k := float(i) / src.size()
		ph = fmod(ph + f0 * (1.0 - 0.6 * k) * (1.0 + 0.02 * sin(TAU * 4.0 * t)) / R, 1.0)
		src[i] = (sin(TAU * ph) * 0.7 + Synth.osc(3, ph, 0.5, f0 * (1.0 - 0.6 * k) * (1.0 + 0.02 * sin(TAU * 4.0 * t)) / R) * 0.3) * minf(t / 0.05, 1.0) * (1.0 - k)
	Synth.mix_into(b, Synth.resonate(src, 600.0, 350.0, 220.0), 0, 2.0)
	Synth.mix_into(b, Synth.sweep(0.6, 90.0, 30.0, 0, 0.003, 0.25), int(0.9 * R), 0.9)
	Synth.mix_into(b, Synth.noise(0.8, 0.005, 0.3, 0.9, rng), int(0.9 * R), 0.8)
	var at := int(1.1 * R)
	for q in 9:
		var fb := rng.randf_range(200.0, 500.0)
		Synth.mix_into(b, Synth.sweep(0.07, fb, fb * 2.2, 0, 0.003, 0.025), at, 0.3)
		at += int(rng.randf_range(0.05, 0.12) * R)
	var hiss := Synth.noise(1.0, 0.1, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5000.0, 6000.0, 1800.0), int(1.6 * R), 0.4)
	return b


## Whale dives: heavy plunge splash, sinking gurgle (falling pitch) and receding bubbles.
func _gen_whale_dive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	Synth.mix_into(b, Synth.noise(0.45, 0.004, 0.16, 0.9, rng), 0, 0.9)                                     # splash
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.03, 0.35, 0.7, rng), 900.0, 180.0, 300.0), int(0.06 * R), 1.6)   # whoosh down
	Synth.mix_into(b, Synth.sweep(0.6, 160.0 + 15.0 * v, 45.0, 0, 0.01, 0.25), int(0.05 * R), 0.7)           # displacement
	var at := int(0.35 * R)
	for q in 10:
		var fb := rng.randf_range(260.0, 520.0) * (1.0 - 0.05 * q)
		Synth.mix_into(b, Synth.sweep(0.07, fb, fb * 2.0, 0, 0.003, 0.025), at, 0.35 * (1.0 - 0.08 * q))
		at += int(rng.randf_range(0.06, 0.12) * R)
	return b


## Whale crashes down/out of the floor: massive boom, water slam, tiles rattling, spray.
func _gen_whale_crash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.8)
	Synth.mix_into(b, Synth.sweep(0.9, 85.0 + 8.0 * v, 28.0, 0, 0.002, 0.35), 0, 1.0)                       # sub boom
	Synth.mix_into(b, _taiko(rng, 0.8), 0, 0.8)
	Synth.mix_into(b, Synth.noise(0.7, 0.002, 0.22, 0.85, rng), 0, 0.9)                                      # slam
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.0, 0.05, 0.35, 1.0, rng), 2200.0, 1200.0, 900.0), int(0.08 * R), 0.9)   # spray
	for c in 14:
		var at := int(rng.randf_range(0.05, 0.8) * R)
		var f := rng.randf_range(1800.0, 3500.0)
		Synth.mix_into(b, Synth.sweep(0.04, f, f * 0.9, 0, 0.0005, 0.01), at, rng.randf_range(0.1, 0.25))  # tile rattle
	return b


## Whale boss phase stinger (v = phase-1): taiko volley + "in"-scale shakuhachi cry + gong swell.
func _gen_whale_stinger(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var phase := v + 1
	var dur := 1.3 + 0.2 * phase
	var b := Synth.buf(dur)
	var root: int = 50 + WHALE_TRANSPOSE[v % 4]
	for h in phase + 1:
		Synth.mix_into(b, _taiko(rng, 1.0 if h % 2 == 0 else 1.4), int(h * 0.11 * R), 0.9)
	var at := int((phase + 1) * 0.11 * R)
	var cry := [root + 12, root + 13, root + 17, root + 20]
	for ci in cry.size():
		var tone := _shaku(Synth.midi_hz(cry[ci] + (12 if phase >= 3 else 0)), int(0.16 * R) if ci < 3 else int((dur - 0.6 - 0.11 * phase) * R), rng)
		Synth.mix_into(b, tone, at + int(ci * 0.1 * R), 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 12), dur - 0.2, 0.9), int(0.08 * R), 0.35)   # gong-ish
	Synth.mix_into(b, Synth.noise(0.4, 0.3, 0.05, 1.0, rng), 0, 0.15)
	return b


## Chain zap: electric arc crackle + mains buzz + falling zap sweep (~0.4 s).
func _gen_chain_zap(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.38 + 0.04 * v
	var n := int(dur * R)
	var b := Synth.buf(dur + 0.05)
	var ph := 0.0
	var gate := 1.0
	var prev := 0.0
	var fb := rng.randf_range(90.0, 130.0)
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		if i % 90 == 0:
			gate = 1.0 if rng.randf() < 0.65 - 0.4 * k else 0.15
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		ph = fmod(ph + fb / R, 1.0)
		var buzz := Synth.osc(1, ph, 0.12, fb / R) * 0.5
		var e := minf(t / 0.002, 1.0) * (1.0 - k) * (1.0 - k)
		b[i] = (hp * 0.9 * gate + buzz * (0.6 + 0.4 * gate)) * e
	Synth.mix_into(b, Synth.sweep(0.14, 3400.0 + 300.0 * v, 700.0, 1, 0.001, 0.05, 0.3), 0, 0.35)
	for c in 6:   # sparks
		var at := int(rng.randf_range(0.0, dur * 0.8) * R)
		Synth.mix_into(b, Synth.noise(0.008, 0.0002, 0.002, 1.0, rng), at, 0.8)
	return b


## Chain chord in C, tones sung by the 4 hiccup voices (P1..P4 timbres), quick hic-arpeggio then held.
## v = length-2: 0 = C+G (fifth), 1 = C-E-G, 2 = Cmaj9 (C-E-G-B-D) + glitter arp. Pitch-shifted at runtime.
func _gen_chain_chord(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var chords := [[60, 67, 72], [60, 64, 67, 72], [60, 64, 67, 71, 74]]
	var notes: Array = chords[clampi(v, 0, 2)]
	var dur: float = [0.9, 1.2, 1.8][clampi(v, 0, 2)]
	var b := Synth.buf(dur + 0.1)
	for i in notes.size():
		var p := i % PLAYER_VOICES.size()
		var vw: Array = PLAYER_VOICES[p].vowels[0]
		var f := Synth.midi_hz(notes[i])
		var at := i * 0.055
		var len_s: float = dur - at
		var fc := func(x: float) -> float: return f * (1.0 + 0.04 * exp(-x * 25.0))
		var tone := _voiced(rng, p, len_s, fc, float(vw[0]) * 1.4, float(vw[1]), float(vw[0]) * 1.4, float(vw[1]) * 1.1, 0.012, 5.5)
		for q in tone.size():   # long fade
			tone[q] *= exp(-float(q) / R / (len_s * 0.6))
		Synth.mix_into(b, tone, int(at * R), 0.5)
		Synth.mix_into(b, Synth.normalize(_hicks_once(rng, f / 180.0, p, 0.07), 0.35), int(at * R))   # hic onset
		Synth.mix_into(b, _bell(f * 2.0, 0.8, 0.35), int(at * R), 0.12)
	if v >= 2:   # glitter arp
		var arp := [84, 88, 91, 95, 98, 100, 103, 107]
		for k in arp.size():
			Synth.mix_into(b, _bell(Synth.midi_hz(arp[k]), 0.35, 0.12), int((0.25 + k * 0.06) * R), 0.18)
	return b


## Revive: rising hiccup arpeggio (all four voices hand it up) over a warm pad swell, in C.
func _gen_revive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var arps := [[60, 64, 67, 72], [60, 62, 64, 67, 72], [55, 60, 64, 67, 72]]
	var arp: Array = arps[clampi(v, 0, 2)]
	var dur := 1.05
	var b := Synth.buf(dur + 0.05)
	# pad: C major (+ octave), detuned sine pairs with soft 2nd/3rd harmonics, slow swell
	var pad := [48, 55, 60, 64, 67] if v != 2 else [48, 52, 55, 60, 67]
	var n := int(dur * R)
	var padb := PackedFloat32Array()
	padb.resize(n)
	for m in pad:
		var f := Synth.midi_hz(m)
		for det in [0.997, 1.003]:
			var ph := rng.randf() * TAU
			var w: float = TAU * f * float(det) / R
			for i in n:
				var x: float = ph + w * i
				padb[i] += (sin(x) + 0.25 * sin(2.0 * x) + 0.08 * sin(3.0 * x)) * 0.1
	for i in n:
		var t := float(i) / R
		var env := smoothstep(0.0, 0.55, t) * clampf((dur - t) / 0.35, 0.0, 1.0)
		padb[i] *= env * (0.8 + 0.2 * sin(TAU * 4.5 * t))   # gentle shimmer
	Synth.mix_into(b, padb, 0, 0.55)
	# hiccup arp: each note a tiny pitched hic + bell glint, rising
	var step := 0.68 / float(arp.size())
	for k in arp.size():
		var f := Synth.midi_hz(arp[k])
		var pl := k % PLAYER_VOICES.size()
		var hic := Synth.normalize(_hicks_once(rng, f / 185.0 / float(PLAYER_VOICES[pl].pitch), pl, 0.11), 0.5)
		var at := int(k * step * R)
		Synth.mix_into(b, hic, at, 0.55 + 0.08 * k)
		Synth.mix_into(b, _bell(f * 2.0, 0.5, 0.25), at, 0.12)
	# final sparkle on the top note
	Synth.mix_into(b, _bell(Synth.midi_hz(arp[-1] + 12), 0.45, 0.3), int(0.72 * R), 0.15)
	return b


## Tutorial prompt: friendly glockenspiel "pling-pling" + a tiny echoing hic.
func _gen_tutorial_prompt(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var n1 := 79 if v == 0 else 81
	Synth.mix_into(b, _bell(Synth.midi_hz(n1), 0.6, 0.25), 0, 0.6)
	Synth.mix_into(b, _bell(Synth.midi_hz(84), 0.7, 0.3), int(0.1 * R), 0.7)
	var hic := Synth.normalize(_hicks_once(rng, 1.4, 1, 0.07), 0.3)
	for e in 3:
		Synth.mix_into(b, Synth.resonate(hic, 1800.0, 1800.0, 900.0), int((0.3 + e * 0.13) * R), 0.5 * pow(0.45, e))
	return b


## Tutorial step done: quick "check" jingle (two rising notes + sparkle).
func _gen_tutorial_done(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(76), int(0.08 * R), 1, 0.25, false), 0, 0.4)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(84), int(0.22 * R), 1, 0.25, false), int(0.08 * R), 0.45)
	Synth.mix_into(b, _bell(Synth.midi_hz(96), 0.4, 0.15), int(0.1 * R), 0.25)
	Synth.mix_into(b, _bell(Synth.midi_hz(100), 0.35, 0.12), int(0.16 * R), 0.18)
	return b


## Erhu-ish: bowed saw with portamento from `from_f`, slow-onset vibrato, nasal bandpass, bow noise.
func _erhu(freq: float, from_f: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 600)
	var src := PackedFloat32Array()
	src.resize(samples)
	var ph := 0.0
	var nz := 0.0
	var seed_v := int(freq * 10.0)
	for i in samples:
		var t := float(i) / R
		var slide := exp(-t / 0.05)
		var vib := 0.018 * minf(maxf(t - 0.12, 0.0) / 0.25, 1.0) * sin(TAU * 5.8 * t)
		var f := lerpf(freq, from_f, slide) * (1.0 + vib)
		ph = fmod(ph + f / R, 1.0)
		seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
		nz += (float(seed_v % 2001) / 1000.0 - 1.0 - nz) * 0.3
		var e := minf(t / 0.06, 1.0) * (0.85 + 0.15 * sin(TAU * 1.3 * t))
		var rel := samples - i
		if rel < 800:
			e *= float(rel) / 800.0
		src[i] = (Synth.osc(3, ph, 0.5, f / R) + nz * 0.15) * e
	var a := Synth.resonate(src, 900.0, 900.0, 300.0)
	var b := Synth.resonate(src, 2400.0, 2400.0, 600.0)
	for i in samples:
		src[i] = a[i] + b[i] * 0.5 + src[i] * 0.08
	return Synth.normalize(src, 0.8)


## Wok clang: inharmonic metal partials + scrape.
func _wok(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.buf(0.25)
	for pt in [[520.0, 1.0], [1310.0, 0.6], [2270.0, 0.35], [3450.0, 0.2]]:
		Synth.mix_into(b, Synth.sweep(0.25, pt[0], pt[0] * 0.995, 0, 0.0005, 0.06), 0, pt[1])
	Synth.mix_into(b, Synth.noise(0.05, 0.0005, 0.015, 1.0, rng), 0, 0.4)
	return b


## Grill sizzle loop: dense hot crackle + fat spits + hiss, whole-loop LFO (seamless).
func _sizzle_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.6
		out[i] += lp * 0.35 * (0.8 + 0.2 * sin(TAU * 3.0 * k))
	for c in 260:
		var at := rng.randi_range(0, n - 1)
		var cr := Synth.noise(0.006, 0.0002, 0.0015, 1.0, rng)
		Synth.mix_wrap(out, cr, at, rng.randf_range(0.2, 0.7))
	for sp in 14:
		var at := rng.randi_range(0, n - 1)
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.001, 0.015, 1.0, rng), 3000.0, 1800.0, 1500.0), at, 0.5)


## Celesta-ish: harmonic mallet partials (soft attack), upper partials die fast.
func _celesta(freq: float, dur: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var parts := [[1.0, 1.0, 1.0], [2.0, 0.35, 0.35], [3.0, 0.12, 0.2], [4.02, 0.06, 0.12]]
	for pt in parts:
		var f: float = freq * float(pt[0])
		if f > R * 0.45:
			continue
		var dec: float = dur * 0.45 * float(pt[2])
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / dec) * minf(t / 0.003, 1.0)
	return b


## Spoon on glass: short high sine ping + inharmonic partner.
func _tink(rng: RandomNumberGenerator, accent: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.12)
	var f := rng.randf_range(5200.0, 6400.0) if accent else rng.randf_range(6600.0, 8200.0)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * f * t) + 0.4 * sin(TAU * f * 1.47 * t)) * exp(-t / 0.025) * minf(t / 0.0005, 1.0)
	return b


## Waffle cone crack: dry brittle crackle burst.
func _waffle_crack(rng: RandomNumberGenerator, dur: float = 0.12) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur + 0.02)
	var n := int(dur * R)
	var c := 0
	while c < n:
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.001, 1.0, rng), c, rng.randf_range(0.3, 1.0) * (1.0 - float(c) / n))
		c += int(rng.randf_range(0.004, 0.018) * R)
	return Synth.resonate(b, 2600.0, 1900.0, 1800.0)


## Eisdiele ambience: fridge/compressor hum (kept in the bass budget: 100/120 Hz, quiet), freezer
## whir, occasional waffle-cone cracks, faint glass tinks and a soft room tone.
func _ice_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var f1 := roundf(100.0 * loop_s) / loop_s
	var f2 := roundf(120.0 * loop_s) / loop_s
	var fw := roundf(2350.0 * loop_s) / loop_s
	var cyc := roundf(0.25 * loop_s) / loop_s   # slow compressor swell, whole cycles per loop
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		var sw := 0.8 + 0.2 * sin(TAU * cyc * t)
		var hum := sin(TAU * f1 * t) * 0.03 + sin(TAU * f2 * t) * 0.02 + sin(TAU * 2.0 * f2 * t) * 0.012 + sin(TAU * 3.0 * f1 * t) * 0.006
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08   # soft room/airflow
		out[i] += hum * sw + lp * 0.05 + sin(TAU * fw * t) * 0.0015 * sw
	for k in 5:
		Synth.mix_wrap(out, _waffle_crack(rng, rng.randf_range(0.08, 0.18)), int(rng.randf_range(0.0, loop_s) * R), rng.randf_range(0.18, 0.3))
	for k in 6:
		Synth.mix_wrap(out, _tink(rng, k % 2 == 0), int(rng.randf_range(0.0, loop_s) * R), 0.04)
	for k in 2:   # freezer lid thunk, far away
		var th := Synth.sweep(0.12, 160.0, 90.0, 0, 0.002, 0.05)
		Synth.mix_wrap(out, th, int(rng.randf_range(0.0, loop_s) * R), 0.12)
	# light wind through the open parlour (breathing lowpassed noise, whole-loop LFOs)
	var wl := 0.0
	var wl2 := 0.0
	var wl3 := 0.0
	for i in n:
		var ph := float(i) / n
		var c := 0.05 + 0.05 * (0.5 + 0.5 * sin(TAU * 2.0 * ph + 0.3)) + 0.025 * (0.5 + 0.5 * sin(TAU * 5.0 * ph + 1.9))
		wl += (rng.randf_range(-1.0, 1.0) - wl) * c
		wl2 += (wl - wl2) * c
		wl3 += (wl2 - wl3) * 0.035   # highpass ~120 Hz (wind = air, not rumble)
		out[i] += (wl2 - wl3) * 0.55 * (0.6 + 0.4 * sin(TAU * 3.0 * ph + 0.9))
	for k in 3:   # glasses clinking ("prost"): two tinks a few ms apart
		var at := int(rng.randf_range(0.0, loop_s) * R)
		Synth.mix_wrap(out, _tink(rng, true), at, 0.05)
		Synth.mix_wrap(out, _tink(rng, true), at + int(rng.randf_range(0.008, 0.02) * R), 0.04)


## Ice slide loop: smooth high hiss with icy scrape grains (seamless).
func _slide_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.35
		out[i] += lp * 0.3 * (0.85 + 0.15 * sin(TAU * 4.0 * k))
	for c in 90:
		var g := Synth.resonate(Synth.noise(0.02, 0.002, 0.008, 1.0, rng), rng.randf_range(3500.0, 6000.0), rng.randf_range(3000.0, 5000.0), 900.0)
		Synth.mix_wrap(out, g, rng.randi_range(0, n - 1), rng.randf_range(0.1, 0.3))


## Scoop buddy rolling: soft wet-ish rumble with periodic "flump" of the scoop turning over.
func _roll_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.05
		lp2 += (lp - lp2) * 0.3
		out[i] += lp2 * 0.9
	var turns := int(roundf(loop_s * 3.0))
	for k in turns:
		var at := int(float(k) / turns * n)
		Synth.mix_wrap(out, Synth.sweep(0.09, 210.0, 120.0, 0, 0.004, 0.04), at, 0.25)
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.003, 0.02, 1.0, rng), 900.0, 600.0, 400.0), at, 0.2)


func _gen_ice_slide(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var dur := 0.5 + 0.15 * v
	var b := Synth.buf(dur)
	var hiss := Synth.noise(dur - 0.02, 0.03, dur * 0.5, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5200.0 - 500.0 * v, 3200.0, 2400.0), 0, 0.8)
	for c in 14:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.002, 0.008, 1.0, rng), rng.randf_range(3500.0, 6500.0), 3000.0, 900.0), rng.randi_range(0, int((dur - 0.05) * Synth.RATE)), rng.randf_range(0.2, 0.45))
	return b


func _gen_softserve_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.42)
	# squelchy squirt: bandpassed noise with a wobbling formant + a gooey low sweep
	var sq := Synth.noise(0.28, 0.01, 0.12, 1.0, rng)
	var src := PackedFloat32Array()
	src.resize(sq.size())
	for i in sq.size():
		var t := float(i) / R
		src[i] = sq[i] * (0.6 + 0.4 * sin(TAU * (28.0 + 6.0 * v) * t))
	Synth.mix_into(b, Synth.resonate(src, 700.0 + 120.0 * v, 1500.0, 350.0), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.18, 180.0 + 20.0 * v, 380.0, 3, 0.005, 0.08), 0, 0.35)
	# pop at the nozzle
	Synth.mix_into(b, Synth.sweep(0.05, 900.0 + 150.0 * v, 260.0, 0, 0.0008, 0.015), int(0.2 * R), 0.6)
	Synth.mix_into(b, Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), int(0.2 * R), 0.3)
	return b


## Soft-serve cannon charging: machine whirr rising + gloopy pressure wobble + click.
func _gen_softserve_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.7
	var b := Synth.buf(dur + 0.05)
	var ph := 0.0
	for i in int(dur * R):
		var t := float(i) / R
		var f := lerpf(90.0, 260.0 + 30.0 * v, pow(t / dur, 1.5))
		ph = fmod(ph + f / R, 1.0)
		b[i] += Synth.osc(1, ph, 0.3, f / R) * 0.25 * minf(t / 0.05, 1.0)
	var gl := Synth.noise(dur, 0.1, dur, 1.0, rng)
	for i in gl.size():
		gl[i] *= 0.5 + 0.5 * sin(TAU * (9.0 + 14.0 * float(i) / gl.size()) * float(i) / R)
	Synth.mix_into(b, Synth.resonate(gl, 600.0, 1400.0 + 100.0 * v, 300.0), 0, 0.5)
	Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 1.0, rng), int((dur - 0.02) * R), 0.4)
	return b


## Scoop buddy appears: happy gloopy "blup" + rising celesta pair.
func _gen_scoop_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.sweep(0.12, 180.0 + 20.0 * v, 520.0, 0, 0.003, 0.05), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.003, 0.03, 1.0, rng), 500.0, 900.0, 300.0), 0, 0.5)
	var nn: Array = [[79, 84], [81, 86], [76, 83]][clampi(v, 0, 2)]
	Synth.mix_into(b, _celesta(Synth.midi_hz(nn[0]), 0.3), int(0.1 * R), 0.2)
	Synth.mix_into(b, _celesta(Synth.midi_hz(nn[1]), 0.35), int(0.19 * R), 0.22)
	return b


func _gen_softserve_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.35)
	# wet splat + cold sparkle
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.001, 0.05, 1.0, rng), 500.0 + 80.0 * v, 260.0, 300.0), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.08, 320.0, 110.0, 0, 0.001, 0.03), 0, 0.45)
	for k in 3:
		Synth.mix_into(b, _tink(rng, false), int((0.04 + 0.03 * k) * R), 0.12)
	return b


func _gen_scoop_roll(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.6)
	var tmp := PackedFloat32Array()
	tmp.resize(b.size())
	_roll_bed(tmp, rng)
	for i in b.size():
		var t := float(i) / b.size()
		b[i] = tmp[i] * minf(t / 0.1, 1.0) * minf((1.0 - t) / 0.25, 1.0)
	Synth.mix_into(b, Synth.sweep(0.1, 260.0 - 30.0 * v, 140.0, 0, 0.003, 0.04), 0, 0.3)
	return b


func _gen_scoop_split(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	# gloopy tear + two small "plop"s flying apart (rising), crunchy cone bits
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.004, 0.05, 1.0, rng), 400.0, 1100.0, 300.0), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.07, 300.0 + 30.0 * v, 700.0, 0, 0.002, 0.03), int(0.07 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.07, 360.0 + 30.0 * v, 820.0, 0, 0.002, 0.03), int(0.13 * R), 0.4)
	Synth.mix_into(b, _waffle_crack(rng, 0.08), int(0.02 * R), 0.35)
	Synth.mix_into(b, _celesta(Synth.midi_hz(84 + 2 * v), 0.3), int(0.12 * R), 0.12)
	return b


func _gen_scoop_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	# big splat, melting slide-down, sad little celesta fall
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.25, 0.001, 0.08, 1.0, rng), 450.0, 200.0, 350.0), 0, 1.0)
	Synth.mix_into(b, Synth.sweep(0.12, 260.0, 80.0, 0, 0.001, 0.05), 0, 0.5)
	Synth.mix_into(b, Synth.sweep(0.45, 500.0 + 40.0 * v, 140.0, 3, 0.02, 0.25), int(0.12 * R), 0.18)
	var fall: Array = [[88, 84, 79], [86, 81, 77], [91, 86, 82]][clampi(v, 0, 2)]
	for k in 3:
		Synth.mix_into(b, _celesta(Synth.midi_hz(fall[k]), 0.35), int((0.18 + 0.11 * k) * R), 0.14)
	Synth.mix_into(b, _waffle_crack(rng, 0.14), int(0.03 * R), 0.4)
	return b


## Night market ambience: murmuring crowd (formant babble), lantern hum, distant wok sizzles and bells.
func _night_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var vowels := [[300.0, 2300.0], [400.0, 2000.0], [600.0, 1700.0], [700.0, 1200.0], [450.0, 900.0], [350.0, 700.0]]
	# crowd babble: many short random "syllables" from ~12 voices, lowpassed (distance)
	var babble := PackedFloat32Array()
	babble.resize(n)
	for v in 12:
		var f0 := rng.randf_range(100.0, 240.0)
		var at := rng.randf_range(0.0, loop_s)
		while at < loop_s * 3.0:
			var dur := rng.randf_range(0.08, 0.22)
			var vw: Array = vowels[rng.randi() % vowels.size()]
			var src := PackedFloat32Array()
			src.resize(int(dur * R))
			var ph := 0.0
			var fg := f0 * rng.randf_range(0.85, 1.2)
			for i in src.size():
				var t := float(i) / R
				ph = fmod(ph + fg * (1.0 + 0.1 * sin(PI * t / dur)) / R, 1.0)
				src[i] = Synth.osc(3, ph, 0.5, fg * (1.0 + 0.1 * sin(PI * t / dur)) / R) * sin(PI * t / dur)
			var syl := Synth.resonate(src, vw[0], vw[0] * rng.randf_range(0.9, 1.1), 120.0)
			var syl2 := Synth.resonate(src, vw[1], vw[1], 200.0)
			for i in syl.size():
				syl[i] += syl2[i] * 0.5
			Synth.mix_wrap(babble, syl, int(fmod(at, loop_s) * R), rng.randf_range(0.04, 0.09))
			at += dur + rng.randf_range(0.02, 0.4)
	var lp := 0.0
	for i in n:   # distance lowpass, wraps fine (slow filter)
		lp += (babble[i] - lp) * 0.25
		out[i] += lp * (0.85 + 0.15 * sin(TAU * 2.0 * float(i) / n))
	# lantern hum: 100 Hz buzz + faint whine (whole cycles per loop)
	var fh := roundf(100.0 * loop_s) / loop_s
	var fw := roundf(4200.0 * loop_s) / loop_s
	for i in n:
		var t := float(i) / R
		out[i] += (sin(TAU * fh * t) * 0.02 + sin(TAU * 2.0 * fh * t) * 0.01 + sin(TAU * fw * t) * 0.002)
	# distant wok sizzles + tiny bells
	for k in 6:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		var hiss := Synth.noise(rng.randf_range(0.4, 0.9), 0.02, 0.3, 1.0, rng)
		Synth.mix_wrap(out, Synth.resonate(hiss, 4200.0, 3600.0, 2000.0), at, 0.12)
	for k in 5:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		Synth.mix_wrap(out, _bell(Synth.midi_hz([84, 86, 88, 91, 93][k]), 0.8, 0.3), at, 0.05)
	for k in 3:
		Synth.mix_wrap(out, _wok(rng), int(rng.randf_range(0.0, loop_s) * R), 0.06)
	_fire_far(out, rng, 0.22)   # ferne Grillfeuer


func _gen_grill_burn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.6)
	var hiss := Synth.noise(0.55, 0.003, 0.2, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 4500.0 + 400.0 * v, 3000.0, 2500.0), 0, 1.0)
	for c in 30:
		Synth.mix_into(b, Synth.noise(0.005, 0.0002, 0.0012, 1.0, rng), rng.randi_range(0, int(0.4 * Synth.RATE)), rng.randf_range(0.3, 0.8))
	Synth.mix_into(b, Synth.sweep(0.05, 500.0, 220.0, 0, 0.001, 0.02), 0, 0.4)   # "pft"
	return b


## Wooden stall creaking (stick-slip friction pulses through wood resonances), slowly tilting.
func _gen_stall_creak(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.9 + 0.15 * v
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var next := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		var rate := lerpf(28.0, 70.0, k) * (1.0 + 0.3 * sin(TAU * 1.7 * t + v))
		if t >= next:
			next = t + 1.0 / rate * rng.randf_range(0.85, 1.15)
			src[i] = rng.randf_range(0.6, 1.0)
	var b := Synth.resonate(src, 380.0 + 40.0 * v, 520.0, 60.0)
	var c := Synth.resonate(src, 1150.0, 1350.0, 120.0)
	for i in n:
		var t := float(i) / R
		b[i] = (b[i] + c[i] * 0.5) * minf(t / 0.05, 1.0) * minf((dur - t) / 0.1, 1.0)
	return b


## Stall falls: heavy wooden thud, splinters, clattering bowls/pots, bouncing fruit.
func _gen_stall_crash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	Synth.mix_into(b, Synth.sweep(0.4, 120.0, 40.0, 0, 0.002, 0.15), 0, 1.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.001, 0.08, 1.0, rng), 300.0, 200.0, 250.0), 0, 1.2)
	for c in 9:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0003, 0.008, 1.0, rng), rng.randf_range(1500.0, 3000.0), 1200.0, 900.0), int(rng.randf_range(0.0, 0.25) * R), 0.6)
	for p in 5 + v:
		Synth.mix_into(b, _bell(rng.randf_range(700.0, 1800.0), 0.3, 0.07), int(rng.randf_range(0.15, 0.9) * R), 0.25)
	var at := 0.25
	for f in 4:
		Synth.mix_into(b, Synth.sweep(0.06, 220.0, 120.0, 0, 0.001, 0.02), int(at * R), 0.4 * (1.0 - 0.2 * f))
		at += rng.randf_range(0.1, 0.2) * (1.0 - 0.15 * f)
	return b


## Sausage throw: whoosh + wobbly floppy sausage flapping.
func _gen_grillmeister_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.45, 0.04, 0.18, 1.0, rng), 500.0, 1800.0 + 200.0 * v, 700.0)
	var n := int(0.4 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		var flap := 0.5 + 0.5 * sin(TAU * (13.0 + 3.0 * v) * t)
		ph = fmod(ph + (120.0 + 60.0 * flap) / R, 1.0)
		w[i] = Synth.osc(3, ph, 0.5, (120.0 + 60.0 * flap) / R) * flap * minf(t / 0.03, 1.0) * (1.0 - float(i) / n)
	Synth.mix_into(b, Synth.resonate(w, 500.0, 700.0, 200.0), int(0.05 * R), 1.2)
	return b


## Big grill hiss + flame whoosh (flambé).
func _gen_grillmeister_sizzle(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.03, 0.35, 1.0, rng), 300.0, 1500.0, 600.0), 0, 1.4)   # whoomph
	var hiss := Synth.noise(1.0, 0.01, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 5000.0, 4200.0 + 300.0 * v, 2500.0), int(0.05 * Synth.RATE), 0.9)
	for c in 45:
		Synth.mix_into(b, Synth.noise(0.005, 0.0002, 0.0015, 1.0, rng), rng.randi_range(0, int(0.9 * Synth.RATE)), rng.randf_range(0.3, 0.8))
	return b


## Flambé tell: igniter clicks + rising gas hiss.
func _gen_grillmeister_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	for c in 3:
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.001, 1.0, rng), int(c * 0.09 * R), 0.9)
		Synth.mix_into(b, _bell(3200.0 + 200.0 * v, 0.05, 0.01), int(c * 0.09 * R), 0.2)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.55, 0.4, 0.05, 1.0, rng), 900.0, 3200.0, 900.0), int(0.22 * R), 0.9)
	return b


## Intro jingle (~2.4 s): oompah brass fanfare (tuba + trumpets) and a big "grill gong".
func _gen_grillmeister_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.6)
	var beat := 0.2
	var root := 48 + (2 if v == 1 else 0)
	var mel := [[0, 7, 1], [1, 12, 1], [2, 16, 1], [3, 19, 2], [5, 16, 1], [6, 19, 3]]
	for m in mel:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 200, int(m[2]) > 1), int(int(m[0]) * beat * R), 0.35)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 12 + int(m[1]) - 5), int(int(m[2]) * beat * R) - 200), int(int(m[0]) * beat * R), 0.15)
	for k in 9:   # oom-pah
		var at := int(k * beat * R)
		if k % 2 == 0:
			Synth.mix_into(b, _trumpet(Synth.midi_hz(root - 12 + (7 if k % 4 == 2 else 0)), int(beat * R * 0.8)), at, 0.4)
			Synth.mix_into(b, _kick(), at, 0.4)
		else:
			Synth.mix_into(b, _snare(rng), at, 0.15)
	var g_at := int(9 * beat * R)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 12), 0.75, 0.6), g_at, 0.7)   # gong
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 5) * 1.01, 0.75, 0.5), g_at, 0.3)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.7, rng), g_at, 0.25)
	return b


## Grillmeister defeated: tongs clatter, fat flare sizzle, heavy plop.
func _gen_grillmeister_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.6)
	for c in 6:
		var at := int(rng.randf_range(0.0, 0.35) * R)
		Synth.mix_into(b, _bell(rng.randf_range(2200.0, 3800.0), 0.2, 0.05), at, 0.35)
		Synth.mix_into(b, Synth.noise(0.01, 0.0003, 0.003, 1.0, rng), at, 0.4)
	var hiss := Synth.noise(0.9, 0.01, 0.35, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 4800.0, 3800.0, 2400.0), int(0.15 * R), 0.8)
	Synth.mix_into(b, Synth.sweep(0.45, 110.0 + 10.0 * v, 38.0, 0, 0.003, 0.18), int(0.6 * R), 1.0)    # plumps
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.002, 0.07, 0.8, rng), 250.0, 150.0, 200.0), int(0.6 * R), 1.0)
	return b


func _gen_grillmeister_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.18, 170.0 + 15.0 * v, 70.0, 0, 0.001, 0.06)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.0005, 0.025, 1.0, rng), 1200.0, 700.0, 500.0), 0, 0.8)   # apron slap
	return b


## Pickle hiccup: faster, higher, shorter, with a sour squeak ("hik-iih"). Player voice.
func _gen_hicks_pickle(rng: RandomNumberGenerator, p: int, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var mul: float = HICKS_PITCH[p % HICKS_PITCH.size()] * rng.randf_range(1.28, 1.4)
	var dur: float = rng.randf_range(float(vc.dur[0]), float(vc.dur[1])) * 0.6
	var b := Synth.buf(dur + 0.16)
	Synth.mix_into(b, Synth.normalize(_hicks_once(rng, mul, p, dur, v % 6), 0.85), 0)
	# sour squeak: narrow, wobbly high glide right after the stop
	var f0 := float(vc.f0[0]) * mul * rng.randf_range(3.6, 4.2)
	var n := int(rng.randf_range(0.06, 0.09) * R)
	var sq := PackedFloat32Array()
	sq.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		ph = fmod(ph + f0 * (1.0 - 0.18 * k) * (1.0 + 0.06 * sin(TAU * 38.0 * t)) / R, 1.0)
		sq[i] = (sin(TAU * ph) + 0.3 * Synth.osc(1, ph, 0.2, f0 * (1.0 - 0.18 * k) * (1.0 + 0.06 * sin(TAU * 38.0 * t)) / R)) * minf(t / 0.004, 1.0) * (1.0 - k)
	Synth.mix_into(b, sq, int(dur * 0.85 * R), 0.32 if v % 2 == 0 else 0.22)
	return b


## Sprint loop in player p's voice: 16 quick cartoon tippy-steps + 4 pant cycles ("hah-hh") per loop.
func _sprint_bed(out: PackedFloat32Array, rng: RandomNumberGenerator, p: int) -> void:
	var R := Synth.RATE
	var n := out.size()
	var vc: Dictionary = PLAYER_VOICES[p % PLAYER_VOICES.size()]
	var mul: float = HICKS_PITCH[p % HICKS_PITCH.size()]
	for st in 16:
		var at := st * n / 16
		var f := (380.0 if st % 2 == 0 else 330.0) * rng.randf_range(0.95, 1.05)
		var tap := Synth.sweep(0.04, f, f * 0.5, 0, 0.001, 0.012)
		Synth.mix_into(tap, Synth.noise(0.012, 0.0005, 0.003, 0.6, rng), 0, 0.5)
		Synth.mix_wrap(out, tap, at, 0.55)
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul * 0.85
	var vw: Array = vc.vowels[0]
	for c in 4:
		var at := c * n / 4
		# exhale "hah": breathy voiced, falling
		var fc := func(x: float) -> float: return f0 * (1.05 - 0.15 * x)
		var hah := _voiced(rng, p, 0.17, fc, 700.0 * sqrt(mul), 1300.0 * sqrt(mul), float(vw[0]) * 1.2, float(vw[1]) * 0.8, 0.02, 7.0)
		var br := Synth.resonate(Synth.noise(0.18, 0.01, 0.07, 1.0, rng), 1300.0 * sqrt(mul), 900.0, 600.0)
		Synth.mix_wrap(out, hah, at, 0.28)
		Synth.mix_wrap(out, br, at, 0.35)
		# inhale "hh": unvoiced, higher
		var inh := Synth.resonate(Synth.noise(0.12, 0.04, 0.04, 1.0, rng), 2000.0 * sqrt(mul), 2600.0 * sqrt(mul), 900.0)
		Synth.mix_wrap(out, inh, at + n / 8, 0.3)


func _gen_sprint_start(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.32, 0.02, 0.14, 1.0, rng), 500.0 + 100.0 * v, 2400.0, 700.0)
	Synth.mix_into(b, Synth.sweep(0.18, 300.0, 900.0, 2, 0.005, 0.06), 0, 0.15)   # cartoon zip
	for st in 3:
		Synth.mix_into(b, Synth.sweep(0.035, 420.0, 200.0, 0, 0.001, 0.01), int(st * 0.05 * Synth.RATE), 0.4)
	return b


## Generic pickup: bright plop + tiny sparkle.
func _gen_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.12, 380.0 + 40.0 * v, 900.0, 0, 0.002, 0.05)
	Synth.mix_into(b, _bell(1760.0 * (1.0 + 0.06 * v), 0.25, 0.08), int(0.05 * Synth.RATE), 0.3)
	Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 0.7, rng), 0, 0.4)
	return b


## Pickle jar: lid "PLOPP" (vacuum pop), lip smack, then a sour "ääh-üüh" in player voice.
func _gen_pickle_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 2) % PLAYER_VOICES.size()
	var vc: Dictionary = PLAYER_VOICES[p]
	var mul: float = HICKS_PITCH[p]
	var b := Synth.buf(1.25)
	Synth.mix_into(b, Synth.noise(0.05, 0.002, 0.02, 0.9, rng), 0, 0.3)                    # lid twist hiss
	Synth.mix_into(b, Synth.sweep(0.09, 1100.0, 260.0, 0, 0.0008, 0.03), int(0.04 * R), 1.0)   # PLOPP
	Synth.mix_into(b, Synth.noise(0.006, 0.0002, 0.002, 1.0, rng), int(0.04 * R), 0.8)
	for sm in 2:                                                                            # smack
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.004, 1.0, rng), 1500.0, 1200.0, 500.0), int((0.2 + sm * 0.09) * R), 0.7)
	var f0: float = (float(vc.f0[0]) + float(vc.f0[1])) * 0.5 * mul * (1.1 if v % 2 == 0 else 0.95)
	var fc := func(x: float) -> float: return f0 * (1.15 - 0.35 * x + 0.06 * sin(TAU * 9.0 * x))
	var aeh := _voiced(rng, p, 0.6, fc, 620.0 * sqrt(mul), 1850.0 * sqrt(mul), 300.0 * sqrt(mul), 1700.0 * sqrt(mul), 0.04, 8.0)
	Synth.mix_into(b, aeh, int(0.38 * R), 0.9)
	return b


## Pretzel squad whistle: cheeky two-tone signal "fiu-FIET" (v: interval / contour).
func _gen_pretzel_whistle(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	var f1 := rng.randf_range(1700.0, 1900.0)
	var f2: float = f1 * float([1.335, 1.5, 1.26][v % 3])
	var notes := [[0.0, 0.13, f1 * 0.92, f1], [0.19, 0.24, f2, f2 * (0.9 if v != 1 else 1.05)]]
	for nt in notes:
		var n := int(float(nt[1]) * R)
		var ph := 0.0
		var lp := 0.0
		var tone := PackedFloat32Array()
		tone.resize(n)
		for i in n:
			var t := float(i) / R
			var k := float(i) / n
			ph = fmod(ph + lerpf(nt[2], nt[3], k) * (1.0 + 0.008 * sin(TAU * 11.0 * t)) / R, 1.0)
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
			tone[i] = (sin(TAU * ph) + lp * 0.12) * minf(t / 0.01, 1.0) * minf((float(nt[1]) - t) / 0.03, 1.0)
		Synth.mix_into(b, tone, int(float(nt[0]) * R), 0.8)
	return b


## Crunchy pretzel death: sharp cracks, crumbs trickling, salt grains tinkling.
func _gen_pretzel_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	for c in 3 + v:
		var at := int(rng.randf_range(0.0, 0.09) * R)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0003, 0.008, 1.0, rng), rng.randf_range(1800.0, 3200.0), 1500.0, 900.0), at, 1.0)
	Synth.mix_into(b, Synth.sweep(0.08, 260.0, 120.0, 0, 0.001, 0.03), 0, 0.5)                    # body knack
	for k in 40:                                                                                 # crumbs
		var t := 0.08 + pow(rng.randf(), 1.6) * 0.75
		Synth.mix_into(b, Synth.noise(0.004, 0.0002, 0.0012, 0.8, rng), int(t * R), rng.randf_range(0.15, 0.4) * (1.0 - t))
	for g in 7:                                                                                  # salt grains
		var t := rng.randf_range(0.12, 0.7)
		Synth.mix_into(b, _bell(rng.randf_range(5500.0, 8500.0), 0.12, 0.03), int(t * R), 0.12)
	return b


## Squad appears: whistle + crunchy hop-steps.
func _gen_pretzel_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.9)
	Synth.mix_into(b, _gen_pretzel_whistle(rng, (v + 1) % 3), 0, 0.8)
	for st in 4:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.01, 0.9, rng), 1400.0, 1000.0, 600.0), int((0.5 + st * 0.08) * Synth.RATE), 0.5)
	return b


func _gen_pretzel_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.06, 0.0005, 0.018, 1.0, rng), 2200.0 + 300.0 * v, 1400.0, 900.0)
	Synth.mix_into(b, Synth.sweep(0.06, 300.0, 160.0, 0, 0.001, 0.02), 0, 0.5)
	return b


## Dash: quick rising whoosh + crunchy scrape.
func _gen_pretzel_dash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.4, 0.05, 0.15, 1.0, rng), 400.0, 2200.0 + 200.0 * v, 600.0)
	for c in 6:
		Synth.mix_into(b, Synth.noise(0.01, 0.0005, 0.003, 0.8, rng), int(rng.randf_range(0.0, 0.3) * Synth.RATE), 0.3)
	return b


## Rage: angry crunchy "grrr" + upward squeal whistle.
func _gen_pretzel_rage(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	var fc := func(x: float) -> float: return 110.0 * (1.0 + 0.2 * x) * (1.0 + 0.1 * float(v))
	var gr := _voiced(rng, 3, 0.45, fc, 550.0, 1300.0, 650.0, 1500.0, 0.08, 23.0, 0.6, 31.0)
	Synth.mix_into(b, gr, 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.18, 1500.0, 2600.0, 0, 0.005, 0.07), int(0.48 * R), 0.35)
	return b


## MEGA-HICKS: hic – hic – HIIICK (rising), the last one low and fat with sub-bass,
## distortion and a short explosion/shockwave. v = 2*player + k (player voice pitch).
func _gen_mega_hicks(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var p := (v / 2) % HICKS_PITCH.size()
	var mul: float = HICKS_PITCH[p] * (1.0 + 0.05 * (v % 2))
	var b := Synth.buf(1.5)
	var h1 := Synth.normalize(_hicks_once(rng, mul, p, 0.14), 0.5)
	var h2 := Synth.normalize(_hicks_once(rng, mul * 1.22, p, 0.14), 0.62)
	Synth.mix_into(b, h1, 0)
	Synth.mix_into(b, h2, int(0.2 * R))
	var big_at := int(0.42 * R)
	var h3 := _hicks_once(rng, mul * 0.72, p, 0.34)
	Synth.normalize(h3, 1.0)
	for i in h3.size():   # distortion
		h3[i] = tanh(h3[i] * 3.0) * 0.8
	Synth.mix_into(b, h3, big_at)
	Synth.mix_into(b, Synth.sweep(0.6, 95.0, 32.0, 0, 0.004, 0.25), big_at, 1.0)            # sub-bass
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.16, 0.2, rng), big_at + int(0.05 * R), 0.8)  # boom
	var wave := Synth.noise(0.5, 0.06, 0.12, 0.6, rng)                                      # shockwave whoosh
	Synth.mix_into(b, Synth.resonate(wave, 2500.0, 300.0, 400.0), big_at + int(0.04 * R), 1.6)
	return b


## Overheat one-shot. v0/v1: steam burst + short whistle (>=70 %),
## v2/v3: kettle shriek + three alarm beeps (>=90 %).
func _gen_overheat(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	var hiss := Synth.noise(0.55, 0.01, 0.2, 1.0, rng)
	var prev := 0.0
	for i in hiss.size():   # highpass
		var x := hiss[i]
		hiss[i] = x - prev
		prev = x
	Synth.mix_into(b, hiss, 0, 0.6)
	var p := (v / 2) % PLAYER_VOICES.size()
	var vc: Dictionary = PLAYER_VOICES[p]
	var wm: float = vc.whistle   # player colour: whistle pitch + timbre
	var wave := 2 if vc.sub > 0.0 else (1 if vc.rasp > 0.0 else 0)
	if v % 2 == 0:
		Synth.mix_into(b, Synth.sweep(0.3, rng.randf_range(1600.0, 1900.0) * wm, rng.randf_range(2400.0, 2800.0) * wm, wave, 0.03, 0.15, 0.3), int(0.08 * R), 0.35 if wave == 0 else 0.25)
	else:
		var f := rng.randf_range(2300.0, 2600.0) * wm
		var wh := PackedFloat32Array()
		wh.resize(int(0.55 * R))
		for i in wh.size():
			var t := float(i) / R
			var vib: float = 0.01 + 0.02 * float(vc.vib[1]) / 0.07
			var w0 := sin(TAU * f * t * (1.0 + vib * sin(TAU * float(vc.vib_rate[0]) * 0.3 * t)))
			if wave == 1:
				w0 = signf(w0) * 0.6 + w0 * 0.4   # raspy
			wh[i] = (w0 + 0.5 * sin(TAU * f * 1.012 * t)) * minf(t / 0.05, 1.0) * minf((0.55 - t) / 0.05, 1.0)
		Synth.mix_into(b, wh, 0, 0.25)
		for k in 3:
			Synth.mix_into(b, _chip_note(1050.0, int(0.07 * R), 1, 0.5, false), int((0.05 + k * 0.15) * R), 0.35)
	return b


## Burp mole: earthy digging – scratchy claw scrapes over a dull rumble.
func _gen_mole_dig(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.55, 0.75)
	var b := Synth.buf(dur)
	var rum := Synth.noise(dur, 0.04, dur * 0.6, 0.03, rng)
	Synth.mix_into(b, rum, 0, 3.0)
	Synth.mix_into(b, Synth.sweep(dur * 0.8, rng.randf_range(60.0, 75.0), 40.0, 0, 0.03, dur * 0.4), 0, 0.6)
	var t := 0.0
	while t < dur - 0.08:
		var sc := Synth.noise(rng.randf_range(0.03, 0.06), 0.002, 0.03, rng.randf_range(0.3, 0.6), rng)
		var sc2 := Synth.resonate(sc, rng.randf_range(1800.0, 2600.0), rng.randf_range(900.0, 1400.0), 600.0)
		Synth.mix_into(b, sc2, int(t * R), rng.randf_range(0.25, 0.5))
		t += rng.randf_range(0.05, 0.11)
	for k in 4:   # pebbles
		Synth.mix_into(b, Synth.sweep(0.02, rng.randf_range(900.0, 1600.0), 600.0, 2, 0.001, 0.012), int(rng.randf_range(0.0, dur - 0.05) * R), 0.25)
	return b


## Burp mole surfacing: dirt eruption – thump, crumbling soil, pebbles.
func _gen_mole_emerge(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.sweep(0.3, rng.randf_range(95.0, 120.0), 38.0, 0, 0.002, 0.14), 0, 1.0)
	Synth.mix_into(b, Synth.noise(0.45, 0.004, 0.2, 0.1, rng), 0, 1.2)
	Synth.mix_into(b, Synth.noise(0.2, 0.001, 0.07, 0.5, rng), 0, 0.3)
	for k in 9:
		Synth.mix_into(b, Synth.sweep(0.025, rng.randf_range(800.0, 2000.0), 500.0, 2, 0.001, 0.015), int(rng.randf_range(0.05, 0.5) * R), rng.randf_range(0.1, 0.3))
	return b


## Burp mole warning: exactly WARN_S of rising belly rumble + gurgling bubbles, swelling to
## the burst and cut right before it (the burst itself is mole_burp).
const MOLE_WARN_S := 0.8
func _gen_mole_warn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int((MOLE_WARN_S - 0.015) * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := lerpf(42.0, 95.0, k * k) * (1.0 + 0.06 * v)
		ph = fmod(ph + f / R, 1.0)
		var trem := 0.65 + 0.35 * sin(TAU * lerpf(6.0, 22.0, k) * t)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.02, 0.08, k)
		b[i] = (Synth.osc(2, ph) * 0.8 + lp * 2.5) * trem * lerpf(0.25, 1.0, k * k)
	var t2 := 0.04
	while t2 < MOLE_WARN_S - 0.06:
		var k2 := t2 / MOLE_WARN_S
		var fb := rng.randf_range(180.0, 300.0) * lerpf(1.0, 1.8, k2)
		Synth.mix_into(b, Synth.sweep(0.05, fb, fb * 1.7, 0, 0.004, 0.035), int(t2 * R), lerpf(0.2, 0.55, k2))
		t2 += lerpf(0.11, 0.035, k2) * rng.randf_range(0.8, 1.2)
	return b


## Burp mole burst: huge low formant burp + sub boom + shockwave whoosh + dirt.
func _gen_mole_burp(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := rng.randf_range(0.9, 1.1)
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var f0 := rng.randf_range(48.0, 62.0)
	var ph := 0.0
	var jit := 0.0
	for i in n:
		var t := float(i) / R
		var k := float(i) / n
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.03
		var f := f0 * (1.0 + 0.35 * sin(PI * minf(k * 1.6, 1.0)) - 0.35 * k) * (1.0 + jit * 0.3)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.015, 1.0) * pow(1.0 - k, 0.7) * (0.7 + 0.3 * sin(TAU * 17.0 * t))
		src[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.75 + Synth.osc(1, ph, 0.25, f / R) * 0.25) * e
	var a := Synth.resonate(src, 420.0, 300.0, 110.0)
	var c := Synth.resonate(src, 850.0, 650.0, 160.0)
	var b := Synth.buf(dur + 0.2)
	for i in n:
		b[i] = tanh((a[i] + c[i] * 0.55 + src[i] * 0.12) * 1.8)
	Synth.mix_into(b, Synth.sweep(0.7, 85.0, 28.0, 0, 0.002, 0.3), 0, 1.3)     # sub boom
	var wh := Synth.noise(0.6, 0.03, 0.25, 0.6, rng)                            # shockwave whoosh
	Synth.mix_into(b, Synth.resonate(wh, 1800.0, 350.0, 450.0), int(0.02 * R), 1.0)
	Synth.mix_into(b, Synth.noise(0.4, 0.002, 0.15, 0.12, rng), 0, 0.9)        # dirt burst
	return b


## ---------------------------------------------------------------- announcer
## Silly chiptune formant "voice": keyframes [t, f0, F1, F2, F3, voiced, hiss, buzz] are linearly
## interpolated per sample; pulse/saw source (pitch quantised to semitones = chip feel) through three
## formant resonators + a raw-square chip layer; hiss = fricative noise (s/v), buzz = rolled "r".
func _vox(keys: Array, rng: RandomNumberGenerator, chip := 0.25, quant := true) -> PackedFloat32Array:
	var R := Synth.RATE
	var total: float = keys[keys.size() - 1][0]
	var n := int(total * R) + 1
	var src := PackedFloat32Array()
	src.resize(n)
	var chipb := PackedFloat32Array()
	chipb.resize(n)
	var hiss := PackedFloat32Array()
	hiss.resize(n)
	var f1a := PackedFloat32Array()
	f1a.resize(n)
	var f2a := PackedFloat32Array()
	f2a.resize(n)
	var f3a := PackedFloat32Array()
	f3a.resize(n)
	var ph := 0.0
	var ki := 0
	var prev := 0.0
	for i in n:
		var t := float(i) / R
		while ki < keys.size() - 2 and t > keys[ki + 1][0]:
			ki += 1
		var A: Array = keys[ki]
		var B: Array = keys[ki + 1]
		var k := clampf((t - A[0]) / maxf(B[0] - A[0], 0.0001), 0.0, 1.0)
		var f0: float = lerpf(A[1], B[1], k)
		if quant:
			f0 = Synth.midi_hz(roundf(12.0 * log(f0 / 440.0) / log(2.0) + 69.0))
		var voiced: float = lerpf(A[5], B[5], k)
		var hs: float = lerpf(A[6], B[6], k)
		var bz: float = lerpf(A[7], B[7], k)
		f0 *= 1.0 + 0.012 * sin(TAU * 5.5 * t)
		ph = fmod(ph + f0 / R, 1.0)
		var am := 1.0 - bz * (0.5 + 0.5 * sin(TAU * 28.0 * t))
		src[i] = (Synth.osc(3, ph, 0.5, f0 / R) * 0.7 + (Synth.osc(1, ph, 0.25, f0 / R) + 0.5) * 0.3) * voiced * am
		chipb[i] = (Synth.osc(1, ph, 0.5, f0 / R)) * voiced * am
		var w := rng.randf_range(-1.0, 1.0)
		hiss[i] = (w - prev) * hs
		prev = w
		f1a[i] = lerpf(A[2], B[2], k)
		f2a[i] = lerpf(A[3], B[3], k)
		f3a[i] = lerpf(A[4], B[4], k)
	var out := PackedFloat32Array()
	out.resize(n)
	var fs := [f1a, f2a, f3a]
	var bws := [80.0, 120.0, 180.0]
	var gains := [1.0, 0.8, 0.45]
	for fi in 3:
		var y1 := 0.0
		var y2 := 0.0
		var r := exp(-PI * float(bws[fi]) / R)
		var g := (1.0 - r * r) * 0.5
		var arr: PackedFloat32Array = fs[fi]
		for i in n:
			var a1 := 2.0 * r * cos(TAU * arr[i] / R)
			var y := g * src[i] + a1 * y1 - r * r * y2
			y2 = y1
			y1 = y
			out[i] += y * float(gains[fi])
	Synth.normalize(out, 0.8)
	for i in n:
		out[i] += chipb[i] * chip * 0.25 + hiss[i] * 0.35
	return out


## plosive burst ("b"/"t"/"k") at `at` seconds
func _plosive(b: PackedFloat32Array, at: float, bright: float, gain: float, rng: RandomNumberGenerator) -> void:
	Synth.mix_into(b, Synth.noise(0.02, 0.0005, 0.006, bright, rng), int(at * Synth.RATE), gain)


## WAVE! – v = wave number - 1 (0..7): key rises a semitone per wave, more layers with intensity.
func _gen_announce_wave(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var tr := float(v)
	var b := Synth.buf(1.5)
	var step := 0.07
	# snare pickup -> hit
	for k in 4:
		Synth.mix_into(b, _snare(rng), int(k * step * R), 0.2 + 0.08 * k)
	var hit := int(4 * step * R)
	Synth.mix_into(b, _kick(), hit, 0.9)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.9, rng), hit, 0.18 + 0.02 * v)   # crash
	var root := 60.0 + tr
	for iv in [0.0, 4.0, 7.0, 12.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + iv), int(0.32 * R)), hit, 0.16)
	if v >= 4:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + 24.0), int(0.32 * R)), hit, 0.1)
	# voice "WAVE!" on top of the hit
	var f := 150.0 * pow(2.0, tr / 12.0)
	var vo := _vox([
		[0.0, f, 300.0, 700.0, 2200.0, 0.0, 0.0, 0.0],
		[0.04, f, 300.0, 700.0, 2200.0, 0.9, 0.0, 0.0],
		[0.12, f * 1.12, 600.0, 1700.0, 2500.0, 1.0, 0.0, 0.0],
		[0.34, f * 1.26, 520.0, 1850.0, 2600.0, 1.0, 0.0, 0.0],
		[0.46, f * 1.12, 300.0, 2250.0, 2900.0, 0.8, 0.0, 0.0],
		[0.52, f, 300.0, 1500.0, 2500.0, 0.25, 0.3, 0.0],
		[0.62, f, 300.0, 1500.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.3)
	Synth.mix_into(b, vo, hit + int(0.05 * R), 1.0)
	# rising chip arpeggio tail, longer / with drums on higher waves
	var arp := [0.0, 4.0, 7.0, 12.0, 16.0, 19.0]
	var cnt := 3 + mini(v, 3)
	for k in cnt:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(root + 12.0 + arp[k]), int(0.06 * R), 1, 0.25, false), hit + int((0.72 + k * 0.06) * R), 0.2)
	if v >= 2:
		Synth.mix_into(b, _kick(), hit + int(0.72 * R), 0.6)
		Synth.mix_into(b, _kick(), hit + int(0.9 * R), 0.6)
	return b


## BOSS! – gong, deep voice, low minor brass fanfare.
func _gen_announce_boss(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 2.6
	var b := Synth.buf(dur)
	# gong: inharmonic partials with slow beating + strike
	var g0 := 72.0
	var parts := [[1.0, 1.0, 2.4], [1.47, 0.7, 2.0], [2.09, 0.5, 1.6], [2.76, 0.4, 1.2], [3.41, 0.3, 0.9], [4.17, 0.2, 0.7]]
	var gong := PackedFloat32Array()
	gong.resize(int(dur * R))
	for pt in parts:
		var fr: float = g0 * pt[0]
		for i in gong.size():
			var t := float(i) / R
			gong[i] += sin(TAU * fr * t * (1.0 + 0.002 * sin(TAU * 0.7 * t))) * float(pt[1]) * exp(-t / float(pt[2])) * minf(t / 0.03, 1.0) * (0.8 + 0.2 * sin(TAU * 3.0 * t))
	Synth.mix_into(b, gong, 0, 0.35)
	Synth.mix_into(b, Synth.noise(0.4, 0.001, 0.12, 0.4, rng), 0, 0.3)
	Synth.mix_into(b, Synth.sweep(0.8, 70.0, 40.0, 0, 0.003, 0.4), 0, 0.6)
	# voice "BOSS!" (deep)
	var f := 78.0
	var vo := _vox([
		[0.0, f, 400.0, 800.0, 2400.0, 0.0, 0.0, 0.0],
		[0.012, f, 420.0, 820.0, 2400.0, 1.0, 0.0, 0.0],
		[0.14, f * 1.06, 520.0, 880.0, 2450.0, 1.0, 0.0, 0.0],
		[0.48, f * 0.94, 500.0, 860.0, 2400.0, 1.0, 0.0, 0.0],
		[0.56, f * 0.9, 480.0, 1100.0, 2500.0, 0.15, 0.45, 0.0],
		[0.88, f * 0.9, 480.0, 1100.0, 2500.0, 0.0, 0.4, 0.0],
		[0.98, f * 0.9, 480.0, 1100.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.2)
	var at := int(0.35 * R)
	_plosive(b, 0.35, 0.15, 0.6, rng)
	Synth.mix_into(b, vo, at, 1.1)
	# brass fanfare: E minor, low saw stack
	var notes := [[0.0, 40.0, 0.25], [0.28, 43.0, 0.25], [0.56, 47.0, 0.25], [0.84, 52.0, 0.8]]
	for nt in notes:
		var len := int(float(nt[2]) * R)
		for iv in [0.0, 7.0, 12.0]:
			var tone := _chip_note(Synth.midi_hz(float(nt[1]) + iv), len, 3, 0.5, false)
			var brass := Synth.resonate(tone, 500.0, 900.0, 300.0)
			Synth.mix_into(b, brass, int((1.15 + float(nt[0])) * R), 0.9)
	return b


## LAST ONE! – heartbeat + two-tone alarm + tense voice; v 0..3 ends with that player's hicks
## (player colour), v 4 = neutral.
func _gen_announce_last_player(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	for beat in 3:   # lub-dub
		var t0 := 0.05 + beat * 0.62
		Synth.mix_into(b, Synth.sweep(0.12, 75.0, 45.0, 0, 0.004, 0.05), int(t0 * R), 0.9)
		Synth.mix_into(b, Synth.sweep(0.1, 65.0, 40.0, 0, 0.004, 0.04), int((t0 + 0.17) * R), 0.65)
	for k in 6:   # alarm
		var fq := 988.0 if k % 2 == 0 else 740.0
		Synth.mix_into(b, _chip_note(fq, int(0.11 * R), 1, 0.5, false), int((0.1 + k * 0.13) * R), 0.12)
	var f := 140.0
	var vo := _vox([
		[0.0, f, 350.0, 1100.0, 2500.0, 0.0, 0.0, 0.0],
		[0.03, f, 350.0, 1100.0, 2500.0, 0.7, 0.0, 0.0],
		[0.1, f * 1.06, 750.0, 1250.0, 2600.0, 1.0, 0.0, 0.0],
		[0.26, f * 1.06, 700.0, 1300.0, 2600.0, 1.0, 0.0, 0.0],
		[0.3, f, 600.0, 1500.0, 2600.0, 0.0, 0.45, 0.0],
		[0.4, f, 600.0, 1500.0, 2600.0, 0.0, 0.0, 0.0],
		[0.46, f * 1.19, 300.0, 700.0, 2300.0, 0.0, 0.0, 0.0],
		[0.5, f * 1.19, 300.0, 700.0, 2300.0, 0.8, 0.0, 0.0],
		[0.6, f * 1.26, 680.0, 1100.0, 2500.0, 1.0, 0.0, 0.0],
		[0.82, f * 1.19, 620.0, 1150.0, 2500.0, 1.0, 0.0, 0.0],
		[0.9, f * 1.12, 260.0, 1700.0, 2600.0, 0.55, 0.0, 0.0],
		[1.02, f * 1.12, 260.0, 1700.0, 2600.0, 0.0, 0.0, 0.0]], rng, 0.3)
	_plosive(b, 0.75 + 0.4, 0.7, 0.35, rng)   # the "t" of LAST
	Synth.mix_into(b, vo, int(0.75 * R), 1.0)
	if v < PLAYER_VOICES.size():
		var hic := _hicks_once(rng, HICKS_PITCH[v], v, 0.18)
		Synth.normalize(hic, 0.7)
		Synth.mix_into(b, hic, int(1.85 * R), 1.0)
	else:
		Synth.mix_into(b, _chip_note(988.0, int(0.18 * R), 1, 0.5, false), int(1.85 * R), 0.2)
	return b


## REVIVE! – happy rising arpeggio + sparkle + voice; v 0..3 ends with that player's hicks.
func _gen_announce_revive(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	var root := 67.0
	var arp := [0.0, 4.0, 7.0, 12.0, 16.0, 19.0, 24.0]
	for k in arp.size():
		Synth.mix_into(b, _chip_note(Synth.midi_hz(root + arp[k]), int(0.09 * R), 2 if k % 2 == 0 else 1, 0.25, false), int(k * 0.055 * R), 0.22)
	for k in 8:
		Synth.mix_into(b, Synth.sweep(0.05, rng.randf_range(3000.0, 4200.0), rng.randf_range(4500.0, 5500.0), 0, 0.002, 0.03), int(rng.randf_range(0.0, 1.3) * R), 0.07)
	var f := 190.0
	var vo := _vox([
		[0.0, f, 350.0, 1300.0, 1700.0, 0.0, 0.0, 0.0],
		[0.03, f, 350.0, 1300.0, 1700.0, 0.8, 0.0, 0.8],
		[0.1, f * 1.12, 300.0, 2300.0, 3000.0, 1.0, 0.0, 0.0],
		[0.18, f * 1.12, 300.0, 2300.0, 3000.0, 0.9, 0.0, 0.0],
		[0.22, f * 1.12, 300.0, 1500.0, 2500.0, 0.3, 0.2, 0.0],
		[0.27, f * 1.33, 750.0, 1200.0, 2600.0, 1.0, 0.0, 0.0],
		[0.48, f * 1.5, 450.0, 1900.0, 2700.0, 1.0, 0.0, 0.0],
		[0.58, f * 1.5, 300.0, 2300.0, 3000.0, 0.8, 0.0, 0.0],
		[0.63, f * 1.5, 300.0, 1500.0, 2500.0, 0.25, 0.25, 0.0],
		[0.72, f * 1.5, 300.0, 1500.0, 2500.0, 0.0, 0.0, 0.0]], rng, 0.35)
	Synth.mix_into(b, vo, int(0.36 * R), 1.0)
	# major chord bloom
	for iv in [0.0, 4.0, 7.0, 12.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(root + iv), int(0.45 * R)), int(1.08 * R), 0.1)
	if v < PLAYER_VOICES.size():
		var hic := _hicks_once(rng, HICKS_PITCH[v] * 1.1, v, 0.16)
		Synth.normalize(hic, 0.7)
		Synth.mix_into(b, hic, int(1.1 * R), 0.9)
	return b


## Highscore: triumphant-silly fanfare (~3.5 s): drum roll, brass march in C, kazoo-ish
## hiccup gags, cymbal and a big final chord with a happy hic on top.
func _gen_highscore(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.6)
	var q := 0.2   # 8th at 150 BPM
	for k in 10:   # snare roll crescendo
		Synth.mix_into(b, _snare(rng), int(k * 0.04 * R), 0.08 + 0.025 * k)
	var t0 := 0.42
	Synth.mix_into(b, _kick(), int(t0 * R), 0.9)
	Synth.mix_into(b, Synth.noise(1.0, 0.002, 0.4, 0.9, rng), int(t0 * R), 0.15)
	# melody: G C E G | E G C' (hold) – ta-ta-ta-TAAA, ta-ta-TAAAA
	var mel := [[0, 67, 1], [1, 72, 1], [2, 76, 1], [3, 79, 2], [5, 76, 1], [6, 79, 1], [7, 84, 4]]
	for m in mel:
		var at := int((t0 + float(m[0]) * q) * R)
		var len := int(float(m[2]) * q * R) - 200
		Synth.mix_into(b, _trumpet(Synth.midi_hz(float(m[1])), len, int(m[2]) >= 2), at, 0.2)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(float(m[1]) - 4.0 if int(m[1]) != 67 else 64.0), len), at, 0.11)
		Synth.mix_into(b, _snare(rng), at, 0.12)
	# oom-pah under it
	for k in 6:
		var at := int((t0 + k * 2 * q) * R)
		Synth.mix_into(b, _chip_note(Synth.midi_hz(36.0 if k % 2 == 0 else 43.0), int(q * R), 2, 0.5, false), at, 0.4)
	# hiccup gags answering
	_hic_gag(b, int((t0 + 4.0 * q) * R), 0.3)
	_hic_gag(b, int((t0 + 4.5 * q) * R), 0.25)
	# final: chord C major + cymbal + happy hic
	var tf := t0 + 7.0 * q
	for iv in [48.0, 60.0, 64.0, 67.0, 72.0]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(iv), int(1.3 * R), true), int(tf * R), 0.08)
	Synth.mix_into(b, Synth.noise(1.4, 0.002, 0.6, 0.95, rng), int(tf * R), 0.18)
	Synth.mix_into(b, _kick(), int(tf * R), 0.9)
	var hic := _hicks_once(rng, 1.25, 1, 0.16)
	Synth.normalize(hic, 0.6)
	Synth.mix_into(b, hic, int((tf + 1.05) * R), 0.8)
	for k in 6:   # sparkle
		Synth.mix_into(b, Synth.sweep(0.05, rng.randf_range(3000.0, 4000.0), 5000.0, 0, 0.002, 0.03), int((tf + rng.randf_range(0.0, 1.0)) * R), 0.07)
	return b


func _bandnoise(dur: float, f0: float, f1: float, bw: float, attack: float, decay: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.resonate(Synth.noise(dur, attack, decay, 1.0, rng), f0, f1, bw)


## Water barrel hit: hollow plastic/wood "bonk" + water sloshing inside.
func _gen_barrel_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	var f := rng.randf_range(150.0, 190.0)
	Synth.mix_into(b, Synth.sweep(0.25, f, f * 0.8, 0, 0.001, 0.08), 0, 0.9)
	var knock := Synth.noise(0.12, 0.0005, 0.02, 0.8, rng)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(380.0, 460.0), 360.0, 60.0), 0, 6.0)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(850.0, 1000.0), 820.0, 90.0), 0, 3.0)
	# slosh: band noise with 7 Hz wobble
	var sl := _bandnoise(0.45, 700.0, 450.0, 300.0, 0.03, 0.15, rng)
	for i in sl.size():
		sl[i] *= 0.5 + 0.5 * sin(TAU * rng.randf_range(6.5, 7.5) * float(i) / R)
	Synth.mix_into(b, sl, int(0.04 * R), 2.0)
	return b


## Water barrel break: crack + gush of water + splash.
func _gen_barrel_break(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.2)
	Synth.mix_into(b, Synth.noise(0.15, 0.0005, 0.04, 0.6, rng), 0, 0.8)                     # crack
	Synth.mix_into(b, Synth.sweep(0.3, 120.0, 55.0, 0, 0.002, 0.1), 0, 0.8)                 # body thump
	for k in 6:   # splinters
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0005, 0.008, 0.9, rng), rng.randf_range(1200.0, 2500.0), 1000.0, 200.0), int(rng.randf_range(0.0, 0.12) * R), 4.0)
	var gush := _bandnoise(1.0, 1600.0, 380.0, 500.0, 0.03, 0.35, rng)                        # gush
	Synth.mix_into(b, gush, int(0.05 * R), 2.5)
	Synth.mix_into(b, Synth.noise(0.35, 0.003, 0.12, 0.25, rng), int(0.3 * R), 0.9)          # splash
	for k in 10:   # bubbles / droplets
		var fb := rng.randf_range(500.0, 1100.0)
		Synth.mix_into(b, Synth.sweep(0.04, fb, fb * 1.8, 0, 0.002, 0.02), int(rng.randf_range(0.25, 1.05) * R), 0.18)
	return b


## Chili crate hit: dry wooden knock.
func _gen_crate_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.22)
	var knock := Synth.noise(0.1, 0.0003, 0.012, 0.9, rng)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(550.0, 680.0), 520.0, 70.0), 0, 6.0)
	Synth.mix_into(b, Synth.resonate(knock, rng.randf_range(1150.0, 1400.0), 1100.0, 120.0), 0, 3.5)
	Synth.mix_into(b, Synth.sweep(0.08, 230.0, 160.0, 0, 0.001, 0.03), 0, 0.5)
	return b


## Chili crate break: splintering wood + rustling chilies + sharp "tsss" fire puff.
func _gen_crate_break(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, Synth.noise(0.12, 0.0005, 0.03, 0.7, rng), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.18, 160.0, 80.0, 0, 0.002, 0.06), 0, 0.6)
	for k in 12:   # splinters
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0003, 0.007, 0.9, rng), rng.randf_range(700.0, 2200.0), 600.0, 120.0), int(rng.randf_range(0.0, 0.25) * R), 4.0)
	for k in 16:   # chili rustle: tiny dry grains
		Synth.mix_into(b, _hat(rng, 0.006), int(rng.randf_range(0.08, 0.6) * R), 0.25)
	# fire puff: swelling hiss + low whoomp
	var puff := _bandnoise(0.45, 2600.0, 3600.0, 1400.0, 0.05, 0.15, rng)
	Synth.mix_into(b, puff, int(0.18 * R), 3.0)
	Synth.mix_into(b, Synth.noise(0.3, 0.02, 0.1, 0.12, rng), int(0.18 * R), 0.7)
	return b


## Combo tick: very short soft blip (pitch set at runtime per level); v1 = glitter for high levels.
func _gen_combo_tick(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.12)
	Synth.mix_into(b, Synth.sweep(0.06, Synth.midi_hz(84.0), Synth.midi_hz(84.0), 2, 0.001, 0.02), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.03, Synth.midi_hz(84.0), Synth.midi_hz(84.0), 1, 0.001, 0.01, 0.25), 0, 0.2)
	if v == 1:
		for k in 3:
			Synth.mix_into(b, Synth.sweep(0.03, Synth.midi_hz(96.0 + 4.0 * k), Synth.midi_hz(100.0 + 4.0 * k), 0, 0.001, 0.012), int((0.015 + k * 0.022) * Synth.RATE), 0.25)
	return b


## Bell/glass partial stack (inharmonic) – f, 2.76f, 5.4f, 8.9f.
func _bell(freq: float, dur: float, decay: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var parts := [[1.0, 1.0], [2.76, 0.45], [5.4, 0.25], [8.93, 0.12]]
	for pt in parts:
		var f: float = freq * pt[0]
		if f > R * 0.45:
			continue
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / (decay / float(pt[0]) * 1.5)) * minf(t / 0.001, 1.0)
	return b


## Peppermint ghost appears: fresh icy breath + ghostly "oooo" + glitter bells.
func _gen_mint_spawn(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.3
	var b := Synth.buf(dur)
	var br := Synth.noise(1.0, 0.25, 0.4, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(br, 900.0, 2600.0, 700.0), 0, 2.2)          # "hhhaaah"
	var f0 := rng.randf_range(520.0, 640.0)
	var ghost := PackedFloat32Array()
	ghost.resize(int(1.1 * R))
	for i in ghost.size():
		var t := float(i) / R
		var f := f0 * (1.0 - 0.18 * t) * (1.0 + 0.02 * sin(TAU * 5.0 * t))
		var e := minf(t / 0.3, 1.0) * minf((1.1 - t) / 0.4, 1.0)
		ghost[i] = (sin(TAU * f * t) + 0.6 * sin(TAU * f * 1.007 * t + 1.0)) * e
	Synth.mix_into(b, ghost, int(0.1 * R), 0.22)
	var penta := [84, 86, 88, 91, 93, 96, 98, 100]
	for k in 6:
		var at := rng.randf_range(0.15, 0.95)
		Synth.mix_into(b, _bell(Synth.midi_hz(float(penta[rng.randi() % penta.size()])), 0.4, 0.12), int(at * R), 0.18)
	return b


## Frost touch on a player: icy clink + crackle + cold hiss.
func _gen_mint_frost_hit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.65)
	for k in 3:
		Synth.mix_into(b, _bell(rng.randf_range(2100.0, 3200.0), 0.35, 0.08), int(k * rng.randf_range(0.015, 0.04) * R), 0.35)
	var t := 0.0
	var dens := 0.008
	while t < 0.5:   # crackle, thinning out
		Synth.mix_into(b, _hat(rng, 0.002), int(t * R), rng.randf_range(0.2, 0.5))
		t += dens * rng.randf_range(0.5, 1.8)
		dens *= 1.12
	var hiss := Synth.noise(0.5, 0.01, 0.15, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(hiss, 6000.0, 5000.0, 2500.0), 0, 1.6)
	Synth.mix_into(b, Synth.sweep(0.12, 300.0, 180.0, 0, 0.002, 0.05), 0, 0.35)   # body
	return b


## Peppermint ghost dies: "pfft" pop + shattering mint crystals (glass) + tinkling fall.
func _gen_mint_die(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, Synth.noise(0.12, 0.002, 0.04, 0.35, rng), 0, 1.0)                  # pfft
	Synth.mix_into(b, Synth.sweep(0.15, 220.0, 90.0, 0, 0.002, 0.05), 0, 0.5)
	for k in 14:   # shatter
		var at := rng.randf_range(0.0, 0.12)
		Synth.mix_into(b, _bell(rng.randf_range(2500.0, 5500.0), 0.15, 0.03), int(at * R), rng.randf_range(0.12, 0.25))
	Synth.mix_into(b, Synth.noise(0.15, 0.001, 0.05, 1.0, rng), 0, 0.3)
	for k in 8:    # crystals tinkling down
		var at := 0.15 + k * rng.randf_range(0.07, 0.11)
		Synth.mix_into(b, _bell(rng.randf_range(3000.0, 4500.0) * (1.0 - 0.04 * k), 0.2, 0.05), int(at * R), 0.15 * (1.0 - 0.08 * k))
	var br := Synth.noise(0.5, 0.05, 0.2, 1.0, rng)
	Synth.mix_into(b, Synth.resonate(br, 2500.0, 900.0, 600.0), int(0.05 * R), 1.0)      # breath out
	return b


# ---------------------------------------------------------------- music

## Renders a music track to PCM16 bytes (thread-safe; no Resources here).
## Every track is 8 bars x 16 steps; MUSIC_TRACKS[track] = samples per 16th step,
## so the loop is an exact sample length and bar boundaries line up across tracks.
func render_music_pcm(track: String = "title") -> PackedByteArray:
	if not MUSIC_TRACKS.has(track):
		track = "title"
	var out := _render_raw(track)
	var g := _track_gain(track, out)
	for i in out.size():
		out[i] = Synth.soft_limit(out[i] * g, PEAK_CEILING)
	return Synth.to_pcm16(out)


var _gain_cache := {}


## Gain that brings the (full) track to LOUDNESS_DB.music; stems reuse the full-mix gain.
func _track_gain(track: String, raw: PackedFloat32Array) -> float:
	var key := "fight" if track.begins_with("fight") else track
	if track.ends_with("_heat") or track.ends_with("_chili") or track.ends_with("_water"):
		var parent := track.trim_suffix("_heat").trim_suffix("_chili").trim_suffix("_water")
		if parent == "versus":
			key = "versus_s0"
		elif parent.begins_with("endless_s") or parent.begins_with("boss_p") or parent.begins_with("whale_p"):
			key = parent
		# fight_* already mapped to "fight" above
	if not _gain_cache.has(key):
		var ref := raw if key == track else _render_raw(key)
		var target: float = LOUDNESS_DB.music
		if key == "ambient" or key == "steam" or key == "kettle":
			target = LOUDNESS_DB[key + "_loop"] if key != "ambient" else LOUDNESS_DB.ambient_loop
		elif key == "mole_dazed":
			target = LOUDNESS_DB.dazed_loop
		elif key == "frost":
			target = LOUDNESS_DB.frost_loop
		elif key == "whale_suck_loop":
			target = LOUDNESS_DB.suck_loop
		elif key.begins_with("sprint_p"):
			target = LOUDNESS_DB.sprint_loop
		elif key == "grill_sizzle_loop":
			target = LOUDNESS_DB.grill_loop
		elif key == "ambient_wind":
			target = LOUDNESS_DB.wind_loop
		elif key == "ambient_night" or key == "ambient_ice":
			target = LOUDNESS_DB.ambient_loop
		elif key == "ice_slide_loop":
			target = LOUDNESS_DB.slide_loop
		elif key == "scoop_roll_loop":
			target = LOUDNESS_DB.roll_loop
		elif key == "steam_hiss_loop":
			target = LOUDNESS_DB.hiss_loop
		elif key == "zw_cloud_loop":
			target = LOUDNESS_DB.cloud_loop
		elif key == "turbo_loop" or key == "schild_loop":
			target = LOUDNESS_DB[key]
		elif key == "laternengeist_irrlicht_loop":
			target = LOUDNESS_DB.irrlicht_loop
		elif key == "stats_loop":
			target = LOUDNESS_DB.stats_loop
		elif key.begins_with("versus_s"):
			target += 0.5 * float(key.substr(8).to_int())
		elif key.begins_with("mb_"):
			target = LOUDNESS_DB.mb_layer + 0.25 * float(key.substr(key.length() - 1).to_int())
		if key.begins_with("night_s") or (key.begins_with("ice_s") and key.length() == 6):
			target += 0.25 * float(key.substr(key.find("_s") + 2).to_int())
		if key == "whale_p4":
			target += 1.0
		if key == "boss_p4":
			target += 1.0   # final phase may be a touch hotter
		if key.begins_with("endless_s"):
			target += 0.25 * float(key.substr(9).to_int())
		_gain_cache[key] = db_to_linear(target) / maxf(Synth.rms(ref), 0.0001)
	# chili/water stems: consistent -28 dBFS loop RMS (under music -17, no bass)
	if track.ends_with("_chili") or track.ends_with("_water"):
		return db_to_linear(-28.0) / maxf(Synth.rms(raw), 0.0001)
	return _gain_cache[key]


## Raw (unscaled) loop; all notes are mixed with wrap-around so the loop is seamless.
func _render_raw(track: String) -> PackedFloat32Array:
	var STEP: int = MUSIC_TRACKS[track]
	var out := PackedFloat32Array()
	out.resize(STEP * MUSIC_STEPS)
	out.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	if track == "title":
		_song_title(out, STEP, rng)
	elif track.begins_with("fight"):
		_song_fight(out, STEP, rng, track.substr(6) if track.length() > 5 else "all")
	elif track.begins_with("endless_s"):
		var stage := track.substr(9, 1).to_int()
		var estem := HEAT_STEM if track.ends_with("_heat") else (CHILI_STEM if track.ends_with("_chili") else (WATER_STEM if track.ends_with("_water") else "all"))
		_song_fight(out, STEP, rng, estem, stage, stage)
	elif track == "frost":
		_frost_bed(out, rng)
	elif track.begins_with("whale_p") and (track.ends_with("_chili") or track.ends_with("_water")):
		var wph := track.substr(7, 1).to_int()
		var wtr: int = WHALE_TRANSPOSE[clampi(wph, 1, 4) - 1]
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("_water") else CHILI_STEM, [50, 50, 51, 50, 50, 50, 53, 51], [true, true, false, true, true, true, false, false], wtr)
	elif track.begins_with("whale_p"):
		_song_whale(out, STEP, rng, int(track.substr(7)))
	elif track == "whale_suck_loop":
		_suck_bed(out, rng)
	elif track.begins_with("night_s"):
		var nst := track.substr(7, 1).to_int()
		_song_fight(out, STEP, rng, "all", nst, nst, true)
	elif track.begins_with("ice_s") and track.length() == 6:
		var ist := track.substr(5, 1).to_int()
		_song_fight(out, STEP, rng, "all", ist, ist, false, true)
	elif track == "ambient_ice":
		_ice_bed(out, rng)
		_seam_fix(out)
	elif track == "ambient_wind":
		_wind_bed(out, rng)
		_seam_fix(out)
	elif track == "ice_slide_loop":
		_slide_bed(out, rng)
	elif track == "scoop_roll_loop":
		_roll_bed(out, rng)
	elif track == "steam_hiss_loop":
		_hiss_bed(out, rng)
	elif track == "turbo_loop":
		_turbo_bed(out, rng)
	elif track == "schild_loop":
		_schild_bed(out, rng)
	elif track == "laternengeist_irrlicht_loop":
		_irrlicht_bed(out, rng)
	elif track == "zw_cloud_loop":
		_cloud_bed(out, rng)
	elif track == "stats_loop":
		_song_stats(out, STEP, rng)
	elif track == "versus_chili" or track == "versus_water":
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("water") else CHILI_STEM, [45, 45, 41, 43, 45, 45, 41, 40], [true, true, false, false, true, true, false, false])
	elif track.begins_with("versus_s"):
		_song_versus(out, STEP, rng, track.substr(8).to_int())
	elif track.begins_with("mb_"):
		_song_mb(out, STEP, rng, track.substr(3, 2), track.substr(track.length() - 1).to_int())
	elif track == "grill_sizzle_loop":
		_sizzle_bed(out, rng)
	elif track == "ambient_night":
		_night_bed(out, rng)
		_seam_fix(out)
	elif track.begins_with("sprint_p"):
		_sprint_bed(out, rng, track.substr(8).to_int())
	elif track == "ambient":
		_ambient_bed(out, rng)
		_seam_fix(out)
	elif track == "steam":
		_steam_bed(out, rng)
	elif track == "kettle":
		_kettle_bed(out, rng)
	elif track == "mole_dazed":
		_dazed_bed(out, rng)
	elif track.begins_with("boss_p") and (track.ends_with("_chili") or track.ends_with("_water")):
		var bph := track.substr(6, 1).to_int()
		var btr: int = BOSS_TRANSPOSE[clampi(bph, 1, 4) - 1]
		_song_rhythm(out, STEP, rng, WATER_STEM if track.ends_with("_water") else CHILI_STEM, [40, 40, 41, 40, 40, 40, 43, 42], [true, true, false, true, true, true, false, false], btr)
	else:
		_song_boss(out, STEP, rng, int(track.substr(6)))
	return out


func _hic_gag(out: PackedFloat32Array, at: int, gain: float = 0.25) -> void:
	Synth.mix_wrap(out, Synth.sweep(0.07, 500.0, 1300.0, 1, 0.002, 0.03, 0.3), at, gain)


## Title: own silly-happy theme in C, ~132 BPM, 16 bars of 8ths (STEP = one 8th, 128 steps).
## Hook: "da-da-HIC!" – two pickup notes and an up-leap that starts with a hiccup blip, answered
## by a falling run. Form A A' B A'' (bar 12 = triple hic gag, bar 16 = drum fill into the loop).
## Oom-pah: triangle bass on 1/3, square chord "pah" on 2/4, kick/snare/shaker-hats.
func _song_title(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator) -> void:
	# 0 = rest, -1 = hold previous; notes with a "hic" blip are listed in HIC
	var mel := [
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook
		[71, 0, 74, 0, 79, 77, 74, 0],      # G
		[72, 72, 76, 0, 81, 79, 76, 74],    # Am
		[72, 0, 69, 71, 72, 74, 0, 0],      # F (G)
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook again
		[71, 0, 74, 0, 79, 77, 74, 0],      # G
		[77, 76, 74, 72, 74, 76, 77, 0],    # F
		[79, 0, 74, 0, 71, 0, 67, 0],       # G
		[81, -1, 79, 77, 76, -1, 77, 0],    # F   B part
		[76, -1, 72, 74, 76, 0, 72, 0],     # C
		[74, -1, 77, 81, 79, 77, 76, 74],   # Dm
		[79, 0, 79, 0, 79, 0, 83, 0],       # G   hic hic hic!
		[67, 67, 72, 0, 76, 74, 72, 0],     # C   hook
		[69, 72, 76, 0, 81, 79, 76, 0],     # Am
		[77, 76, 74, 72, 71, 72, 74, 0],    # F
		[74, -1, 71, 74, 79, 0, 0, 0],      # G   turnaround
	]
	var hic := {0: [2], 1: [2], 2: [2], 3: [5], 4: [2], 5: [2], 6: [6], 7: [6], 9: [6],
		11: [0, 2, 4], 12: [2], 13: [2], 14: [2], 15: [4]}
	var roots := [36, 43, 45, 41, 36, 43, 41, 43, 41, 36, 38, 43, 36, 45, 41, 43]
	var minor := [false, false, true, false, false, false, false, false, false, false, true, false, false, true, false, false]
	for bar in 16:
		var bar_off: int = bar * 8 * STEP
		var r: int = roots[bar]
		# lead: square 25 %, hold (-1) extends the previous note
		for e in 8:
			var note: int = mel[bar][e]
			if note <= 0:
				continue
			var len := 1
			while e + len < 8 and mel[bar][e + len] == -1:
				len += 1
			var is_hic: bool = hic.has(bar) and e in hic[bar]
			var tone := _chip_note(Synth.midi_hz(note), STEP * len - 300, 1, 0.25, is_hic)
			Synth.mix_wrap(out, tone, bar_off + e * STEP, 0.24)
			if bar >= 8 and bar < 12:   # B part: harmony a third/sixth below (triangle)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(note - (3 if minor[bar] else 4)), STEP * len - 300, 2, 0.5, false), bar_off + e * STEP, 0.12)
			if is_hic:
				_hic_gag(out, bar_off + e * STEP, 0.12)
		# oom-pah: bass on 1/3 (bar 3 + 15: second half moves to the fifth), chord on 2/4
		var third := 3 if minor[bar] else 4
		for beat in 4:
			var at: int = bar_off + beat * 2 * STEP
			if beat % 2 == 0:
				var bn: int = r + (7 if beat == 2 and (bar == 3 or bar == 15) else 0)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP * 2 - 400, 2, 0.5, false), at, 0.42)
			else:
				for iv in [12, 12 + third, 19]:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + iv), STEP - 600, 1, 0.5, false), at, 0.06)
			# drums
			if beat % 2 == 0:
				Synth.mix_wrap(out, _kick(), at, 0.55)
			else:
				Synth.mix_wrap(out, _snare(rng), at, 0.24)
			Synth.mix_wrap(out, _hat(rng, 0.012), at, 0.1)
			Synth.mix_wrap(out, _hat(rng, 0.03), at + STEP, 0.07)
		if bar == 15:   # snare fill back into the hook
			for k in 4:
				Synth.mix_wrap(out, _snare(rng), bar_off + 6 * STEP + k * STEP / 2, 0.15 + 0.04 * k)
		# ---- design pass (Build a7319bd: warm chili/orange/gold palette, bubbles, pop-in cards, "Doener-Schluckauf")
		# warm pad: soft detuned saw triad under the oom-pah (body instead of only thin square "pah")
		for iv in [12, 12 + third, 19]:
			var fp := Synth.midi_hz(r + iv)
			var pad := Synth.sweep(float(8 * STEP) / Synth.RATE, fp, fp, 3, 0.12, 2.0)
			var pad2 := Synth.sweep(float(8 * STEP) / Synth.RATE, fp * 1.006, fp * 1.006, 3, 0.12, 2.0)
			for q in pad.size():
				pad[q] = (pad[q] + pad2[q]) * 0.5
			Synth.mix_wrap(out, Synth.resonate(pad, 900.0, 700.0, 500.0), bar_off, 0.035)
		# B part (bars 9-12): darbuka doum/tek groove -> Doener flavour, contrast to the A part
		if bar >= 8 and bar < 12:
			for e in 8:
				if e == 0 or e == 5:
					Synth.mix_wrap(out, _darbuka(rng, true), bar_off + e * STEP, 0.3)
				elif e == 2 or e == 3 or e == 6:
					Synth.mix_wrap(out, _darbuka(rng, false), bar_off + e * STEP, 0.13 if e != 3 else 0.08)
		# A'' (bars 13-16): marimba offbeat arpeggio lifts the last round
		if bar >= 12:
			for e in [1, 3, 5, 7]:
				var iv2: int = [12, 12 + third, 19, 24][(e / 2) % 4]
				Synth.mix_wrap(out, _marimba(Synth.midi_hz(r + iv2 + 12), STEP - 200), bar_off + e * STEP, 0.09)
		# bubbles (the title's floating bubbles): two tiny pops per bar on off-16ths
		for k in 2:
			var bb := _bubble(rng, 700.0, 1400.0)
			Synth.mix_wrap(out, bb, bar_off + (rng.randi_range(0, 7) * 2 + 1) * STEP / 2, 0.06)
		# bar 12 (triple hic gag): the four players' own hiccups answer in turn (Hickser-Motiv)
		if bar == 11:
			for k in 4:
				var hv := Synth.normalize(_hicks_once(rng, HICKS_PITCH[k], k, 0.09), 0.5)
				Synth.mix_wrap(out, hv, bar_off + (k * 2 + 1) * STEP, 0.16)


## Fight: driving A-minor arpeggios, four-on-the-floor, ~165 BPM.
## stem: "all" (full mix) or one of FIGHT_STEMS – stems are sample-aligned, equal-length loops:
##   base  = bass + kick + snare + 8th hats      lead = 16th square arpeggio
##   extra = counter-melody + 16th offbeat hats + claps     gag = hiccup blips / burp bass layer
## tr = transpose (semitones), endless = endless stage (0 = normal): 16th hats, tom fills, lead up an octave from 4.
func _song_fight(out: PackedFloat32Array, STEP: int, _rng: RandomNumberGenerator, stem: String = "all", tr: int = 0, endless: int = 0, night: bool = false, ice: bool = false) -> void:
	var all := stem == "all"
	var do_base := all or stem == "base"
	var do_lead := all or stem == "lead"
	var do_extra := all or stem == "extra"
	var do_gag := all or stem == "gag"
	var do_heat := stem == HEAT_STEM   # never in the full mix
	var do_chili := stem == CHILI_STEM
	var do_water := stem == WATER_STEM
	var rh := RandomNumberGenerator.new()
	rh.seed = 303
	# separate deterministic RNGs per stem so the full mix == sum of stems
	var rb := RandomNumberGenerator.new()
	rb.seed = 101
	var re := RandomNumberGenerator.new()
	re.seed = 202
	# Am F C G Am F G E
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	var arp := [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 4, 3, 2, 1]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		var third := 3 if minor[bar] else 4
		var lo := 12 if endless >= 4 else 0
		var tones := [r + 24 + lo, r + 24 + third + lo, r + 31 + lo, r + 36 + lo, r + 36 + third + lo]
		for s in 16:
			var at: int = bar_off + s * STEP
			if do_lead:
				var n: int = tones[arp[(s + bar) % 16] % tones.size()]
				var g := 0.2 if s % 4 == 0 else 0.13
				if night:   # pipa-ish plucked arp, softer – the erhu carries the tune
					Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(n), STEP * 2), at, g * 0.8)
				elif ice:   # celesta arp an octave up, crystalline
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(n + 12), float(STEP * 3) / Synth.RATE), at, g * 0.9)
				else:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), STEP - 150, 1, 0.125, s % 8 == 0), at, g)
			if do_base:
				if s % 2 == 0:
					var bn: int = r - 12 + (12 if s % 4 == 2 else 0)
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP * 2 - 250, 2, 0.5, false), at, 0.42)
				if s % 4 == 0:
					Synth.mix_wrap(out, _kick(), at, 0.65)
				if s == 4 or s == 12 or (bar == 7 and s >= 12):
					Synth.mix_wrap(out, _snare(rb), at, 0.3)
				if s % 2 == 0 and not night and not ice:
					Synth.mix_wrap(out, _hat(rb, 0.01), at, 0.08)
				if ice:   # spoon-on-glass tinks instead of hats, sleigh-ish shimmer on the offbeats
					if s % 2 == 0:
						Synth.mix_wrap(out, _tink(rb, s % 4 == 0), at, 0.09 if s % 4 == 0 else 0.06)
					if s % 4 == 2:
						Synth.mix_wrap(out, _shaker(rb), at, 0.05)
				if night:   # street-food percussion: wok clang, woodblock, pan-sizzle shaker
					if s == 10 or (s == 3 and bar % 2 == 1):
						Synth.mix_wrap(out, _wok(rb), at, 0.22)
					if s % 4 == 2:
						Synth.mix_wrap(out, _woodblock(s % 8 == 2), at, 0.14)
					if s % 2 == 0:
						Synth.mix_wrap(out, _shaker(rb), at, 0.1 if s % 4 == 0 else 0.07)
			if do_base and endless > 0:
				if s % 2 == 1:
					Synth.mix_wrap(out, _hat(rb, 0.008), at, 0.05)
				if (bar == 3 or bar == 7) and s >= 12:   # tom fill
					Synth.mix_wrap(out, Synth.sweep(0.1, Synth.midi_hz(float(r) + 12.0 - float(s - 12) * 3.0), Synth.midi_hz(float(r) + 5.0 - float(s - 12) * 3.0), 0, 0.002, 0.05), at, 0.3)
				if endless >= 3 and s % 4 == 2:
					Synth.mix_wrap(out, _kick(), at, 0.35)
			if do_extra:
				if s % 2 == 1:
					Synth.mix_wrap(out, _hat(re, 0.02), at, 0.08)
				if (s == 6 or s == 14) and bar % 2 == 1:
					Synth.mix_wrap(out, _snare(re), at, 0.16)   # clap-ish
		if do_extra:
			var mel := [r + 36 + 7, r + 36 + third]
			for h in 2:
				if ice:   # glockenspiel line + soft sparkle
					Synth.mix_wrap(out, _bell(Synth.midi_hz(mel[h] + 12), 0.9, 0.45), bar_off + h * 8 * STEP, 0.09)
					Synth.mix_wrap(out, _bell(Synth.midi_hz(mel[h] + 24), 0.5, 0.2), bar_off + h * 8 * STEP + 3 * STEP, 0.035)
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(r + 48 + (4 if h == 1 else 7)), 0.6), bar_off + h * 8 * STEP + 6 * STEP, 0.05)
				elif night:   # erhu line (slides into each note) + lantern bells
					var prev_n: int = mel[h - 1] if h > 0 else r + 36
					Synth.mix_wrap(out, _erhu(Synth.midi_hz(mel[h] - 12), Synth.midi_hz(prev_n - 12), STEP * 8 - 300), bar_off + h * 8 * STEP, 0.16)
					Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 48 + (7 if h == 1 else 0)), 0.6, 0.25), bar_off + h * 8 * STEP + 4 * STEP, 0.05)
				else:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(mel[h]), STEP * 8 - 300, 1, 0.5, true), bar_off + h * 8 * STEP, 0.1)
		if do_heat:
			_heat_bar(out, STEP, bar, bar_off, r, third, rh)
		if do_chili:
			_chili_bar(out, STEP, bar, bar_off, rh)
		if do_water:
			_water_bar(out, STEP, bar, bar_off, r, third, rh)
		if do_gag:
			# hiccup blips answering the beat + a burpy low "bwomp" every 2 bars
			_hic_gag(out, bar_off + 15 * STEP, 0.22)
			if bar % 2 == 0:
				_hic_gag(out, bar_off + 7 * STEP, 0.15)
			else:
				Synth.mix_wrap(out, Synth.sweep(0.18, Synth.midi_hz(r - 5), Synth.midi_hz(r - 17), 3, 0.005, 0.08), bar_off + 10 * STEP, 0.25)


## Boss (Dönermann / Diaphragm): menacing E-phrygian; same notes per phase, only tempo/density rise.
## Identity layer: saz + darbuka (_doener_layer), escalating per phase.
func _song_boss(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int) -> void:
	# E-phrygian riff; phase 3 is +1 semitone (F), phase 4 +2 (F#) – see BOSS_TRANSPOSE.
	#   P1 reduced: triangle 8th bass, kick on 1+3, sparse lead, no hats
	#   P2 + 16th square bass chug, four-on-the-floor + snare, 8th hats, full lead
	#   P3 + high 16th arpeggio, 16th hats, lead an octave up, transposed +1
	#   P4 + siren, hiccup gags every bar, snare rolls, tritone stabs, transposed +2
	var tr: int = BOSS_TRANSPOSE[clampi(phase, 1, 4) - 1]
	var roots := [40, 40, 41, 40, 40, 40, 43, 42]
	var lead := [
		[64, 0, 0, 67, 0, 65, 0, 64],
		[71, 0, 70, 0, 67, 0, 65, 0],
		[65, 0, 0, 69, 0, 68, 0, 65],
		[64, 64, 0, 76, 0, 75, 74, 71],
		[64, 0, 0, 67, 0, 65, 0, 64],
		[71, 0, 70, 0, 67, 0, 70, 71],
		[67, 0, 71, 0, 74, 0, 79, 0],
		[78, 77, 76, 75, 74, 73, 72, 71],
	]
	var arp := [0, 7, 12, 13, 12, 7, 0, 7, 12, 15, 13, 12, 7, 12, 13, 7]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		for s in 16:
			var at: int = bar_off + s * STEP
			# bass
			if phase == 1:
				if s % 2 == 0:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r - 12), STEP * 2 - 250, 2, 0.5, false), at, 0.42)
			else:
				var bn: int = r - 12 + (7 if s % 8 == 6 else 0)
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(bn), STEP - 200, 1, 0.5, false), at, 0.2)
				if s % 4 == 0:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r - 24), STEP * 3, 2, 0.5, false), at, 0.3)
			# drums
			var kick := (s == 0 or s == 8) if phase == 1 else (s % 4 == 0 or (s == 14 and phase >= 2) or (s == 7 and phase >= 3))
			if kick:
				Synth.mix_wrap(out, _kick(), at, 0.7)
			if phase >= 2 and (s == 4 or s == 12):
				Synth.mix_wrap(out, _snare(rng), at, 0.34)
			if phase >= 4 and (s >= 13 and bar % 2 == 1):
				Synth.mix_wrap(out, _snare(rng), at, 0.22)   # rolls
			if (phase == 2 and s % 2 == 0) or phase >= 3:
				Synth.mix_wrap(out, _hat(rng, 0.01), at, 0.09 if s % 2 == 0 else 0.06)
			# high arpeggio
			if phase >= 3:
				var an: int = r + 24 + arp[s]
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(an), STEP - 150, 1, 0.125, false), at, 0.09)
		# lead
		for e in 8:
			var note: int = lead[bar][e]
			if note == 0 or (phase == 1 and e % 2 == 1):
				continue
			var oct := 12 if phase >= 3 else 0
			var tone := _chip_note(Synth.midi_hz(note + tr + oct), STEP * 2 - 200, 1, 0.25, false)
			Synth.mix_wrap(out, tone, bar_off + e * 2 * STEP, 0.2 if phase < 3 else 0.15)
		# tritone stab
		if phase >= 2:
			Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + 18), STEP * 3, 3, 0.5, false), bar_off, 0.08 + 0.03 * phase)
		# gags
		if phase >= 4 or bar == 7 or (phase >= 3 and bar == 3):
			_hic_gag(out, bar_off + 14 * STEP, 0.22)
		if phase >= 4 and bar % 2 == 0:
			_hic_gag(out, bar_off + 6 * STEP, 0.15)
	_doener_layer(out, STEP, rng, phase, roots, tr)
	# phase 4 siren: slow up/down square sweep, 2 cycles per loop (seamless)
	if phase >= 4:
		var n := out.size()
		var ph := 0.0
		for i in n:
			var k := float(i) / n
			var f := Synth.midi_hz(76 + tr) * (1.0 + 0.25 * (0.5 - 0.5 * cos(TAU * 4.0 * k)))
			ph = fmod(ph + f / Synth.RATE, 1.0)
			out[i] += Synth.osc(1, ph, 0.5, f / Synth.RATE) * 0.04 * (0.5 + 0.5 * sin(TAU * 2.0 * k))


## Wasabi whale boss theme in D "in" pentatonic (WHALE_TRANSPOSE per phase).
##   P1 heavy: slow quarter-note wobble bass, taiko "DON . . DON", sparse shakuhachi-ish lead, water drips
##   P2 + 8th wobble, water arps (8ths), woodblock offbeats, full lead
##   P3 + 16th water arps, taiko "doko-doko" rolls, 8th-triplet-ish wobble, +1 semitone
##   P4 + lead an octave up, whale-call siren, hiccup gags, double taiko, +3 semitones
func _song_whale(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int) -> void:
	var R := Synth.RATE
	phase = clampi(phase, 1, 4)
	var tr: int = WHALE_TRANSPOSE[phase - 1]
	var n := out.size()
	var bar_len := 16 * STEP
	var roots := [38, 38, 39, 38, 43, 44, 43, 39]   # D D Eb D G Ab G Eb (bass, MIDI)
	# --- wobble bass: saw through a 2-pole lowpass whose cutoff wobbles (whole cycles per beat)
	var wob_per_beat: float = [1.0, 2.0, 3.0, 4.0][phase - 1]
	var lp1 := 0.0
	var lp2 := 0.0
	var ph := 0.0
	var sub_ph := 0.0
	for i in n:
		var bar := i / bar_len
		var r: int = roots[bar % 8] + tr - 12
		var f := Synth.midi_hz(r)
		ph = fmod(ph + f / R, 1.0)
		sub_ph = fmod(sub_ph + f * 0.5 / R, 1.0)
		var beat_pos := float(i) / float(STEP * 4)
		var w := 0.5 - 0.5 * cos(TAU * wob_per_beat * beat_pos)
		var cut := (90.0 + 1100.0 * w * w) / R
		var c := 1.0 - exp(-TAU * cut)
		var x := Synth.osc(3, ph, 0.5, f / R) * 0.8 + Synth.osc(1, ph, 0.5, f / R) * 0.2
		lp1 += (x - lp1) * c
		lp2 += (lp1 - lp2) * c
		var in_bar := float(i % bar_len) / bar_len
		var gate := minf(in_bar * bar_len / 200.0, 1.0)   # tiny re-attack per bar
		out[i] += (lp2 * 0.32 + sin(TAU * sub_ph) * 0.12) * gate
	# --- drums & arps per step
	var arp := [0, 2, 3, 4, 3, 2, 1, 2, 0, 3, 4, 2, 3, 1, 2, 4]   # IN_SCALE indices
	for bar in 8:
		var bar_off: int = bar * bar_len
		var r: int = roots[bar] + tr
		for st in 16:
			var at: int = bar_off + st * STEP
			# taiko: big DON on 1 (and 3 from P2), doko-doko from P3, double from P4
			var don := st == 0 or (phase >= 2 and st == 8) or (phase == 1 and st == 10 and bar % 2 == 1)
			if don:
				Synth.mix_wrap(out, _taiko(rng, 1.0), at, 0.75)
			if phase >= 3 and (st == 12 or st == 13 or st == 14 or (st == 15 and bar % 2 == 1)):
				Synth.mix_wrap(out, _taiko(rng, 1.5), at, 0.32)
			if phase >= 4 and st == 6:
				Synth.mix_wrap(out, _taiko(rng, 1.2), at, 0.5)
			# rim / kakko click
			if (phase >= 2 and st % 4 == 2) or (phase >= 3 and st % 2 == 1 and st % 4 != 1):
				Synth.mix_wrap(out, _woodblock(st % 8 == 2), at, 0.16)
			# water arps: pentatonic plinks with a bubble blip
			var arp_on := (phase >= 3) or (phase == 2 and st % 2 == 0) or (phase == 1 and st % 4 == 2 and bar % 2 == 0)
			if arp_on:
				var deg: int = IN_SCALE[arp[st] % 5]
				var octv := 24 + (12 if (st / 4) % 2 == 1 and phase >= 3 else 0)
				Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(r + octv + deg), STEP * 2), at, 0.1 if phase >= 3 else 0.12)
		# shakuhachi-ish lead (breathy sine + vibrato), 2-bar phrases
		var lead := [
			[[0, 7, 6], [8, 5, 2], [12, 7, 4]],
			[[0, 8, 8], [10, 7, 2], [12, 5, 4]],
			[[0, 3, 4], [4, 5, 4], [8, 7, 8]],
			[[0, 8, 4], [4, 7, 2], [6, 5, 2], [8, 3, 8]],
			[[0, 12, 6], [6, 13, 2], [8, 12, 4], [12, 10, 4]],
			[[0, 8, 8], [8, 7, 8]],
			[[0, 7, 4], [4, 12, 4], [8, 15, 4], [12, 13, 4]],
			[[0, 12, 6], [6, 8, 2], [8, 7, 8]],
		]
		for nt in lead[bar]:
			if phase == 1 and nt[0] % 8 != 0:
				continue
			var octl := 12 if phase >= 4 else 0
			var tone := _shaku(Synth.midi_hz(62 + tr + octl + int(nt[1])), int(nt[2]) * STEP - 150, rng)
			Synth.mix_wrap(out, tone, bar_off + int(nt[0]) * STEP, 0.16 if phase < 4 else 0.13)
		# hiccup gags
		if bar == 7 or (phase >= 4 and bar % 2 == 1):
			_hic_gag(out, bar_off + 14 * STEP, 0.2)
	# water drips (P1/P2 atmosphere)
	if phase <= 2:
		for k in 10:
			var at := int(rng.randf_range(0.0, float(n)))
			var fd := rng.randf_range(900.0, 1600.0)
			Synth.mix_wrap(out, Synth.sweep(0.05, fd, fd * 1.9, 0, 0.002, 0.02), at, 0.08)
	# P4 whale-call siren: slow moan, whole cycles per loop
	if phase >= 4:
		var wph := 0.0
		for i in n:
			var k := float(i) / n
			var f := Synth.midi_hz(57 + tr) * (1.0 + 0.33 * (0.5 - 0.5 * cos(TAU * 4.0 * k)))
			wph = fmod(wph + f / R, 1.0)
			out[i] += sin(TAU * wph) * 0.05 * (0.5 + 0.5 * sin(TAU * 2.0 * k))


## Dönermann identity on top of the boss riff: saz (plucked lute) in E Hijaz (E F G# A B C D – the
## phrygian riff plus the major third) and darbuka in maqsum (D T . T D . T .). Bars on F/G/F# roots get
## a root/fifth saz drone instead, so nothing clashes. Escalation per phase:
##   P1 saz call on bars 0+4 only, soft doums     P2 call+answer (bars 0,1,4,5), full maqsum
##   P3 every E bar, tremolo on long notes, tek fills   P4 + 16th tremolo everywhere, double-time fills
func _doener_layer(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, phase: int, roots: Array, tr: int) -> void:
	var call := [64, 65, 68, 65, 64, 0, 71, 69]
	var answer := [68, 69, 71, 72, 71, 69, 68, 65]
	var g_saz: float = [0.0, 0.22, 0.24, 0.26, 0.26][phase]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var root: int = roots[bar]
		var e_bar: bool = root == 40
		var play := false
		if phase == 1:
			play = bar == 0 or bar == 4
		elif phase == 2:
			play = bar in [0, 1, 4, 5]
		else:
			play = e_bar
		if play and e_bar:
			var mel: Array = call if bar % 2 == 0 else answer
			for e in 8:
				var nt: int = mel[e]
				if nt == 0:
					continue
				var hz := Synth.midi_hz(nt + tr)
				var trem: bool = phase >= 4 or (phase >= 3 and (e == 7 or mel[mini(e + 1, 7)] == 0))
				if trem:
					for k in 2:
						Synth.mix_wrap(out, _saz(hz, STEP + 400, rng), bar_off + (e * 2 + k) * STEP, g_saz * (1.0 if k == 0 else 0.7))
				else:
					Synth.mix_wrap(out, _saz(hz, STEP * 2 + 600, rng), bar_off + e * 2 * STEP, g_saz)
		elif phase >= 2 and not e_bar:
			# drone: root + fifth on the "and"s, keeps the colour without fighting the riff
			for e in [1, 3, 5, 7]:
				var dn: int = root + 24 + (7 if e == 3 or e == 7 else 0) + tr
				Synth.mix_wrap(out, _saz(Synth.midi_hz(dn), STEP * 2, rng), bar_off + e * 2 * STEP, g_saz * 0.6)
		# darbuka maqsum on the 16th grid: D=0, T=2, T=6, D=8, T=12 (+ fills)
		for s in 16:
			var at: int = bar_off + s * STEP
			if s == 0 or s == 8:
				Synth.mix_wrap(out, _darbuka(rng, true), at, 0.3 if phase == 1 else 0.4)
			elif phase >= 2 and (s == 2 or s == 6 or s == 12):
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.22)
			elif phase >= 3 and bar % 2 == 1 and s >= 13:
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.15)
			elif phase >= 4 and s % 2 == 1:
				Synth.mix_wrap(out, _darbuka(rng, false), at, 0.08)


## Saz: Karplus-Strong pluck with a bright metallic attack and a little string buzz.
func _saz(freq: float, samples: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(samples)
	var period: int = maxi(2, int(round(Synth.RATE / freq)))
	var ring := PackedFloat32Array()
	ring.resize(period)
	for i in period:
		ring[i] = rng.randf_range(-1.0, 1.0) * (0.6 + 0.4 * sin(PI * float(i) / period))
	var idx := 0
	var prev := 0.0
	for i in samples:
		var x: float = ring[idx]
		var nxt: float = ring[(idx + 1) % period]
		ring[idx] = (x * 0.62 + nxt * 0.38) * 0.9965
		idx = (idx + 1) % period
		var y := x - 0.55 * prev   # pre-emphasis: brighter, plectrum-like
		prev = x
		y = y + 0.18 * absf(y) * y   # mild buzz (asymmetric)
		b[i] = y * 0.5 * clampf(float(samples - i) / 300.0, 0.0, 1.0)
	return b


## Darbuka: doum = deep pitched centre hit, tek = bright rim click.
func _darbuka(rng: RandomNumberGenerator, doum: bool) -> PackedFloat32Array:
	if doum:
		var b := Synth.sweep(0.22, 150.0, 85.0, 0, 0.001, 0.09)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.015, 0.6, rng), 900.0, 700.0, 400.0), 0, 0.25)
		return b
	var t := Synth.resonate(Synth.noise(0.05, 0.0003, 0.018, 1.0, rng), 3200.0, 2800.0, 900.0)
	Synth.mix_into(t, Synth.sweep(0.03, 620.0, 540.0, 0, 0.0005, 0.01), 0, 0.3)
	return t


## Taiko: pitched membrane thump + skin noise; `hi` > 1 = smaller drum.
func _taiko(rng: RandomNumberGenerator, hi: float) -> PackedFloat32Array:
	var b := Synth.sweep(0.45 / hi, 120.0 * hi, 52.0 * hi, 0, 0.001, 0.16 / hi)
	Synth.mix_into(b, Synth.sweep(0.12, 240.0 * hi, 110.0 * hi, 2, 0.001, 0.04), 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.02, 0.5, rng), 500.0 * hi, 300.0 * hi, 300.0), 0, 0.5)
	return b


func _woodblock(accent: bool) -> PackedFloat32Array:
	var f := 1250.0 if accent else 950.0
	var b := Synth.sweep(0.05, f, f * 0.96, 0, 0.0005, 0.012)
	Synth.mix_into(b, Synth.sweep(0.03, f * 2.7, f * 2.6, 0, 0.0005, 0.006), 0, 0.4)
	return b


## Water pluck: koto-ish triangle pluck with a short upward "bloop" at the start.
func _water_pluck(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var f := freq * (1.0 + 0.5 * exp(-t / 0.012))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.002, 1.0) * exp(-t / 0.14)
		var rel := samples - i
		if rel < 150:
			e *= float(rel) / 150.0
		b[i] = (Synth.osc(2, ph) * 0.7 + sin(TAU * ph) * 0.3) * e
	return b


## Shakuhachi-ish: sine + 2nd/3rd partial, delayed vibrato, breath noise, "muraiki" attack chiff.
func _shaku(freq: float, samples: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 400)
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var lp := 0.0
	for i in samples:
		var t := float(i) / R
		var vib := 0.012 * minf(maxf(t - 0.15, 0.0) / 0.2, 1.0) * sin(TAU * 5.2 * t)
		var f := freq * (1.0 - 0.03 * exp(-t / 0.04) + vib)
		ph = fmod(ph + f / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.05, 1.0)
		var rel := samples - i
		if rel < 600:
			e *= float(rel) / 600.0
		var breath := lp * (0.35 * exp(-t / 0.06) + 0.08)
		b[i] = (sin(TAU * ph) + sin(TAU * 2.0 * ph) * 0.18 + sin(TAU * 3.0 * ph) * 0.06 + breath) * e
	return b


## Whale suction loop: low roaring intake + swirling whirlpool band + gurgles (seamless).
func _suck_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var swirl := roundf(6.0 * loop_s)   # whole cycles per loop
	var lp := 0.0
	var lp2 := 0.0
	var bp_y1 := 0.0
	var bp_y2 := 0.0
	var hum := roundf(46.0 * loop_s) / loop_s
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.05
		lp2 += (lp - lp2) * 0.05
		# swirling resonant band 350..900 Hz
		var fc := 600.0 + 280.0 * sin(TAU * swirl * k)
		var r := 0.985
		var a1 := 2.0 * r * cos(TAU * fc / R)
		var y := w * 0.05 + a1 * bp_y1 - r * r * bp_y2
		bp_y2 = bp_y1
		bp_y1 = y
		out[i] += lp2 * 5.0 + y * 0.9 + sin(TAU * hum * t) * 0.18 * (0.8 + 0.2 * sin(TAU * 3.0 * k))
	for g in 9:
		var at := int(rng.randf_range(0.0, float(n)))
		var fb := rng.randf_range(120.0, 260.0)
		Synth.mix_wrap(out, Synth.sweep(0.09, fb, fb * 2.4, 0, 0.004, 0.035), at, 0.25)


## Arena ambience: breathing wind, a slowly beating cafeteria-fridge hum, distant echoed
## hiccups and bubbles. Everything wraps around, so the loop is seamless.
func _ambient_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	## Kueche: Dunstabzug (fan rush + blade hum), Brutzeln aus Pfannen (swelling sizzle + crackle), Geschirr
	## (plate clinks, cutlery rattles, one stack clatter), plus the distant hiccups + bubbles of the old bed.
	## All LFOs whole cycles per loop, one-shots mix_wrap -> seamless (loop_mode 2).
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	# Dunstabzug: steady low rush (two one-pole lowpasses) + blade-pass hum 96/192 Hz + faint motor whine
	var lp := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	var fb := roundf(96.0 * loop_s) / loop_s
	var fwh := roundf(1180.0 * loop_s) / loop_s
	for i in n:
		var ph := float(i) / n
		var t := float(i) / R
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.07
		lp2 += (lp - lp2) * 0.12
		lp3 += (lp2 - lp3) * 0.02   # ~70 Hz highpass: no sub rumble in the bed
		var sw := 0.9 + 0.1 * sin(TAU * 3.0 * ph + 0.4)
		out[i] += (lp2 - lp3) * 1.8 * sw
		out[i] += (sin(TAU * fb * t) * 0.022 + sin(TAU * 2.0 * fb * t) * 0.014 + sin(TAU * fwh * t) * 0.0025) * sw
	# Brutzeln: highpassed hiss swelling twice per loop (pans being stirred) + crackle grains + fat spits
	var prev := 0.0
	var hl := 0.0
	for i in n:
		var ph := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		hl += (hp - hl) * 0.45
		out[i] += hl * 0.07 * (0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * 2.0 * ph + 1.1), 2.0))
	for c in 180:
		var ph := rng.randf()
		var g := 0.5 + 0.5 * pow(0.5 + 0.5 * sin(TAU * 2.0 * ph + 1.1), 2.0)
		Synth.mix_wrap(out, Synth.noise(0.005, 0.0002, 0.0012, 1.0, rng), int(ph * n), rng.randf_range(0.05, 0.16) * g)
	for sp in 8:
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.04, 0.001, 0.012, 1.0, rng), 2800.0, 1700.0, 1500.0), rng.randi_range(0, n - 1), 0.12)
	# Geschirr: ceramic clinks (inharmonic pair), cutlery rattles, one stack clatter - all a bit away (soft)
	for k in 6:
		Synth.mix_wrap(out, _plate_clink(rng), int(rng.randf_range(0.0, loop_s) * R), rng.randf_range(0.05, 0.09))
	for k in 3:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		for q in rng.randi_range(3, 5):
			Synth.mix_wrap(out, _tink(rng, q % 2 == 0), at + int(q * rng.randf_range(0.03, 0.07) * R), 0.03)
	var st_at := int(rng.randf_range(0.0, loop_s) * R)
	for q in 8:
		Synth.mix_wrap(out, _plate_clink(rng), st_at + int(q * rng.randf_range(0.025, 0.05) * R), 0.07 * (1.0 - q / 10.0))
	# distant hiccups: muffled, with two quiet echoes (the game's signature, kept from the old bed)
	for k in 4:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		var fh := rng.randf_range(350.0, 650.0)
		var hic := Synth.sweep(0.09, fh, fh * rng.randf_range(1.8, 2.6), 1, 0.003, 0.035, 0.3)
		hic = Synth.resonate(hic, 900.0, 900.0, 600.0)
		Synth.normalize(hic, 1.0)
		var g := rng.randf_range(0.1, 0.16)
		Synth.mix_wrap(out, hic, at, g)
		Synth.mix_wrap(out, hic, at + int(0.23 * R), g * 0.35)
		Synth.mix_wrap(out, hic, at + int(0.47 * R), g * 0.12)
	# bubbles (blubb) from the stock pots
	for k in 5:
		var at := int(rng.randf_range(0.0, loop_s) * R)
		for q in rng.randi_range(2, 4):
			var fbb := rng.randf_range(250.0, 500.0)
			Synth.mix_wrap(out, Synth.sweep(0.06, fbb, fbb * 2.2, 0, 0.003, 0.02), at + int(q * rng.randf_range(0.05, 0.1) * R), 0.1)


## Loop seam: filtered-noise state does not wrap -> a small step at the loop point (click). Spread the
## mismatch (predicted next sample vs. the loop start) as a 30 ms ramp over the loop's tail.
func _seam_fix(out: PackedFloat32Array) -> void:
	var n := out.size()
	var k := mini(int(0.03 * Synth.RATE), n / 4)
	if n < 4 or k < 2:
		return
	var want_last := out[0] - (out[1] - out[0])
	var d := want_last - out[n - 1]
	for j in k:
		var x := float(j + 1) / k
		out[n - k + j] += d * x * x * (3.0 - 2.0 * x)


## Ceramic plate clink: two inharmonic partials, short, slightly dull (distance).
func _plate_clink(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.18)
	var f := rng.randf_range(2100.0, 3300.0)
	var r2 := rng.randf_range(1.38, 1.62)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * f * t) + 0.5 * sin(TAU * f * r2 * t) + 0.25 * sin(TAU * f * 2.71 * t)) * exp(-t / 0.035) * minf(t / 0.0004, 1.0)
	Synth.mix_into(b, Synth.noise(0.01, 0.0002, 0.003, 1.0, rng), 0, 0.3)
	return b


## Distant charcoal grill fire: low breathing roar + sparse lowpassed pops/crackles (night market).
func _fire_far(out: PackedFloat32Array, rng: RandomNumberGenerator, gain: float) -> void:
	var R := Synth.RATE
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	for i in n:
		var ph := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.025
		lp2 += (lp - lp2) * 0.05
		lp3 += (lp2 - lp3) * 0.008
		out[i] += (lp2 - lp3) * 3.5 * gain * (0.7 + 0.3 * sin(TAU * 3.0 * ph + 2.0)) * (0.85 + 0.15 * sin(TAU * 7.0 * ph))
	for c in 140:
		var pop := Synth.resonate(Synth.noise(0.012, 0.0003, 0.004, 1.0, rng), rng.randf_range(700.0, 1600.0), 900.0, 700.0)
		Synth.mix_wrap(out, pop, rng.randi_range(0, n - 1), rng.randf_range(0.15, 0.5) * gain)
	for c in 5:   # bigger log snaps
		Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 1100.0, 600.0, 900.0), rng.randi_range(0, n - 1), 0.6 * gain)


## Overheat steam loop: hissing (high-passed noise) with puffs pulsing ~4 Hz.
## Pulse/flutter rates are whole cycles per loop -> seamless; pitch_scale speeds it up.
func _steam_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var loop_s := float(n) / Synth.RATE
	var pulse := roundf(4.0 * loop_s) / loop_s
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev
		prev = w
		lp += (hp - lp) * 0.5
		var puff := 0.55 + 0.45 * pow(0.5 + 0.5 * sin(TAU * pulse * t), 2.0)
		out[i] = lp * puff


## Overheat kettle loop: whistle with vibrato + alarm beeps twice per second.
func _kettle_bed(out: PackedFloat32Array, _rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var f := roundf(2400.0 * loop_s) / loop_s
	var vib := roundf(6.0 * loop_s) / loop_s
	var ph := 0.0
	for i in n:
		var t := float(i) / R
		ph = fmod(ph + f * (1.0 + 0.012 * sin(TAU * vib * t)) / R, 1.0)
		out[i] = (sin(TAU * ph) + 0.35 * sin(TAU * 2.0 * ph)) * 0.25
	var beeps := int(roundf(2.0 * loop_s))
	for k in beeps:
		var at := int(float(k) / beeps * n)
		Synth.mix_wrap(out, _chip_note(1050.0, int(0.08 * R), 1, 0.5, false), at, 0.6)


## Burp mole dazed loop: cartoon birdies circling (tweets panning in/out via level) + soft whimper.
## All periodic parts have whole cycles per loop; events are wrap-mixed -> seamless.
func _dazed_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var circ := roundf(1.5 * loop_s) / loop_s   # "circling" level LFO
	var tweets := 10
	for k in tweets:
		var at := int(float(k) / tweets * n + rng.randf_range(-0.03, 0.03) * R)
		var fb := rng.randf_range(2600.0, 3600.0)
		var tw := Synth.sweep(0.07, fb, fb * rng.randf_range(1.25, 1.5), 0, 0.004, 0.05)
		var tw2 := Synth.sweep(0.05, fb * 1.3, fb * 0.95, 0, 0.003, 0.035)
		var lvl := 0.5 + 0.5 * sin(TAU * circ * float(at) / R)
		Synth.mix_wrap(out, tw, at, 0.25 + 0.35 * lvl)
		Synth.mix_wrap(out, tw2, at + int(0.075 * R), 0.2 + 0.3 * lvl)
	# whimper: two soft falling "mmh" moans per loop
	for k in 2:
		var at := int((0.2 + 0.5 * k) * n)
		var w := Synth.sweep(0.45, rng.randf_range(520.0, 600.0), 380.0, 2, 0.08, 0.3)
		var wv := Synth.resonate(w, 700.0, 500.0, 200.0)
		Synth.mix_wrap(out, wv, at, 0.35)
	# faint "spinning" whistle, whole cycles
	var f := roundf(1500.0 * loop_s) / loop_s
	var wob := roundf(3.0 * loop_s) / loop_s
	for i in n:
		var t := float(i) / R
		out[i] += sin(TAU * f * t + 3.0 * sin(TAU * wob * t)) * 0.025


## Heat layer, one bar: shaker 16ths, cowbell on son clave, conga slaps, mariachi chip trumpets
## (thirds-doubled stabs in bars 1/5, fast runs + vibrato hold as fills in bars 3/7).
func _heat_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, r: int, third: int, rng: RandomNumberGenerator) -> void:
	var clave := [0, 3, 6, 10, 12]
	for st in 16:
		var at := bar_off + st * STEP
		Synth.mix_wrap(out, _shaker(rng), at, (0.07 if st % 4 == 2 else 0.04) * HEAT_GAIN)
		if st in clave:
			Synth.mix_wrap(out, _cowbell(st == 0), at, (0.14) * HEAT_GAIN)
		if st == 7 or st == 15:
			Synth.mix_wrap(out, Synth.sweep(0.09, 340.0, 270.0, 0, 0.002, 0.05), at, (0.22) * HEAT_GAIN)
		if st == 14:
			Synth.mix_wrap(out, Synth.sweep(0.12, 210.0, 175.0, 0, 0.002, 0.07), at, (0.22) * HEAT_GAIN)
	var tones := [r + 24, r + 24 + third, r + 31, r + 36, r + 36 + third, r + 43]
	if bar == 1 or bar == 5:
		for st in [10, 11, 14]:
			var len: int = STEP - 200 if st != 14 else STEP * 2 - 200
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[3]), len), bar_off + st * STEP, (0.13) * HEAT_GAIN)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[2]), len), bar_off + st * STEP, (0.09) * HEAT_GAIN)
	elif bar == 3 or bar == 7:
		for k in 6:
			var st: int = 8 + k
			var hn: int = tones[maxi(k - 1, 0)] - (12 if k == 0 else 0)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[k]), STEP - 150), bar_off + st * STEP, (0.12) * HEAT_GAIN)
			Synth.mix_wrap(out, _trumpet(Synth.midi_hz(hn), STEP - 150), bar_off + st * STEP, (0.07) * HEAT_GAIN)
		Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[5]), STEP * 2 - 100, true), bar_off + 14 * STEP, (0.14) * HEAT_GAIN)
		Synth.mix_wrap(out, _trumpet(Synth.midi_hz(tones[4]), STEP * 2 - 100, true), bar_off + 14 * STEP, (0.09) * HEAT_GAIN)


func _song_rhythm(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, kind: String, roots: Array, minor: Array, tr: int = 0) -> void:
	var rh := RandomNumberGenerator.new()
	rh.seed = 404 if kind == CHILI_STEM else 505
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = int(roots[bar]) + tr
		var third := 3 if bool(minor[bar]) else 4
		if kind == CHILI_STEM:
			_chili_bar(out, STEP, bar, bar_off, rh)
		else:
			_water_bar(out, STEP, bar, bar_off, r, third, rh)


## Chili rhythm (bongo / guiro / shaker). Mid-high only (high-passed ~180 Hz) so it stays in the bass budget
## next to fight/heat/miniboss layers. Intensity is applied at runtime by player count.
func _chili_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, rng: RandomNumberGenerator) -> void:
	var g := RHYTHM_GAIN
	for st in 16:
		var at := bar_off + st * STEP
		Synth.mix_wrap(out, _shaker(rng), at, (0.05 if st % 4 == 2 else 0.028) * g)
		if st == 0 or st == 10:
			Synth.mix_wrap(out, _bongo(false, rng), at, 0.16 * g)
		if st == 3 or st == 6 or st == 8 or st == 14:
			Synth.mix_wrap(out, _bongo(true, rng), at, 0.13 * g)
		if st == 4 or st == 12:
			Synth.mix_wrap(out, _guiro(st == 12, rng), at, 0.11 * g)
	if bar == 3 or bar == 7:
		Synth.mix_wrap(out, _guiro(true, rng), bar_off + 7 * STEP, 0.13 * g)


## Water / Gurke rhythm: drippy pluck + marimba 16ths on chord tones at r+24 and above (no bass).
func _water_bar(out: PackedFloat32Array, STEP: int, bar: int, bar_off: int, r: int, third: int, _rng: RandomNumberGenerator) -> void:
	var g := RHYTHM_GAIN
	var degs := [0, third, 7, 12, third + 12, 19]
	var pat := [0, -1, 2, 0, 1, -1, 4, 2, 0, -1, 3, 1, 2, -1, 5, 3]
	for st in 16:
		var at := bar_off + st * STEP
		var ix: int = int(pat[st])
		if ix < 0:
			if st % 4 == 3:
				Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(float(r + 36 + (7 if st == 15 else 12))), STEP), at, 0.045 * g)
			continue
		var n: int = r + 24 + int(degs[ix % degs.size()])
		if st % 4 == 0:
			Synth.mix_wrap(out, _marimba(Synth.midi_hz(float(n)), STEP * 2), at, 0.10 * g)
		else:
			Synth.mix_wrap(out, _water_pluck(Synth.midi_hz(float(n)), STEP * 2), at, 0.07 * g)


func _hp(b: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * hz / float(Synth.RATE))
	var lp := 0.0
	for i in b.size():
		lp += (b[i] - lp) * a
		b[i] -= lp
	return b


## Open (high) or closed (low) bongo: mid tom + wood click, high-passed so it doesn't eat the bass budget.
func _bongo(high: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var f0 := 420.0 if high else 270.0
	var b := Synth.sweep(0.11 if high else 0.14, f0 * rng.randf_range(0.97, 1.04), f0 * 0.72, 0, 0.001, 0.045)
	Synth.mix_into(b, Synth.noise(0.02, 0.0004, 0.006, 0.55, rng), 0, 0.35)
	b[0] += 0.4 if high else 0.28
	return _hp(b, 180.0)


## Guiro scrape: amplitude-rippled mid-high noise. `long` = slightly longer rasp.
func _guiro(long: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur := 0.14 if long else 0.08
	var b := Synth.noise(dur, 0.004, dur * 0.55, 0.75, rng)
	var rate := 28.0 if long else 36.0
	for i in b.size():
		var t := float(i) / float(Synth.RATE)
		b[i] *= 0.55 + 0.45 * absf(sin(TAU * rate * t))
	return _hp(b, 400.0)


## Soft wooden marimba: fundamental + inharmonic partials, mid register, short decay.
func _marimba(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	samples = maxi(samples, 200)
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq / R, 1.0)
		ph2 = fmod(ph2 + freq * 3.95 / R, 1.0)
		ph3 = fmod(ph3 + freq * 9.2 / R, 1.0)
		var e := minf(t / 0.003, 1.0) * exp(-t / 0.16)
		var rel := samples - i
		if rel < 200:
			e *= float(rel) / 200.0
		b[i] = (sin(TAU * ph) + 0.28 * sin(TAU * ph2) + 0.1 * sin(TAU * ph3)) * e
	return _hp(b, 160.0)


func _shaker(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.noise(0.05, 0.006, 0.025, 1.0, rng)
	var prev := 0.0
	for i in b.size():
		var x := b[i]
		b[i] = x - prev
		prev = x
	return b


func _cowbell(accent: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(0.12 * R)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var t := float(i) / R
		var e := exp(-t / (0.05 if accent else 0.035))
		b[i] = (Synth.osc(1, fmod(t * 587.0, 1.0), 0.5, 587.0 / Synth.RATE) + Synth.osc(1, fmod(t * 845.0, 1.0), 0.5, 845.0 / Synth.RATE)) * 0.5 * e
	return b


## Chiptune mariachi trumpet: bright pulse/saw blend, quick swell, vibrato (stronger when `hold`).
func _trumpet(freq: float, samples: int, hold: bool = false) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var vib := (0.012 + (0.02 * minf(t / 0.15, 1.0) if hold else 0.0)) * sin(TAU * 6.5 * t)
		var f := freq * (1.0 + vib) * (1.0 - 0.04 * exp(-t / 0.015))   # little lip "scoop"
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.008, 1.0) * (0.85 + 0.15 * exp(-t / 0.04))
		var rel := samples - i
		if rel < 250:
			e *= float(rel) / 250.0
		b[i] = (Synth.osc(1, ph, 0.33, f / R) * 0.6 + Synth.osc(3, ph, 0.5, f / R) * 0.4) * e
	return b


## Frost status loop: ice crackle + cold wind + teeth chattering (twice per loop).
## Whole-cycle LFOs + wrap-mixed events -> seamless; pitch per player via pitch_scale at runtime.
func _frost_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var loop_s := float(n) / R
	var lp := 0.0
	var lp2 := 0.0
	var gust := roundf(0.75 * loop_s) / loop_s
	for i in n:   # wind
		var t := float(i) / R
		var c := 0.06 + 0.05 * (0.5 + 0.5 * sin(TAU * gust * t))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * c
		lp2 += (lp - lp2) * 0.5
		out[i] += (lp - lp2) * 1.6 * (0.5 + 0.5 * sin(TAU * gust * t + 1.0))
	for k in 40:  # crackle
		Synth.mix_wrap(out, _hat(rng, rng.randf_range(0.0015, 0.004)), int(rng.randf_range(0.0, 1.0) * n), rng.randf_range(0.08, 0.25))
	for burst in 2:   # teeth: ~14 Hz clicks for 0.45 s
		var at := int((0.15 + 0.5 * burst) * n)
		for c in 6:
			var click := Synth.resonate(Synth.noise(0.012, 0.0003, 0.003, 0.9, rng), 1900.0, 1700.0, 250.0)
			Synth.mix_wrap(out, click, at + int(c * R / 14.0), 3.0)
	for k in 3:   # glints
		Synth.mix_wrap(out, _bell(rng.randf_range(3000.0, 4200.0), 0.25, 0.06), int(rng.randf_range(0.0, 1.0) * n), 0.1)


func _chip_note(freq: float, samples: int, wave: int, duty: float, hic: bool) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		var f := freq
		if hic and t < 0.018:
			f = freq * 2.0          # the "hic" blip
		f *= 1.0 + 0.006 * sin(TAU * 6.0 * t)
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.003, 1.0) * (1.0 - 0.5 * float(i) / samples)
		var rel := samples - i
		if rel < 200:
			e *= float(rel) / 200.0
		b[i] = Synth.osc(wave, ph, duty, f / R) * e
	return b


func _kick() -> PackedFloat32Array:
	return Synth.sweep(0.12, 160.0, 45.0, 0, 0.001, 0.05)


func _snare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := Synth.noise(0.1, 0.001, 0.035, 0.7, rng)
	Synth.mix_into(b, Synth.sweep(0.05, 260.0, 180.0, 2, 0.001, 0.02), 0, 0.5)
	return b


func _hat(rng: RandomNumberGenerator, decay: float) -> PackedFloat32Array:
	var b := Synth.noise(decay * 4.0, 0.0005, decay, 1.0, rng)
	var prev := 0.0
	for i in b.size():   # crude highpass
		var x := b[i]
		b[i] = x - prev
		prev = x
	return b


## ---- arena change stingers ------------------------------------------------------
## One bar of the target arena's music (same key A minor + stage transpose, same tempo:
## v = endless stage 0..6, STEP of the target track) + ring-out tail; played on the bar
## line where the new track starts. kueche: chip fanfare, nachtmarkt: wok + pipa run + erhu,
## eisdiele: celesta glissando + glockenspiel + waffle crack.
func _stinger_step(family: String, v: int) -> int:
	var k := "fight" if family == "kueche" and v == 0 else ("endless_s%d" % v if family == "kueche" else family + "_s%d" % v)
	return int(MUSIC_TRACKS.get(k, 2000))


func _gen_arena_kueche(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("kueche", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.35)
	var r := 45 + v
	var run := [r + 24, r + 27, r + 31, r + 36, r + 39, r + 43, r + 48, r + 43]
	for s in 8:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(run[s]), STEP - 120, 1, 0.25, false), s * STEP, 0.26 if s % 2 == 0 else 0.2)
	for s in [0, 4, 8]:
		Synth.mix_into(b, _kick(), s * STEP, 0.7)
	Synth.mix_into(b, _snare(rng), 6 * STEP, 0.25)
	Synth.mix_into(b, _snare(rng), 7 * STEP, 0.32)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.9, rng), 0, 0.14)   # crash
	# bass: root on 1, octave pickup, final root on 9
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 4 - 250, 2, 0.5, false), 0, 0.42)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r), STEP * 2 - 250, 2, 0.5, false), 4 * STEP, 0.35)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.45)
	# final A-minor stab with the hic blip, then a cheeky high hiccup on the "and" of 4
	for n in [r + 24, r + 27, r + 31, r + 36]:
		Synth.mix_into(b, _chip_note(Synth.midi_hz(n), STEP * 6, 1, 0.5, n == r + 36), 8 * STEP, 0.16)
	Synth.mix_into(b, Synth.sweep(0.07, 520.0, 1500.0, 1, 0.002, 0.03, 0.3), 14 * STEP, 0.35)
	return b


func _gen_arena_nachtmarkt(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("night", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.4)
	var r := 45 + v
	Synth.mix_into(b, _wok(rng), 0, 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 12), 1.4, 0.7), 0, 0.22)   # gong-ish low bell
	Synth.mix_into(b, _kick(), 0, 0.6)
	var pent := [0, 3, 5, 7, 10, 12, 15, 17]   # A minor pentatonic run
	for s in 8:
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(r + 24 + pent[s]), STEP * 2), s * STEP, 0.28)
		if s % 2 == 0:
			Synth.mix_into(b, _shaker(rng), s * STEP, 0.1)
	Synth.mix_into(b, _woodblock(true), 4 * STEP, 0.25)
	Synth.mix_into(b, _woodblock(false), 6 * STEP, 0.2)
	Synth.mix_into(b, _wok(rng), 8 * STEP, 0.35)
	Synth.mix_into(b, _kick(), 8 * STEP, 0.6)
	Synth.mix_into(b, _erhu(Synth.midi_hz(r + 24), Synth.midi_hz(r + 22), STEP * 8), 8 * STEP, 0.3)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 48), 0.8, 0.3), 8 * STEP, 0.09)   # lantern bell
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 55), 0.6, 0.25), 12 * STEP, 0.06)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.35)
	return b


func _gen_arena_eisdiele(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var STEP := _stinger_step("ice", v)
	var b := Synth.buf(16.0 * STEP / Synth.RATE + 0.5)
	var r := 45 + v
	var pent := [0, 3, 7, 10, 12, 15, 19, 22, 24, 27, 31, 36]   # glittering upward glissando (32nds)
	for i in pent.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(r + 36 + pent[i]), 0.5), i * STEP / 2, 0.16)
	for s in [0, 2, 4, 6, 8, 10, 12, 14]:
		Synth.mix_into(b, _tink(rng, s % 4 == 0), s * STEP, 0.12 if s % 4 == 0 else 0.08)
	Synth.mix_into(b, _kick(), 0, 0.45)
	Synth.mix_into(b, Synth.noise(6.0 * STEP / Synth.RATE, 6.0 * STEP / Synth.RATE, 0.03, 1.0, rng), 2 * STEP, 0.08)   # frost swell
	# landing on beat 3: glockenspiel A-minor chord + soft kick + bass, waffle-crack punchline
	for n in [r + 48, r + 51, r + 55, r + 60]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 1.1, 0.5), 8 * STEP, 0.1)
	Synth.mix_into(b, _celesta(Synth.midi_hz(r + 36), 1.0), 8 * STEP, 0.2)
	Synth.mix_into(b, _kick(), 8 * STEP, 0.5)
	Synth.mix_into(b, _chip_note(Synth.midi_hz(r - 12), STEP * 8, 2, 0.5, false), 8 * STEP, 0.3)
	Synth.mix_into(b, _waffle_crack(rng, 0.1), 13 * STEP, 0.45)
	return b


## ---- Eiskoenig mini boss (eisdiele W14/W29) ----------------------------------------
## Intro jingle (~2.6 s): celesta/glockenspiel fanfare in A minor + deep ice gong + frost shimmer.
func _gen_eiskoenig_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.7)
	var root := 57 + (2 if v == 1 else 0)
	var beat := 0.18
	var mel := [[0, 0, 1], [1, 3, 1], [2, 7, 1], [3, 12, 2], [5, 10, 1], [6, 12, 1], [7, 15, 3]]
	for m in mel:
		var at := int(int(m[0]) * beat * R)
		Synth.mix_into(b, _celesta(Synth.midi_hz(root + 12 + int(m[1])), 0.4 + 0.25 * int(m[2])), at, 0.32)
		Synth.mix_into(b, _bell(Synth.midi_hz(root + 24 + int(m[1])), 0.5, 0.25), at, 0.1)
	for k in 8:   # sleigh-ish tinks on the 8ths
		Synth.mix_into(b, _tink(rng, k % 2 == 0), int(k * beat * R), 0.12 if k % 2 == 0 else 0.07)
	Synth.mix_into(b, Synth.noise(1.2, 1.1, 0.04, 1.0, rng), 0, 0.07)   # frost swell into the gong
	var g_at := int(10 * beat * R)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 24), 0.9, 0.7), g_at, 0.75)   # deep ice gong (A1-ish)
	Synth.mix_into(b, _bell(Synth.midi_hz(root - 17) * 1.012, 0.9, 0.5), g_at, 0.3)
	Synth.mix_into(b, Synth.sweep(0.5, 70.0, 48.0, 0, 0.004, 0.25), g_at, 0.5)   # sub thump (budget: short)
	for n in [root + 24, root + 27, root + 31, root + 36]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.9, 0.45), g_at, 0.08)
	Synth.mix_into(b, _waffle_crack(rng, 0.14), g_at + int(0.05 * R), 0.35)
	return b


## Frost warning (~0.9 s): rising crystal clinks + howling wind.
func _gen_eiskoenig_frost_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.9
	var b := Synth.buf(dur)
	var n := b.size()
	var ph := 0.0
	var wind := Synth.noise(dur, dur * 0.8, 0.08, 1.0, rng)
	var howl := Synth.resonate(wind, 500.0 + 60.0 * v, 1700.0 + 100.0 * v, 250.0)
	Synth.mix_into(b, howl, 0, 1.2)
	for i in n:   # whistling partial on top of the wind
		var t := float(i) / R
		ph = fmod(ph + (700.0 + 1100.0 * t / dur) * (1.0 + 0.01 * sin(TAU * 6.0 * t)) / R, 1.0)
		b[i] += sin(TAU * ph) * 0.12 * (t / dur) * minf(float(n - i) / (0.05 * R), 1.0)
	for k in 9:   # rising clinks, accelerating
		var t_at := dur * (1.0 - pow(0.78, k + 1)) * 1.05
		Synth.mix_into(b, _celesta(Synth.midi_hz(81 + k * 2 + v), 0.25), int(minf(t_at, dur - 0.2) * R), 0.2 + 0.03 * k)
	return b


## Frost wave (~1.1 s): whoosh + spreading ice crackle, low "frrmp" kept short (bass budget).
func _gen_eiskoenig_frost(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.15)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.02, 0.25, 1.0, rng), 2400.0, 500.0, 900.0), 0, 1.0)   # whoosh down
	Synth.mix_into(b, Synth.sweep(0.25, 95.0 + 5.0 * v, 50.0, 0, 0.003, 0.1), 0, 0.55)
	var c := int(0.05 * R)
	var end := int(1.05 * R)
	while c < end:   # crackle spreading, getting sparser
		var x := float(c) / end
		Synth.mix_into(b, Synth.noise(0.004, 0.0001, 0.0012, 1.0, rng), c, rng.randf_range(0.25, 0.7) * (1.0 - x * 0.7))
		if rng.randf() < 0.15:
			Synth.mix_into(b, _tink(rng, false), c, 0.12)
		c += int(rng.randf_range(0.004, 0.012 + 0.03 * x) * R)
	var frz := Synth.resonate(Synth.noise(0.9, 0.05, 0.4, 1.0, rng), 5200.0, 6800.0, 2000.0)
	Synth.mix_into(b, frz, int(0.1 * R), 0.35)
	return b


## Ice chunk throw: grunt-less heave whoosh + tumbling clink.
func _gen_eiskoenig_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.42, 0.06, 0.15, 1.0, rng), 450.0, 1900.0 + 150.0 * v, 650.0)
	for k in 3:
		Synth.mix_into(b, _tink(rng, k == 0), int((0.12 + 0.08 * k) * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.12, 180.0, 90.0, 0, 0.002, 0.05), 0, 0.35)
	return b


## Hit: glassy knock (short, many per second -> throttled at runtime).
func _gen_eiskoenig_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.25)
	var f := 1500.0 + 260.0 * v
	Synth.mix_into(b, _bell(f, 0.22, 0.06), 0, 0.55)
	Synth.mix_into(b, _bell(f * 1.53, 0.15, 0.04), 0, 0.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0003, 0.012, 1.0, rng), 3800.0, 2500.0, 1500.0), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.1, 210.0 + 20.0 * v, 110.0, 0, 0.001, 0.035), 0, 0.4)
	return b


## Defeated (~2 s): big shatter, glass shards raining, then melting drips.
func _gen_eiskoenig_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	Synth.mix_into(b, Synth.sweep(0.35, 120.0 + 10.0 * v, 40.0, 0, 0.002, 0.14), 0, 0.8)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.001, 0.12, 1.0, rng), 3500.0, 1800.0, 2500.0), 0, 1.0)   # shatter
	for k in 22:   # shards
		var at := int(rng.randf_range(0.02, 0.8) * R)
		Synth.mix_into(b, _bell(rng.randf_range(2600.0, 6200.0), 0.18, 0.04), at, rng.randf_range(0.08, 0.22))
	for k in 5:   # melting drips (water pluck bloops, slowing down)
		var at := int((1.0 + 0.2 * k + 0.03 * k * k) * R)
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(76 - k * 2 + v), int(0.18 * R)), mini(at, b.size() - int(0.2 * R)), 0.35 - 0.04 * k)
	return b


## ---- Suppenkasper mini boss (kueche W4/W19) -------------------------------------------
## Pot lid: inharmonic metal partials + wobble (lid rocking) + clatter noise.
func _pot_lid(rng: RandomNumberGenerator, f0: float, dur: float = 0.7, wob: float = 9.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	for pt in [[1.0, 1.0], [2.31, 0.6], [3.87, 0.4], [5.62, 0.25], [7.1, 0.15]]:
		var f: float = f0 * float(pt[0])
		if f > R * 0.45:
			continue
		for i in b.size():
			var t := float(i) / R
			b[i] += sin(TAU * f * t) * float(pt[1]) * exp(-t / (dur * 0.35 / sqrt(float(pt[0])))) * (0.7 + 0.3 * sin(TAU * wob * t))
	Synth.mix_into(b, Synth.noise(0.04, 0.0003, 0.012, 1.0, rng), 0, 0.8)
	return b


func _tuba(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq * (1.0 - 0.03 * exp(-t / 0.02)) / R, 1.0)
		var e := minf(t / 0.025, 1.0) * (0.8 + 0.2 * exp(-t / 0.08))
		var rel := samples - i
		if rel < 300:
			e *= float(rel) / 300.0
		b[i] = (Synth.osc(2, ph) * 0.65 + Synth.osc(1, ph, 0.4, freq * (1.0 - 0.03 * exp(-t / 0.02)) / R) * 0.2 + sin(TAU * ph) * 0.4) * e
	return Synth.resonate(b, 300.0, 300.0, 400.0)


func _bassoon(freq: float, samples: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	for i in samples:
		var t := float(i) / R
		ph = fmod(ph + freq * (1.0 + 0.008 * sin(TAU * 5.0 * t) * minf(t / 0.2, 1.0)) / R, 1.0)
		var e := minf(t / 0.03, 1.0)
		var rel := samples - i
		if rel < 300:
			e *= float(rel) / 300.0
		b[i] = Synth.osc(1, ph, 0.18, freq * (1.0 + 0.008 * sin(TAU * 5.0 * t) * minf(t / 0.2, 1.0)) / R) * e
	var a := Synth.resonate(b, 480.0, 480.0, 160.0)
	var c := Synth.resonate(b, 1150.0, 1150.0, 300.0)
	for i in samples:
		b[i] = a[i] + c[i] * 0.4 + b[i] * 0.05
	return b


func _bubble(rng: RandomNumberGenerator, lo: float, hi: float) -> PackedFloat32Array:
	var f := rng.randf_range(lo, hi)
	return Synth.sweep(rng.randf_range(0.03, 0.06), f, f * rng.randf_range(1.6, 2.4), 0, 0.002, 0.018)


## Intro jingle (~2.5 s): pot-lid crash, oompah tuba + bassoon tune (A minor, v1 D), lid "cymbal" finale.
func _gen_suppenkasper_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.6)
	var root := 45 + (5 if v == 1 else 0)
	var beat := 0.2
	Synth.mix_into(b, _pot_lid(rng, 640.0, 0.5, 14.0), 0, 0.5)
	Synth.mix_into(b, _pot_lid(rng, 590.0, 0.4, 11.0), int(0.1 * R), 0.35)
	var tune := [[1, 12, 1], [2, 15, 1], [3, 19, 1], [4, 17, 1], [5, 15, 1], [6, 14, 1], [7, 12, 2]]
	for m in tune:   # bassoon, slightly cheeky
		Synth.mix_into(b, _bassoon(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 150), int(int(m[0]) * beat * R), 0.4)
	for k in 9:   # tuba oom-pah
		var at := int(k * beat * R)
		if k % 2 == 0:
			Synth.mix_into(b, _tuba(Synth.midi_hz(root - 12 + (7 if k % 4 == 2 else 0)), int(beat * R * 0.85)), at, 0.55)
			Synth.mix_into(b, _kick(), at, 0.3)
		else:
			Synth.mix_into(b, _pot_lid(rng, 1300.0, 0.12, 0.0), at, 0.12)   # tin "pah"
	var f_at := int(9 * beat * R)
	Synth.mix_into(b, _tuba(Synth.midi_hz(root - 12), int(0.6 * R)), f_at, 0.6)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(root + 12), int(0.6 * R)), f_at, 0.35)
	Synth.mix_into(b, _pot_lid(rng, 520.0, 0.75, 7.0), f_at, 0.6)
	for k in 4:   # lid rattle tail
		Synth.mix_into(b, _pot_lid(rng, 700.0 + 40.0 * k, 0.1, 0.0), f_at + int((0.35 + 0.09 * k) * R), 0.18 - 0.03 * k)
	return b


## Ladle throw: swing whoosh + soup slosh in the ladle.
func _gen_suppenkasper_throw(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.resonate(Synth.noise(0.4, 0.07, 0.14, 1.0, rng), 380.0, 1500.0 + 150.0 * v, 600.0)
	for k in 6:
		Synth.mix_into(b, _bubble(rng, 250.0, 500.0), int(rng.randf_range(0.02, 0.25) * R), 0.25)
	Synth.mix_into(b, _pot_lid(rng, 1100.0 + 80.0 * v, 0.12, 0.0), 0, 0.15)   # ladle tink on the rim
	return b


## Soup splash: wet splat + bubbly droplets.
func _gen_suppenkasper_splash(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.22, 0.001, 0.06, 1.0, rng), 900.0 + 100.0 * v, 380.0, 700.0), 0, 1.2)
	Synth.mix_into(b, Synth.sweep(0.1, 140.0, 70.0, 0, 0.002, 0.04), 0, 0.35)
	for k in 12:
		Synth.mix_into(b, _bubble(rng, 400.0, 1100.0), int(rng.randf_range(0.03, 0.45) * R), rng.randf_range(0.1, 0.3))
	return b


## Pot starts to boil (~1.0 s): bubbles get faster/higher, lid rattles, hiss rises.
func _gen_suppenkasper_steam_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.0
	var b := Synth.buf(dur)
	var t := 0.0
	while t < dur - 0.08:
		var x := t / dur
		Synth.mix_into(b, _bubble(rng, 180.0 + 500.0 * x, 300.0 + 800.0 * x), int(t * R), 0.2 + 0.2 * x)
		t += lerpf(0.11, 0.025, x) * rng.randf_range(0.7, 1.3)
	t = 0.35
	while t < dur - 0.06:   # lid rattle accelerating
		Synth.mix_into(b, _pot_lid(rng, 760.0 + 30.0 * v, 0.06, 0.0), int(t * R), 0.12 + 0.12 * (t / dur))
		t += lerpf(0.12, 0.04, t / dur)
	Synth.mix_into(b, Synth.resonate(Synth.noise(dur, dur * 0.9, 0.05, 1.0, rng), 2500.0, 6000.0, 2500.0), 0, 0.5)
	return b


## Steam blast (~0.9 s): lid pop + high hissing jet (little bass).
func _gen_suppenkasper_steam(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, _pot_lid(rng, 820.0 + 40.0 * v, 0.3, 18.0), 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.01, 0.35, 1.0, rng), 6500.0, 3800.0 + 300.0 * v, 3000.0), int(0.02 * R), 1.1)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.005, 0.15, 1.0, rng), 1200.0, 700.0, 800.0), 0, 0.4)   # whoosh body
	return b


## Hit: tinny pot bonk.
func _gen_suppenkasper_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _pot_lid(rng, 420.0 + 70.0 * v, 0.22, 0.0)
	Synth.mix_into(b, Synth.sweep(0.1, 190.0 + 15.0 * v, 100.0, 0, 0.001, 0.035), 0, 0.5)
	return b


## Defeat (~2.3 s): pot tips over (big clang), soup glugs out, lid rolls/spins out (Euler-disk rattle).
func _gen_suppenkasper_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	Synth.mix_into(b, _pot_lid(rng, 300.0 + 20.0 * v, 0.9, 5.0), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.3, 110.0, 45.0, 0, 0.002, 0.12), 0, 0.6)
	for k in 7:   # glug glug, getting lower
		var at := int((0.2 + 0.13 * k) * R)
		var f := 260.0 - 18.0 * k + 10.0 * v
		Synth.mix_into(b, Synth.sweep(0.09, f, f * 1.8, 0, 0.004, 0.035), at, 0.45)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.003, 0.02, 0.8, rng), 500.0, 350.0, 300.0), at, 0.3)
	var t := 1.05
	var gap := 0.11
	while t < 2.3:   # lid spinning out: rattles faster and softer, then a final clack
		var x := (t - 1.05) / 1.25
		Synth.mix_into(b, _pot_lid(rng, 900.0 + 300.0 * x, 0.05, 0.0), int(t * R), 0.3 * (1.0 - 0.7 * x))
		gap *= 0.86
		t += maxf(gap, 0.012)
	Synth.mix_into(b, _pot_lid(rng, 1000.0, 0.15, 0.0), int(2.25 * R), 0.25)
	return b


## Steam zone loop: seamless hiss with whole-loop swell + simmer bubbles (wrap-mixed, highpassed bass).
func _hiss_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var prev := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var w := rng.randf_range(-1.0, 1.0)
		var hp := w - prev   # high-passed white: steam, no bass
		prev = w
		lp += (hp - lp) * 0.45
		out[i] += lp * 0.5 * (0.75 + 0.25 * sin(TAU * 2.0 * k))
	for c in 40:
		Synth.mix_wrap(out, _bubble(rng, 220.0, 600.0), rng.randi_range(0, n - 1), rng.randf_range(0.08, 0.22))
	for c in 6:
		Synth.mix_wrap(out, _pot_lid(rng, 780.0, 0.05, 0.0), rng.randi_range(0, n - 1), 0.06)


## ---- Zuckerwatte-Zausel mini boss (nachtmarkt W8/W23) ---------------------------------
## Calliope pipe: breathy square-ish pipe + octave, steam tremolo and a slightly wild vibrato.
func _calliope(freq: float, samples: int, seed_v: int = 1) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := PackedFloat32Array()
	b.resize(samples)
	var ph := 0.0
	var ph2 := 0.0
	var nz := 0.0
	var sv := seed_v
	for i in samples:
		var t := float(i) / R
		var f := freq * (1.0 + 0.011 * sin(TAU * 6.3 * t) - 0.02 * exp(-t / 0.02))
		ph = fmod(ph + f / R, 1.0)
		ph2 = fmod(ph2 + 2.003 * f / R, 1.0)
		sv = (sv * 1103515245 + 12345) & 0x7fffffff
		nz += (float(sv % 2001) / 1000.0 - 1.0 - nz) * 0.2
		var e := minf(t / 0.015, 1.0) * (0.85 + 0.15 * sin(TAU * 7.5 * t))
		var rel := samples - i
		if rel < 250:
			e *= float(rel) / 250.0
		b[i] = (Synth.osc(1, ph, 0.42, f / R) * 0.45 + sin(TAU * ph) * 0.4 + sin(TAU * ph2) * 0.25 + nz * 0.08) * e
	return b


## Music box tine: bright sine + inharmonic partial, quick decay.
func _musicbox(freq: float, dur: float = 0.6) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	for i in b.size():
		var t := float(i) / R
		b[i] = (sin(TAU * freq * t) + 0.3 * sin(TAU * freq * 3.98 * t) * exp(-t / 0.03)) * exp(-t / (dur * 0.35)) * minf(t / 0.001, 1.0)
	return b


## Intro jingle (~2.6 s): fairground waltz – calliope oom-pa-pa + music-box tune (night key + stage), fluffy sparkle end.
func _gen_zuckerwatte_intro(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.7)
	var root := 45 + (6 if v == 1 else 0)
	var beat := 0.21
	var tune := [[0, 12, 2], [2, 15, 1], [3, 19, 2], [5, 24, 1], [6, 22, 1], [7, 19, 1], [8, 15, 1], [9, 19, 3]]
	for m in tune:
		var at := int(int(m[0]) * beat * R)
		Synth.mix_into(b, _musicbox(Synth.midi_hz(root + 24 + int(m[1])), 0.7), at, 0.28)
		Synth.mix_into(b, _calliope(Synth.midi_hz(root + 12 + int(m[1])), int(int(m[2]) * beat * R) - 120, 7 + int(m[0])), at, 0.22)
	for k in 12:   # waltz: oom (bass) - pa - pa (chord)
		var at := int(k * beat * R)
		if k % 3 == 0:
			Synth.mix_into(b, _calliope(Synth.midi_hz(root - 12 + (7 if k % 6 == 3 else 0)), int(beat * R * 0.9), 3 + k), at, 0.35)
		else:
			for n in [root + 12, root + 15, root + 19]:
				Synth.mix_into(b, _calliope(Synth.midi_hz(n), int(beat * R * 0.5), n + k), at, 0.08)
	var e_at := int(12 * beat * R)
	for k in 7:   # sugar sparkle
		Synth.mix_into(b, _musicbox(Synth.midi_hz(root + 48 + [0, 3, 7, 12, 15, 19, 24][k]), 0.35), e_at - int(0.25 * R) + int(k * 0.035 * R), 0.12)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.05, 0.15, 1.0, rng), 1800.0, 900.0, 1200.0), e_at - int(0.1 * R), 0.25)   # fluff puff
	return b


## Fluffy blow-up warning (~0.8 s): breathy inhale-ish swell + soft rising whistle.
func _gen_zuckerwatte_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.8
	var b := Synth.resonate(Synth.noise(dur, dur * 0.85, 0.06, 1.0, rng), 500.0 + 50.0 * v, 2200.0 + 200.0 * v, 900.0)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / R
		ph = fmod(ph + (500.0 + 700.0 * pow(t / dur, 1.5) + 40.0 * v) / R, 1.0)
		b[i] += sin(TAU * ph) * 0.18 * (t / dur) * minf(float(b.size() - i) / (0.04 * R), 1.0)
	return b


## Soft puff: muffled air burst + tiny pop.
func _gen_zuckerwatte_puff(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.35, 0.008, 0.12, 0.6, rng), 900.0 - 60.0 * v, 350.0, 600.0)
	Synth.mix_into(b, Synth.sweep(0.12, 160.0 + 15.0 * v, 80.0, 0, 0.004, 0.05), 0, 0.5)
	return b


## Cotton-soft hit: short "fff" + muffled thud.
func _gen_zuckerwatte_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.14, 0.002, 0.04, 0.7, rng), 1400.0 + 150.0 * v, 700.0, 900.0)
	Synth.mix_into(b, Synth.sweep(0.09, 150.0 + 12.0 * v, 90.0, 0, 0.003, 0.03), 0, 0.45)
	return b


## Split: pluck + pop (cotton tears into three flakes).
func _gen_zuckerwatte_split(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	Synth.mix_into(b, Synth.sweep(0.05, 300.0 + 40.0 * v, 1300.0, 0, 0.001, 0.02), 0, 0.7)   # pop
	Synth.mix_into(b, _water_pluck(Synth.midi_hz(69 + 3 * v), int(0.3 * R)), int(0.02 * R), 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.002, 0.05, 1.0, rng), 2500.0, 1200.0, 1200.0), 0, 0.4)
	return b


## Defeat (~1.5 s): cotton frays (crackly fibre tearing, falling filter) + sugar glitter.
func _gen_zuckerwatte_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.9, 0.02, 0.35, 1.0, rng), 3000.0, 600.0, 1400.0), 0, 0.8)
	var c := 0
	while c < int(0.8 * R):   # fibres tearing
		Synth.mix_into(b, Synth.noise(0.003, 0.0001, 0.001, 0.8, rng), c, rng.randf_range(0.15, 0.5) * (1.0 - float(c) / (0.8 * R)))
		c += int(rng.randf_range(0.004, 0.02) * R)
	for k in 14:   # glitter
		var at := int(rng.randf_range(0.15, 1.1) * R)
		Synth.mix_into(b, _musicbox(Synth.midi_hz(84 + [0, 3, 7, 10, 12, 15][rng.randi() % 6] + v), 0.3), at, rng.randf_range(0.06, 0.15))
	Synth.mix_into(b, Synth.sweep(0.15, 140.0, 70.0, 0, 0.004, 0.06), 0, 0.4)
	return b


## Flock dies: tiny pop (many at once -> short, light, no bass).
func _gen_zuckerwatte_flock_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.sweep(0.05, 500.0 + 120.0 * v, 1600.0 + 200.0 * v, 0, 0.001, 0.015)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.015, 1.0, rng), 3500.0, 2000.0, 1500.0), 0, 0.3)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(91 + 2 * v), 0.12), int(0.01 * Synth.RATE), 0.15)
	return b


## Sticky cloud loop: airy band-limited rustle, whole-loop swell (seamless), faint sugar twinkles.
func _cloud_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var n := out.size()
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		lp2 += (lp - lp2) * 0.05
		out[i] += (lp - lp2) * 0.9 * (0.7 + 0.3 * sin(TAU * 2.0 * k))
	for c in 10:
		Synth.mix_wrap(out, _musicbox(Synth.midi_hz(88 + [0, 3, 7, 12][rng.randi() % 4]), 0.25), rng.randi_range(0, n - 1), 0.05)


## ---- Perks (every 3 waves) ---------------------------------------------------------------
## Offer (~1.0 s): magic harp/celesta sweep up an A-minor add9 (same pitch class set as C -> runtime
## transpose like chain_chord), bell bloom + sparkle shimmer.
func _gen_perk_offer(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var notes := [57, 60, 64, 67, 71, 72, 76, 79, 83, 84]
	var step := 0.032 + 0.004 * v
	for i in notes.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(notes[i] + 12), 0.45), int(i * step * R), 0.22)
		Synth.mix_into(b, _water_pluck(Synth.midi_hz(notes[i]), int(0.3 * R)), int(i * step * R), 0.12)
	var land := int(notes.size() * step * R)
	for n in [69 + 12, 72 + 12, 76 + 12, 83 + 12]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.7, 0.35), land, 0.12)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.7, 0.25, 0.2, 1.0, rng), 6000.0, 9000.0, 3000.0), int(0.05 * R), 0.18)
	for k in 6:
		Synth.mix_into(b, _musicbox(Synth.midi_hz(96 + [0, 4, 7, 11][rng.randi() % 4]), 0.25), land + int(rng.randf_range(0.0, 0.45) * R), 0.07)
	return b


## Pick: affirmative two-note pling (fifth up), pitch rises with level at runtime.
func _gen_perk_pick(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, _bell(Synth.midi_hz(76 + v), 0.3, 0.12), 0, 0.4)
	Synth.mix_into(b, _celesta(Synth.midi_hz(83 + v), 0.45), int(0.07 * R), 0.5)
	Synth.mix_into(b, _bell(Synth.midi_hz(95 + v), 0.4, 0.15), int(0.07 * R), 0.15)
	Synth.mix_into(b, Synth.sweep(0.03, 900.0, 1800.0, 0, 0.001, 0.01), 0, 0.15)   # click
	return b


## Countdown tick: dry wood tick + tiny clock bell.
func _gen_perk_timeout(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.14)
	Synth.mix_into(b, _woodblock(v == 0), 0, 0.8)
	Synth.mix_into(b, _bell(2600.0 + 150.0 * v, 0.12, 0.03), 0, 0.25)
	return b


## ---- mini-boss music layers ------------------------------------------------------------------
## Same grid/harmony as _song_fight (Am F C G Am F G E, + tr semitones), 8 bars x 16 steps, wrap-mixed.
## kind: "sk" tuba/bassoon ostinato + pot percussion, "zw" calliope 3-3-2 waltz counter line + music box,
## "gm" brass riffs + sizzle hats, "ek" celesta/bell arpeggio + taiko-ish low drum (short, bass budget).
func _song_mb(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, kind: String, tr: int) -> void:
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	for bar in 8:
		var bar_off: int = bar * 16 * STEP
		var r: int = roots[bar] + tr
		var third := 3 if minor[bar] else 4
		match kind:
			"sk":
				var tuba := [0, 7, 12, 7]
				for q in 4:
					Synth.mix_wrap(out, _tuba(Synth.midi_hz(r + tuba[q]), STEP * 3 - 200), bar_off + q * 4 * STEP, 0.34)
				var bsn := [third, 7, 12, 7]
				for q in 4:
					Synth.mix_wrap(out, _bassoon(Synth.midi_hz(r + 12 + bsn[q]), STEP * 2 - 150), bar_off + (q * 4 + 2) * STEP, 0.24)
				for s in [2, 6, 10, 14]:
					Synth.mix_wrap(out, _pot_lid(rng, rng.randf_range(850.0, 950.0), 0.08, 0.0), bar_off + s * STEP, 0.13)
				if bar % 2 == 1:
					Synth.mix_wrap(out, _pot_lid(rng, 600.0, 0.18, 9.0), bar_off + 12 * STEP, 0.16)
					Synth.mix_wrap(out, _pot_lid(rng, 700.0, 0.06, 0.0), bar_off + 15 * STEP, 0.1)
			"zw":
				var pat := [0, 3, 6, 8, 11, 14]
				var nts := [24, 24 + third, 31, 36, 31, 24 + third]
				for i in pat.size():
					var ln: int = (3 if i % 3 != 2 else 2) * STEP - 150
					Synth.mix_wrap(out, _calliope(Synth.midi_hz(r + nts[i]), ln, bar * 7 + i), bar_off + pat[i] * STEP, 0.17 if i % 3 == 0 else 0.12)
				Synth.mix_wrap(out, _musicbox(Synth.midi_hz(r + 43), 0.6), bar_off, 0.09)
				Synth.mix_wrap(out, _musicbox(Synth.midi_hz(r + 36 + third), 0.5), bar_off + 8 * STEP, 0.06)
			"gm":
				var stabs := [0, 3, 6, 10, 12]
				for i in stabs.size():
					for n in [r + 12, r + 12 + third, r + 19]:
						Synth.mix_wrap(out, _trumpet(Synth.midi_hz(n), int(STEP * (2.5 if i == 0 else 1.4))), bar_off + stabs[i] * STEP, 0.1 if i == 0 else 0.075)
				if bar % 4 == 3:   # run up into the next phrase
					var run := [0, third, 7, 12]
					for k in 4:
						Synth.mix_wrap(out, _trumpet(Synth.midi_hz(r + 24 + run[k]), STEP - 100), bar_off + (12 + k) * STEP, 0.09)
				for s in 16:   # sizzle hats on the offbeats
					if s % 2 == 1:
						Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 6500.0, 5500.0, 3000.0), bar_off + s * STEP, 0.06)
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.3, 0.01, 0.12, 1.0, rng), 5200.0, 4200.0, 2500.0), bar_off + 14 * STEP, 0.07)
			"zh":   # ZOMBIE-HORDE: dragging toms (1, 3 + late drag), low groan drone, bassoon grumbling down
				for h in [[0, 0.3], [7, 0.12], [8, 0.26], [15, 0.1]]:
					var at: int = bar_off + int(h[0]) * STEP
					Synth.mix_wrap(out, Synth.sweep(0.32, 95.0, 55.0, 0, 0.004, 0.12), at, float(h[1]))
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.1, 0.002, 0.04, 0.6, rng), 260.0, 170.0, 220.0), at, float(h[1]) * 0.5)
				Synth.mix_wrap(out, _zgroan(rng, float(STEP * 15) / Synth.RATE, Synth.midi_hz(r - 12), Synth.midi_hz(r - 12) * 0.97, Vector2(380, 850), Vector2(450, 950), 0.3, 0.3), bar_off, 0.12)
				var gr: Array = [12, 11, 10, third + 7] if bar % 2 == 0 else [7, 6, 5, 3]
				for q in 4:
					Synth.mix_wrap(out, _bassoon(Synth.midi_hz(r + gr[q]), STEP * 3 - 150), bar_off + (q * 4 + 2) * STEP, 0.16)
			"gs":   # GEISTERSTUNDE: theremin glides chord tone to chord tone, clock ticks, airy pad
				var gl: Array = [[24, 24 + third], [24 + third, 31], [31, 36], [36, 31]][bar % 4]
				Synth.mix_wrap(out, _glass(Synth.midi_hz(r + int(gl[0])), Synth.midi_hz(r + int(gl[1])), float(STEP * 16) / Synth.RATE, 0.25, 0.35), bar_off, 0.13)
				for q in 4:   # tick-tock
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), 3800.0 if q % 2 == 0 else 3000.0, 3000.0, 900.0), bar_off + q * 4 * STEP, 0.09)
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(float(STEP * 16) / Synth.RATE, 0.3, 0.5, 1.0, rng), 2200.0, 4200.0, 1500.0), bar_off, 0.05)
				if bar % 4 == 0:
					Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 12), 1.2, 0.6), bar_off, 0.1)
			"i1":   # W11 GLITZERFROST: glass-harmonica chord swells + sleigh-bell 8ths (offbeats)
				if bar % 2 == 0:
					for nt in [r + 24, r + 24 + third, r + 31]:
						Synth.mix_wrap(out, _glass(Synth.midi_hz(nt), Synth.midi_hz(nt), float(STEP * 32) / Synth.RATE, 0.6, 1.0), bar_off, 0.07)
				for s in [2, 6, 10, 14]:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.09, 0.002, 0.05, 1.0, rng), 7200.0, 6400.0, 1800.0), bar_off + s * STEP, 0.12 if s == 6 or s == 14 else 0.08)
				Synth.mix_wrap(out, _celesta(Synth.midi_hz(r + 43), 0.6), bar_off + 12 * STEP, 0.06)
			"i2":   # W12 EISKRISTALL: 16th pizzicato ostinato (triangle plucks) + snow crunch on 2 and 4
				var piz := [0, 7, 12, 7, third + 12, 7, 12, 19, 0, 7, 12, 7, third + 12, 12, 19, 24]
				for s in 16:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(r + 12 + piz[s]), STEP - 250, 2, 0.5, false), bar_off + s * STEP, 0.14 if s % 4 == 0 else 0.09)
				for s in [4, 12]:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.07, 0.001, 0.04, 1.0, rng), 1600.0, 1100.0, 900.0), bar_off + s * STEP, 0.16)
			"i3":   # W13 SCHNEESTURM: "aah" choir pad, wind swell every 2 bars, low tom fill into bars 4 + 8
				Synth.mix_wrap(out, _choir([r + 12, r + 12 + third, r + 19], STEP * 16 + STEP), bar_off, 0.5)
				if bar % 2 == 0:
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(float(STEP * 32) / Synth.RATE, 0.9, 0.4, 1.0, rng), 500.0, 2400.0, 700.0), bar_off, 0.3)
				if bar == 3 or bar == 7:
					for k in 6:
						Synth.mix_wrap(out, Synth.sweep(0.22, 140.0 - 8.0 * k, 70.0, 0, 0.002, 0.08), bar_off + (10 + k) * STEP, 0.08 + 0.012 * k)
			"wv":   # W14 -> W15 WAL-VORLAUF: deep water drone, whale call glide, sonar pings, slow heartbeat
				Synth.mix_wrap(out, _soft_pad([float(r - 12), float(r - 5)], STEP * 16 + STEP, 0.9, 0.9), bar_off, 0.16)
				Synth.mix_wrap(out, Synth.sweep(0.12, 1250.0, 1180.0, 0, 0.002, 0.08), bar_off, 0.08)
				Synth.mix_wrap(out, Synth.sweep(0.12, 1250.0, 1180.0, 0, 0.002, 0.08), bar_off + 3 * STEP, 0.03)   # echo
				Synth.mix_wrap(out, Synth.sweep(0.3, 70.0, 48.0, 0, 0.004, 0.12), bar_off, 0.12)
				Synth.mix_wrap(out, Synth.sweep(0.25, 64.0, 46.0, 0, 0.004, 0.1), bar_off + 3 * STEP, 0.08)
				if bar % 4 == 1:
					Synth.mix_wrap(out, _glass(Synth.midi_hz(r + 7), Synth.midi_hz(r + 15), float(STEP * 12) / Synth.RATE, 0.5, 0.6), bar_off + 4 * STEP, 0.09)
				elif bar % 4 == 3:
					Synth.mix_wrap(out, _glass(Synth.midi_hz(r + 15), Synth.midi_hz(r + 3), float(STEP * 12) / Synth.RATE, 0.4, 0.8), bar_off + 4 * STEP, 0.08)
			"ek":
				var tones := [r + 36, r + 36 + third, r + 43, r + 48]
				var arp := [0, 1, 2, 3, 2, 1, 2, 3, 0, 1, 2, 3, 3, 2, 1, 2]
				for s in 16:
					Synth.mix_wrap(out, _celesta(Synth.midi_hz(tones[arp[s]]), float(STEP * 2) / Synth.RATE), bar_off + s * STEP, 0.11 if s % 4 == 0 else 0.075)
				Synth.mix_wrap(out, _bell(Synth.midi_hz(r + 55), 0.9, 0.45), bar_off, 0.06)
				for h in [[0, 0.24], [8, 0.2], [14, 0.09], [15, 0.11]]:   # taiko: short low skin hit
					var at: int = bar_off + int(h[0]) * STEP
					Synth.mix_wrap(out, Synth.sweep(0.3, 105.0, 52.0, 0, 0.006, 0.11), at, float(h[1]))
					Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.08, 0.001, 0.025, 0.8, rng), 300.0, 180.0, 250.0), at, float(h[1]) * 0.6)


## "aah" choir pad: detuned saws through two vowel formants (~700 / 1150 Hz), slow attack/release.
func _choir(notes: Array, samples: int) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	raw.resize(samples)
	for nt in notes:
		for dt in [-0.08, 0.0, 0.09]:
			var f := Synth.midi_hz(float(nt) + dt)
			var ph := float(nt % 7) / 7.0
			for i in samples:
				ph = fmod(ph + f / Synth.RATE, 1.0)
				raw[i] += (2.0 * ph - 1.0) * 0.1
	var a := Synth.resonate(raw, 700.0, 700.0, 220.0)
	var b2 := Synth.resonate(raw, 1150.0, 1150.0, 260.0)
	var out := PackedFloat32Array()
	out.resize(samples)
	var att := 0.25 * samples
	var rel := 0.3 * samples
	for i in samples:
		var e := minf(float(i) / att, 1.0) * minf(float(samples - i) / rel, 1.0)
		out[i] = (a[i] + 0.6 * b2[i]) * e
	return out


## ---- game-over / stats screen loop ---------------------------------------------------------------
## Calm A-minor loop (Am F C G Am F G E, 2 bars each, STEP = 8th), soft pad, music-box melody,
## round sine bass on 1 + 3, brushed noise on 2 + 4. Wrap-mixed: loops seamlessly.
func _song_stats(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator) -> void:
	var roots := [45, 41, 48, 43, 45, 41, 43, 40]
	var minor := [true, false, false, false, true, false, false, false]
	# melody per 2 bars (16 eighths): degree offsets over root+24, -99 = rest
	var mel := [[7, -99, 12, -99, 10, 7, -99, -99, 3, -99, 5, 7, -99, -99, -99, -99],
		[12, -99, 11, -99, 7, -99, 4, -99, 7, -99, -99, -99, 9, -99, 7, -99],
		[4, -99, 7, -99, 12, -99, 11, 7, -99, -99, 4, -99, 2, -99, -99, -99],
		[7, -99, 11, -99, 14, -99, 12, -99, 11, -99, 7, -99, -99, -99, 2, -99],
		[7, -99, 12, -99, 10, 7, -99, -99, 3, -99, 5, 7, -99, -99, -99, -99],
		[12, -99, 16, -99, 12, -99, 9, -99, 7, -99, -99, -99, 4, -99, 7, -99],
		[11, -99, 7, -99, 5, -99, 2, -99, 7, -99, -99, -99, -99, -99, -99, -99],
		[8, -99, 7, -99, 4, -99, 2, -99, -1, -99, -99, -99, -99, -99, -99, -99]]
	for c in 8:
		var off: int = c * 16 * STEP
		var r: int = roots[c]
		var third := 3 if minor[c] else 4
		Synth.mix_wrap(out, _soft_pad([float(r + 12), float(r + 12 + third), float(r + 19)], 16 * STEP + STEP, 0.8, 0.9), off, 0.3)
		for beat in 8:
			if beat % 2 == 0:
				Synth.mix_wrap(out, Synth.sweep(0.5, Synth.midi_hz(r - 12 + (7 if beat == 2 or beat == 6 else 0)), Synth.midi_hz(r - 12 + (7 if beat == 2 or beat == 6 else 0)), 0, 0.01, 0.35), off + beat * 2 * STEP, 0.28)
			else:
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.14, 0.02, 0.09, 1.0, rng), 5000.0, 4200.0, 3000.0), off + beat * 2 * STEP, 0.05)
		var m: Array = mel[c]
		for s in 16:
			if m[s] == -99:
				continue
			var n: int = r + 24 + int(m[s])
			Synth.mix_wrap(out, _musicbox(Synth.midi_hz(n), 0.9), off + s * STEP, 0.16)
			if s % 4 == 0:
				Synth.mix_wrap(out, _celesta(Synth.midi_hz(n + 12), 0.5), off + s * STEP + STEP / 2, 0.035)


## ---- Laternen-Geist (lantern ghost, nachtmarkt) -------------------------------------------------
## Glassy ghost tone: sine + soft 2nd/3rd partial with slow shimmer, pitch glide f0 -> f1.
func _glass(f0: float, f1: float, dur: float, att: float, rel: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		ph = fmod(ph + f0 * pow(f1 / f0, k) / R, 1.0)
		var e := minf(t / att, 1.0) * minf(float(n - i) / (rel * R), 1.0)
		b[i] = (sin(TAU * ph) + 0.35 * sin(TAU * ph * 2.0 + 0.5) + 0.18 * sin(TAU * ph * 3.01) * (0.6 + 0.4 * sin(TAU * 7.0 * t))) * e * 0.65
	return b


## Paper rustle (lantern body): band-limited crackly noise.
func _paper(rng: RandomNumberGenerator, dur: float, amp: float) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(dur, 0.005, dur * 0.6, 1.0, rng), 3200.0, 2600.0, 2200.0)
	for i in b.size():
		if rng.randf() < 0.004:
			b[i] += rng.randf_range(-1.0, 1.0) * amp
	return b


## Spawn (~0.8 s): paper rustle + rising "whooo" glass ghost + lantern flame catching.
func _gen_laternengeist_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f: float = [520.0, 587.0, 466.0][v % 3]
	Synth.mix_into(b, _paper(rng, 0.3, 0.6), 0, 0.3)
	Synth.mix_into(b, _glass(f * 0.75, f * 1.5, 0.7, 0.12, 0.3), int(0.08 * R), 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.4, 0.15, 0.2, 1.0, rng), 900.0, 1800.0, 900.0), int(0.3 * R), 0.25)   # flame "fwoo"
	return Synth.fade_tail(b, 0.03)


## Blink (teleport, ~0.32 s): glassy fade out (pitch dives, filtered whoosh) + glassy fade in (pitch rises) with a tiny gap.
func _gen_laternengeist_blink(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.34)
	var f: float = [1320.0, 1480.0, 1175.0][v % 3]
	Synth.mix_into(b, _glass(f, f * 0.45, 0.13, 0.004, 0.08), 0, 0.42)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.002, 0.07, 1.0, rng), 5000.0, 1500.0, 1600.0), 0, 0.22)
	Synth.mix_into(b, _glass(f * 0.5, f * 1.1, 0.16, 0.06, 0.05), int(0.17 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.03, f * 2.0, f * 2.1, 0, 0.001, 0.015), int(0.31 * R), 0.15)   # "tink" on arrival
	return Synth.fade_tail(b, 0.01)


## Tell (0.5 s, before the orb): flame gathers – rising flicker + swelling glass tone, ends just before the shot.
func _gen_laternengeist_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.48)
	var f: float = [392.0, 440.0, 349.0][v % 3]
	var fl := Synth.resonate(Synth.noise(0.48, 0.35, 0.03, 1.0, rng), 700.0, 2400.0, 700.0)
	for i in fl.size():
		fl[i] *= 0.6 + 0.4 * sin(TAU * 13.0 * float(i) / Synth.RATE)
	Synth.mix_into(b, fl, 0, 0.45)
	Synth.mix_into(b, _glass(f, f * 1.5, 0.46, 0.35, 0.03), 0, 0.25)
	return Synth.fade_tail(b, 0.01)


## Shot: orb leaves the lantern – hiss ("zisch") + soft flame whoomp + glass ping.
func _gen_laternengeist_shot(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.35, 0.004, 0.18, 1.0, rng), 6500.0, 3500.0, 3000.0), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.18, 220.0 + 20.0 * v, 90.0, 0, 0.005, 0.08), 0, 0.45)
	Synth.mix_into(b, _glass(880.0 + 110.0 * v, 1320.0 + 110.0 * v, 0.2, 0.004, 0.15), 0, 0.18)
	return Synth.fade_tail(b, 0.02)


## Orb hits a player: sizzle hiss + small pop.
func _gen_laternengeist_ember_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.22)
	var hs := Synth.resonate(Synth.noise(0.2, 0.002, 0.08, 1.0, rng), 6000.0, 4000.0, 3500.0)
	for i in hs.size():   # crackle
		hs[i] *= 0.3 + 0.7 * float(rng.randf() < 0.25)
	Synth.mix_into(b, hs, 0, 0.4)
	for k in 4:   # embers popping
		Synth.mix_into(b, Synth.sweep(0.008, 2500.0 + 400.0 * k + 150.0 * v, 2000.0, 0, 0.0005, 0.003), int(rng.randf_range(0.0, 0.15) * Synth.RATE), 0.17)   # mix pass: lower crest (st_max hit the soft limit)
	return Synth.fade_tail(b, 0.02)


## Hit: paper lantern "pomf" + glass tink.
func _gen_laternengeist_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.2)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.001, 0.035, 1.0, rng), 1400.0 + 200.0 * v, 900.0, 900.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.06, 260.0, 140.0, 0, 0.001, 0.025), 0, 0.4)
	Synth.mix_into(b, Synth.sweep(0.05, 2400.0 + 180.0 * v, 2350.0, 0, 0.001, 0.02), 0, 0.15)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): paper crumple + flame puff out + descending ghost wail.
func _gen_laternengeist_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	Synth.mix_into(b, _paper(rng, 0.35, 0.9), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.003, 0.15, 1.0, rng), 1200.0, 400.0, 700.0), 0, 0.4)   # puff
	var f: float = [660.0, 740.0, 587.0][v % 3]
	var w := _glass(f, f * 0.4, 0.7, 0.03, 0.35)
	for i in w.size():   # wobbly wail
		w[i] *= 0.75 + 0.25 * sin(TAU * 6.0 * float(i) / R)
	Synth.mix_into(b, w, int(0.12 * R), 0.32)
	return Synth.fade_tail(b, 0.04)


## Orb hum loop: hovering two-tone hum (beats) + flame flutter + sparse crackles. All periodic terms
## use whole cycles over the loop -> seamless.
func _irrlicht_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(330.0 * L) / L
	var f2 := roundf(333.5 * L) / L
	var f3 := roundf(660.0 * L) / L
	var wob := roundf(5.0 * L) / L
	var lp := 0.0
	for i in n:
		var t := float(i) / R
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.08
		var hum := sin(TAU * f1 * t) * 0.5 + sin(TAU * f2 * t) * 0.4 + sin(TAU * f3 * t) * 0.12
		out[i] += hum * (0.75 + 0.25 * sin(TAU * wob * t)) * 0.5 + lp * 0.5
	for c in 14:
		Synth.mix_wrap(out, Synth.sweep(0.01, 3000.0, 2500.0, 0, 0.0005, 0.004), rng.randi_range(0, n - 1), 0.12)


## ---- Versus (2-4P hicks duel) -----------------------------------------------------------------
## Round start: v0..v2 = count "3", "2", "1" (woodblock + bell, rising), v3 = "LOS!" (brass stab + crash).
func _gen_versus_round_start(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	if v < 3:
		var b := Synth.buf(0.35)
		Synth.mix_into(b, _woodblock(v == 2), 0, 0.6)
		Synth.mix_into(b, _bell(Synth.midi_hz(76 + [0, 2, 4][v]), 0.3, 0.12), 0, 0.3 + 0.05 * v)
		Synth.mix_into(b, Synth.sweep(0.1, 140.0, 60.0, 0, 0.001, 0.04), 0, 0.35)
		return Synth.fade_tail(b, 0.02)
	var b := Synth.buf(0.9)
	for n in [69, 73, 76, 81]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.42 * R), true), 0, 0.16)
	Synth.mix_into(b, Synth.sweep(0.25, 130.0, 40.0, 0, 0.002, 0.1), 0, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.8, 0.002, 0.35, 1.0, rng), 7000.0, 5000.0, 4000.0), 0, 0.3)
	return Synth.fade_tail(b, 0.05)


## Round win (~1.0 s): "ta-daa!" in the winner's voice colour (v = pid: motif + register follow
## HICKS_PITCH, P2 high/squeaky, P3 low/tuba-ish), proud hiccup at the end. v4 = draw ("womp").
func _gen_versus_round_win(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := int(round(12.0 * log(hp) / log(2.0)))
	var mot: Array = [[0, 7, 12], [0, 4, 7, 12], [0, 12], [0, 5, 9, 12]][v % 4]
	var at := 0.0
	for i in mot.size():
		var last: bool = i == mot.size() - 1
		var ln := 0.5 if last else 0.11
		var f := Synth.midi_hz(67 + tr + int(mot[i]))
		if v == 2:
			Synth.mix_into(b, _tuba(f, int(ln * R)), int(at * R), 0.45)
		else:
			Synth.mix_into(b, _trumpet(f, int(ln * R), last), int(at * R), 0.32)
		at += ln if not last else 0.0
		if not last:
			at += 0.0
	Synth.mix_into(b, Synth.sweep(0.12, 150.0, 50.0, 0, 0.001, 0.05), int(at * R), 0.5)
	Synth.mix_into(b, Synth.sweep(0.08, 500.0 * hp, 1300.0 * hp, 1, 0.002, 0.03, 0.3), int((at + 0.55) * R), 0.4)   # hiccup
	return Synth.fade_tail(b, 0.04)


## Round draw (~0.9 s): questioning two-note "hm?" (rising fourth on a bassoon-ish tone, second
## note bends up at the end) + tiny shrug tick. v = register.
func _gen_versus_round_draw(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var r: int = 55 + [0, 2, -2][v % 3]
	Synth.mix_into(b, _bassoon(Synth.midi_hz(r), int(0.22 * R)), 0, 0.5)
	var q := _bassoon(Synth.midi_hz(r + 5), int(0.5 * R))
	var bend := Synth.sweep(0.5, Synth.midi_hz(r + 17), Synth.midi_hz(r + 19), 2, 0.05, 0.3)
	Synth.mix_into(b, q, int(0.26 * R), 0.5)
	Synth.mix_into(b, bend, int(0.26 * R), 0.12)
	Synth.mix_into(b, _woodblock(false), int(0.8 * R), 0.2)
	return Synth.fade_tail(b, 0.04)


## Match win (~3.4 s): big fanfare – drum roll, brass arpeggio up to a held major chord, cymbal,
## timpani hits, winner's hiccup on top (v = pid -> key/register like the round win).
func _gen_versus_match_win(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(3.5)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := clampi(int(round(6.0 * log(hp) / log(2.0))), -5, 5)
	for i in 14:   # snare roll, crescendo
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 2500.0, 2000.0, 2500.0), int(i * 0.045 * R), 0.12 + 0.02 * i)
	var t0 := 0.66
	var arp := [60, 64, 67, 72]
	for i in arp.size():
		Synth.mix_into(b, _trumpet(Synth.midi_hz(arp[i] + tr), int(0.16 * R)), int((t0 + i * 0.15) * R), 0.3)
	var c0 := t0 + 0.62
	for n in [60, 64, 67, 72, 76]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n + tr), int(1.7 * R), true), int(c0 * R), 0.11)
	Synth.mix_into(b, Synth.sweep(1.8, Synth.midi_hz(36 + tr), Synth.midi_hz(36 + tr), 2, 0.01, 0.8), int(c0 * R), 0.45)
	for k in 3:   # timpani
		Synth.mix_into(b, Synth.sweep(0.4, Synth.midi_hz(43 + tr) * 1.05, Synth.midi_hz(43 + tr), 0, 0.002, 0.2), int((c0 + k * 0.18 if k < 2 else c0 + 1.6) * R), 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.6, 0.002, 0.8, 1.0, rng), 8000.0, 6000.0, 5000.0), int(c0 * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.09, 520.0 * hp, 1400.0 * hp, 1, 0.002, 0.03, 0.3), int((c0 + 1.85) * R), 0.45)
	return Synth.fade_tail(b, 0.1)


## ---- Popcorn-Tüte (nachtmarkt) ------------------------------------------------------------------
## Single popcorn "pop": tiny filtered click-burst with a short pitched body.
func _corn_pop(rng: RandomNumberGenerator, f: float) -> PackedFloat32Array:
	var b := Synth.resonate(Synth.noise(0.035, 0.0005, 0.01, 1.0, rng), f * 2.2, f * 1.6, f)
	Synth.mix_into(b, Synth.sweep(0.03, f, f * 0.6, 0, 0.0005, 0.01), 0, 0.6)
	return b


## Paper bag crumple: dense crackle bursts in the mid/high band.
func _bag_crumple(rng: RandomNumberGenerator, dur: float, density: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	var n := int(dur * density)
	for i in n:
		var at := int(rng.randf_range(0.0, dur - 0.03) * R)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.01, 1.0, rng), rng.randf_range(1800.0, 4200.0), 1500.0, 1800.0), at, rng.randf_range(0.15, 0.4))
	return b


## Spawn (~0.7 s): paper bag rustle + kernels rattling inside.
func _gen_popcorn_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	Synth.mix_into(b, _bag_crumple(rng, 0.45, 40.0 + 10.0 * v), 0, 0.6)
	for i in 10:   # rattle: dry little ticks, two shakes
		var at := (0.05 if i < 5 else 0.32) + 0.035 * (i % 5) + rng.randf_range(-0.008, 0.008)
		Synth.mix_into(b, Synth.sweep(0.012, rng.randf_range(2400.0, 3600.0), 2000.0, 0, 0.0005, 0.004), int(at * R), 0.22)
	return Synth.fade_tail(b, 0.03)


## Tell (0.9 s, before the volley): sizzle/crackle that rises in density + pitch, oil hiss swelling.
func _gen_popcorn_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.88)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.88, 0.7, 0.04, 1.0, rng), 3500.0, 7000.0, 3000.0), 0, 0.3)
	var t := 0.0
	while t < 0.84:
		var k := t / 0.88
		Synth.mix_into(b, Synth.sweep(0.008, 1500.0 + 3000.0 * k + rng.randf_range(-300.0, 300.0), 1200.0, 0, 0.0005, 0.003), int(t * R), 0.15 + 0.2 * k)
		t += lerpf(0.09, 0.015, k) * rng.randf_range(0.6, 1.4) * (1.0 + 0.1 * v)
	return Synth.fade_tail(b, 0.01)


## Pop (volley of 6 kernels): POPP! – one fat pop + 5 quick mini pops (~0.35 s); pitch randomised at runtime.
func _gen_popcorn_pop(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	Synth.mix_into(b, _corn_pop(rng, 520.0 + 60.0 * v), 0, 0.8)
	Synth.mix_into(b, Synth.sweep(0.08, 180.0, 70.0, 0, 0.001, 0.03), 0, 0.4)
	for i in 5:
		Synth.mix_into(b, _corn_pop(rng, rng.randf_range(650.0, 1100.0)), int((0.03 + 0.05 * i + rng.randf_range(0.0, 0.02)) * R), 0.4)
	return Synth.fade_tail(b, 0.02)


## Hit: paper crunch (short, dry).
func _gen_popcorn_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.14)
	Synth.mix_into(b, _bag_crumple(rng, 0.12, 70.0 + 15.0 * v), 0, 0.7)
	Synth.mix_into(b, Synth.sweep(0.04, 240.0, 120.0, 0, 0.001, 0.015), 0, 0.3)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): big pop explosion (bag bursts) + 8 kernels popping off + paper rustle settling.
func _gen_popcorn_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	Synth.mix_into(b, Synth.noise(0.25, 0.001, 0.08, 0.5, rng), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.2, 150.0 + 15.0 * v, 45.0, 0, 0.001, 0.08), 0, 0.7)
	Synth.mix_into(b, _corn_pop(rng, 420.0), 0, 0.7)
	for i in 8:
		Synth.mix_into(b, _corn_pop(rng, rng.randf_range(600.0, 1200.0)), int((0.06 + 0.04 * i + rng.randf_range(0.0, 0.03)) * R), 0.35)
	Synth.mix_into(b, _bag_crumple(rng, 0.5, 30.0), int(0.3 * R), 0.35)
	return Synth.fade_tail(b, 0.04)


## ---- Rutsch-Kugel (eisdiele) --------------------------------------------------------------------
## Ice shard tinkle: short inharmonic glassy ping.
func _ice_ping(rng: RandomNumberGenerator, f: float, dec: float) -> PackedFloat32Array:
	var b := Synth.sweep(dec * 3.0, f, f * 0.995, 0, 0.0005, dec)
	Synth.mix_into(b, Synth.sweep(dec * 2.0, f * 2.76, f * 2.74, 0, 0.0005, dec * 0.6), 0, 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.01, 0.0003, 0.004, 1.0, rng), f * 1.5, f, f), 0, 0.3)
	return b


## Spawn (~0.6 s): icy "plop" onto the floor + crystalline shimmer.
func _gen_rutschkugel_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.sweep(0.12, 260.0 + 20.0 * v, 110.0, 0, 0.002, 0.05), 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.025, 1.0, rng), 2500.0, 1500.0, 1500.0), 0, 0.3)
	for i in 5:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2600.0, 4200.0), 0.05), int((0.08 + 0.06 * i) * R), 0.18)
	return Synth.fade_tail(b, 0.03)


## Tell (0.7 s, "Andrehen"): ice grinding/crunching that speeds up and rises (wind-up).
func _gen_rutschkugel_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.68)
	var t := 0.0
	while t < 0.64:
		var k := t / 0.68
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.012, 1.0, rng), 900.0 + 2200.0 * k, 700.0, 900.0), int(t * R), 0.25 + 0.3 * k)
		t += lerpf(0.07, 0.02, k) * rng.randf_range(0.7, 1.3) * (1.0 + 0.08 * v)
	Synth.mix_into(b, Synth.sweep(0.66, 70.0, 140.0, 2, 0.4, 0.03), 0, 0.3)   # rising low spin
	return Synth.fade_tail(b, 0.01)


## Roll (one-shot, ~1.2 s = the 1.1 s dash): icy rumble + fast crackle, fades as it stops.
## (loop_start("rk_roll", node) uses the scoop_roll_loop bed instead, node-bound / freed-safe.)
func _gen_rutschkugel_roll(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.2)
	var n := b.size()
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.06
		var e := minf(k / 0.05, 1.0) * (1.0 - k) * (1.0 - k)
		b[i] += (lp * 1.4 * (0.7 + 0.3 * sin(TAU * (18.0 + 4.0 * v) * float(i) / R))) * e
	var t := 0.0
	while t < 1.05:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.012, 0.0005, 0.005, 1.0, rng), rng.randf_range(3000.0, 6000.0), 3000.0, 2500.0), int(t * R), 0.25 * (1.0 - t))
		t += rng.randf_range(0.015, 0.04)
	return Synth.fade_tail(b, 0.05)


## Bounce (wall): glassy "klonk" – hard ice knock + bright ping.
func _gen_rutschkugel_bounce(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.4)
	Synth.mix_into(b, Synth.sweep(0.08, 320.0 + 30.0 * v, 140.0, 0, 0.001, 0.03), 0, 0.6)
	Synth.mix_into(b, _ice_ping(rng, [1760.0, 1975.0, 1568.0][v % 3], 0.09), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.015, 1.0, rng), 4000.0, 2500.0, 3000.0), 0, 0.3)
	return Synth.fade_tail(b, 0.03)


## Hit: icy thunk + small crack.
func _gen_rutschkugel_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.18)
	Synth.mix_into(b, Synth.sweep(0.06, 420.0 + 40.0 * v, 220.0, 0, 0.001, 0.02), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.015, 1.0, rng), 3500.0, 2200.0, 2500.0), 0, 0.4)
	Synth.mix_into(b, _ice_ping(rng, 2800.0 + 200.0 * v, 0.03), 0, 0.15)
	return Synth.fade_tail(b, 0.02)


## Die (~0.9 s): shatters into ice shards – crack, burst, cascade of falling shard tinkles.
func _gen_rutschkugel_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.0005, 0.06, 1.0, rng), 3000.0, 1200.0, 3000.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.18, 180.0 + 15.0 * v, 55.0, 0, 0.001, 0.06), 0, 0.6)
	for i in 14:
		var at := 0.03 + 0.05 * i + rng.randf_range(0.0, 0.03)
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2000.0, 5200.0) * (1.0 - 0.02 * i), 0.05), int(at * R), 0.22 * (1.0 - 0.05 * i))
	return Synth.fade_tail(b, 0.04)


## ---- Versus power-ups (Core player.powerup) -----------------------------------------------------
## Turbo pickup (~0.8 s): engine-like saw riser that "howls" up + whoosh + small exhaust pop. Pid pitch at runtime.
func _gen_powerup_turbo(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var f0: float = [110.0, 123.0, 98.0][v % 3]
	var n := int(0.55 * R)
	var ph := 0.0
	var ph2 := 0.0
	var tone := PackedFloat32Array()
	tone.resize(n)
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(6.0, k * k)
		ph = fmod(ph + f / R, 1.0)
		ph2 = fmod(ph2 + f * 1.5 / R, 1.0)
		var e := minf(k / 0.1, 1.0) * (1.0 - maxf(k - 0.85, 0.0) / 0.15)
		tone[i] = tanh((Synth.osc(3, ph, 0.5, f / R) * 0.6 + Synth.osc(1, ph2, 0.3, f * 1.5 / R) * 0.3) * 1.8) * e
	Synth.mix_into(b, tone, 0, 0.35)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.3, 0.25, 1.0, rng), 600.0, 5000.0, 1500.0), int(0.15 * R), 0.45)   # whoosh
	Synth.mix_into(b, Synth.sweep(0.08, 180.0, 60.0, 0, 0.001, 0.03), int(0.55 * R), 0.45)   # exhaust pop
	return Synth.fade_tail(b, 0.04)


## Shield on (~0.9 s): warm energy swell (detuned major chord, slow attack) + glass ping on top.
func _gen_powerup_schild(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var r: int = 57 + [0, 2, -3][v % 3]
	Synth.mix_into(b, _soft_pad([float(r), float(r + 4), float(r + 7), float(r + 12)], int(0.85 * R), 0.35, 0.4), 0, 0.55)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.35, 0.1, 1.0, rng), 800.0, 3000.0, 600.0), 0, 0.2)
	Synth.mix_into(b, _bell(Synth.midi_hz(r + 31), 0.5, 0.18), int(0.36 * R), 0.22)
	Synth.mix_into(b, Synth.sweep(0.05, Synth.midi_hz(r + 43), Synth.midi_hz(r + 43), 0, 0.001, 0.02), int(0.36 * R), 0.1)
	return Synth.fade_tail(b, 0.05)


## Shield break (~0.7 s): glass shatter (pings + crack) + energy collapse (pad sweeping down, filtered).
func _gen_shield_break(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0005, 0.04, 1.0, rng), 4500.0, 2500.0, 3500.0), 0, 0.55)
	for i in 9:
		Synth.mix_into(b, Synth.sweep(0.08, rng.randf_range(2500.0, 6000.0), 2000.0, 0, 0.0005, 0.03), int((0.01 + 0.035 * i + rng.randf_range(0.0, 0.02)) * R), 0.2)
	var f := Synth.midi_hz(69 + [0, 2, -3][v % 3])
	Synth.mix_into(b, Synth.sweep(0.55, f, f * 0.3, 2, 0.005, 0.3), 0, 0.35)
	Synth.mix_into(b, Synth.sweep(0.55, f * 1.26, f * 0.38, 2, 0.005, 0.3), 0, 0.2)
	Synth.mix_into(b, Synth.sweep(0.15, 140.0, 45.0, 0, 0.001, 0.06), 0, 0.4)
	return Synth.fade_tail(b, 0.04)


## Turbo active loop (~1.7 s): soft high engine whine + air rush (whole-cycle terms -> seamless).
func _turbo_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(220.0 * L) / L
	var f2 := roundf(331.0 * L) / L
	var wob := roundf(7.0 * L) / L
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / R
		var r := rng.randf_range(-1.0, 1.0)
		lp += (r - lp) * 0.3
		hp = r - lp
		out[i] += (sin(TAU * f1 * t) * 0.3 + sin(TAU * f2 * t) * 0.15) * (0.8 + 0.2 * sin(TAU * wob * t)) + hp * 0.25


## Shield active loop (~1.7 s): quiet warm hum + slow shimmer.
func _schild_bed(out: PackedFloat32Array, _rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var L := float(n) / R
	var f1 := roundf(220.0 * L) / L
	var f2 := roundf(277.2 * L) / L
	var f3 := roundf(330.0 * L) / L
	var sh := roundf(2.0 * L) / L
	for i in n:
		var t := float(i) / R
		out[i] += (sin(TAU * f1 * t) * 0.4 + sin(TAU * f2 * t) * 0.25 + sin(TAU * f3 * t) * 0.2) * (0.7 + 0.3 * sin(TAU * sh * t)) + sin(TAU * f3 * 4.0 * t) * 0.05 * (0.5 + 0.5 * sin(TAU * sh * 2.0 * t))


## ---- Daily challenge modifier stingers (built in C / A minor, transposed to the music key at runtime) ----
func _gen_mod_eiszeit(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var gl := [72, 76, 79, 83, 84, 88, 91, 95, 96]
	for i in gl.size():
		Synth.mix_into(b, _celesta(Synth.midi_hz(gl[i]), 0.6), int(i * 0.045 * R), 0.2)
	for n in [84, 88, 91, 95]:
		Synth.mix_into(b, _bell(Synth.midi_hz(n), 0.9, 0.4), int(0.42 * R), 0.09)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.0, 0.3, 0.5, 1.0, rng), 7000.0, 9000.0, 3000.0), int(0.2 * R), 0.12)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_nachtschicht(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.5)
	var org := PackedFloat32Array()
	var n := int(1.3 * R)
	org.resize(n)
	var notes := [45, 57, 60, 64]
	for i in n:
		var t := float(i) / R
		var e := minf(t / 0.06, 1.0) * minf(float(n - i) / (0.3 * R), 1.0)
		var v := 0.0
		for m in notes:
			var f := Synth.midi_hz(m)
			v += sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)
		org[i] = v * e * (0.85 + 0.15 * sin(TAU * 5.5 * t)) / 7.0
	Synth.mix_into(b, Synth.resonate(org, 900.0, 700.0, 900.0), 0, 0.6)   # muffled
	Synth.mix_into(b, org, 0, 0.2)
	for k in 2:   # owl "huu-huu"
		var o := Synth.sweep(0.22 if k == 0 else 0.4, 440.0, 392.0, 0, 0.04, 0.12)
		Synth.mix_into(b, o, int((0.5 + 0.32 * k) * R), 0.25)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.1, 0.15, 1.0, rng), 300.0, 200.0, 200.0), 0, 0.1)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_glaskanone(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.3)
	for i in 3:   # glasses clink
		Synth.mix_into(b, _bell(Synth.midi_hz([88, 91, 96][i]), 0.4, 0.12), int(i * 0.09 * R), 0.22)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.008, 1.0, rng), 5000.0, 4000.0, 3000.0), int(i * 0.09 * R), 0.2)
	var at := int(0.42 * R)   # cannon
	Synth.mix_into(b, Synth.sweep(0.5, 90.0, 32.0, 0, 0.002, 0.2), at, 0.85)
	Synth.mix_into(b, Synth.noise(0.6, 0.002, 0.25, 0.25, rng), at, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.01, 0.3, 1.0, rng), 6000.0, 3000.0, 4000.0), at + int(0.05 * R), 0.15)   # glass rain
	return Synth.fade_tail(b, 0.08)


func _gen_mod_dauerhicks(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var deg := [60, 64, 67, 72]
	for voice in 4:   # 4-voice hiccup canon, each voice 3 hiccups, entries 0.12 s apart
		for k in 3:
			var f := Synth.midi_hz(deg[voice] + [0, 7, 12][k])
			var at := 0.12 * voice + 0.3 * k
			Synth.mix_into(b, Synth.sweep(0.08, f * 0.7, f * 1.6, 1, 0.002, 0.03, 0.3), int(at * R), 0.22)
			Synth.mix_into(b, _musicbox(f, 0.3), int(at * R), 0.08)
	Synth.mix_into(b, Synth.sweep(0.12, 150.0, 50.0, 0, 0.001, 0.05), int(1.05 * R), 0.4)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_turbo(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.25)
	Synth.mix_into(b, _gen_powerup_turbo(rng, 0), 0, 0.7)
	for n in [60, 64, 67, 72]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.45 * R), true), int(0.62 * R), 0.13)
	Synth.mix_into(b, Synth.sweep(0.2, 140.0, 45.0, 0, 0.002, 0.08), int(0.62 * R), 0.5)
	return Synth.fade_tail(b, 0.08)


func _gen_mod_gurkenregen(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.4)
	var sc := [84, 81, 79, 76, 74, 72, 69, 67, 64, 62, 60, 57]
	for i in sc.size():   # pickle "plopp" cascade (descending A minor pentatonic), slightly wet
		var f := Synth.midi_hz(sc[i])
		var at := 0.07 * i + rng.randf_range(0.0, 0.02)
		Synth.mix_into(b, Synth.sweep(0.07, f * 0.6, f, 0, 0.002, 0.03), int(at * R), 0.35)
		Synth.mix_into(b, _water_pluck(f, int(0.15 * R)), int(at * R), 0.12)
	Synth.mix_into(b, Synth.sweep(0.15, 300.0, 120.0, 0, 0.002, 0.06), int(0.9 * R), 0.4)   # final big plopp
	return Synth.fade_tail(b, 0.08)


func _gen_mod_generic(_rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.1)
	Synth.mix_into(b, _bell(Synth.midi_hz(72), 0.9, 0.35), 0, 0.25)
	for n in [60, 64, 67, 72]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(0.4 * R), true), int(0.15 * R), 0.13)
	return Synth.fade_tail(b, 0.08)


## ---- Zapfen-Möwe + Eiszapfen (eisdiele / versus hazard) ---------------------------------------------
## Gull screech "kyaah": nasal saw/pulse with an arched pitch contour + flutter, band-passed.
func _gull(f0: float, dur: float, peak: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := f0 * (1.0 + peak * sin(PI * minf(k * 1.3, 1.0))) * (1.0 - 0.25 * maxf(k - 0.6, 0.0)) * (1.0 + 0.03 * sin(TAU * 28.0 * t))
		ph = fmod(ph + f / R, 1.0)
		var e := minf(t / 0.015, 1.0) * minf(float(n - i) / (0.06 * R), 1.0)
		b[i] = (Synth.osc(1, ph, 0.18, f / R) * 0.6 + Synth.osc(3, ph, 0.5, f / R) * 0.4 + rng.randf_range(-0.15, 0.15)) * e
	return Synth.resonate(b, 2600.0, 2200.0, 1800.0)


## Wing flaps: soft low air thumps.
func _flaps(rng: RandomNumberGenerator, count: int, gap: float) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(count * gap + 0.12)
	for i in count:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.01, 0.05, 1.0, rng), 500.0, 250.0, 400.0), int(i * gap * R), 0.7)
	return b


## Spawn (~0.8 s): screech "kyaah-ka" + wing flaps.
func _gen_zapfenmoewe_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f: float = [1050.0, 1180.0, 960.0][v % 3]
	Synth.mix_into(b, _gull(f, 0.38, 0.45, rng), 0, 0.55)
	Synth.mix_into(b, _gull(f * 1.1, 0.16, 0.3, rng), int(0.44 * R), 0.4)
	Synth.mix_into(b, _flaps(rng, 4, 0.13), int(0.1 * R), 0.4)
	return Synth.fade_tail(b, 0.03)


## Tell (0.45 s, dive): descending whistle (wind over wings) + short urgent squawk at the start.
func _gen_zapfenmoewe_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.45)
	var f: float = [2400.0, 2600.0, 2200.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.43, f, f * 0.45, 0, 0.03, 0.4), 0, 0.3)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.43, 0.05, 0.35, 1.0, rng), 3500.0, 1200.0, 900.0), 0, 0.35)
	Synth.mix_into(b, _gull(f * 0.5, 0.1, 0.2, rng), 0, 0.3)
	return Synth.fade_tail(b, 0.01)


## Hit: feather puff + small squawk.
func _gen_zapfenmoewe_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.25)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.003, 0.06, 1.0, rng), 1800.0, 900.0, 1600.0), 0, 0.6)
	Synth.mix_into(b, _gull([1300.0, 1450.0, 1200.0][v % 3], 0.09, 0.15, rng), int(0.03 * R), 0.35)
	return Synth.fade_tail(b, 0.02)


## Die (~1.0 s): falling screech + feather burst + ice breaking (the carried icicle shatters).
func _gen_zapfenmoewe_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.0)
	var f: float = [1100.0, 1250.0, 1000.0][v % 3]
	var sc := _gull(f, 0.6, 0.35, rng)
	for i in sc.size():   # pitch already arched; add a droop in level/brightness
		sc[i] *= 1.0 - 0.5 * float(i) / sc.size()
	Synth.mix_into(b, sc, 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.002, 0.1, 1.0, rng), 1600.0, 800.0, 1500.0), 0, 0.4)
	var at := int(0.35 * R)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.0005, 0.05, 1.0, rng), 3500.0, 1500.0, 3000.0), at, 0.5)
	for i in 8:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2200.0, 5000.0), 0.05), at + int((0.02 + 0.045 * i) * R), 0.18)
	return Synth.fade_tail(b, 0.04)


## Icicle tell (~0.9 s, from above): high glassy creaking/cracking that gets denser + a thin falling whistle at the end.
func _gen_eiszapfen_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.92)
	var t := 0.0
	while t < 0.7:
		var k := t / 0.7
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(3200.0, 5500.0) + 300.0 * v, 0.03), int(t * R), 0.1 + 0.15 * k)
		if rng.randf() < 0.35:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.006, 1.0, rng), 4500.0, 3000.0, 2500.0), int(t * R), 0.15 + 0.2 * k)
		t += lerpf(0.11, 0.035, k) * rng.randf_range(0.7, 1.3)
	Synth.mix_into(b, Synth.sweep(0.25, 3400.0, 1500.0, 0, 0.02, 0.2), int(0.66 * R), 0.12)   # falls
	return Synth.fade_tail(b, 0.01)


## Icicle impact: sharp crack + glass shatter + shard tinkles, short low thud.
func _gen_eiszapfen_impact(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.1, 0.0003, 0.035, 1.0, rng), 4200.0, 2000.0, 3500.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.12, 220.0 + 20.0 * v, 70.0, 0, 0.001, 0.04), 0, 0.5)
	for i in 7:
		Synth.mix_into(b, _ice_ping(rng, rng.randf_range(2500.0, 5800.0), 0.04), int((0.02 + 0.05 * i + rng.randf_range(0.0, 0.02)) * R), 0.2 * (1.0 - 0.08 * i))
	return Synth.fade_tail(b, 0.03)


## ---- Versus music (versus_s0..s2) -----------------------------------------------------------------
## Competitive duel loop, A minor (stingers need no transpose), 176 BPM (STEP = 16th), 8 bars
## Am Am F G Am Am F E. s0 = neutral (kick 4/4, backbeat snare+clap, offbeat hats, driving saw octave
## bass, brass stabs), s1 = someone leads (+16th hats, "hic" square-lead duel riff, ghost snares, fill),
## s2 = match point (+16th bass, extra kicks, open hats, lead doubled, crash, riser into the loop).
## Same tempo/length for all three -> bar-synced switches keep the groove.
func _song_versus(out: PackedFloat32Array, STEP: int, rng: RandomNumberGenerator, lvl: int) -> void:
	var roots := [45, 45, 41, 43, 45, 45, 41, 40]
	var minor := [true, true, false, false, true, true, false, false]
	var riff_a := [0, -99, 0, 3, -99, 5, -99, 3, 7, -99, 5, 3, 0, -99, -2, -99]
	var riff_b := [0, -99, 12, -99, 10, -99, 7, -99, 8, -99, 7, 5, 3, -99, 5, -99]
	var kick := _kick()
	for bar in 8:
		var off: int = bar * 16 * STEP
		var r: int = roots[bar]
		var third := 3 if minor[bar] else 4
		# drums
		for s in [0, 4, 8, 12]:
			Synth.mix_wrap(out, kick, off + s * STEP, 0.42)
		if lvl >= 2 and bar % 2 == 1:
			Synth.mix_wrap(out, kick, off + 14 * STEP, 0.32)
			Synth.mix_wrap(out, kick, off + 7 * STEP, 0.22)
		for s in [4, 12]:
			Synth.mix_wrap(out, _snare(rng), off + s * STEP, 0.3)
			Synth.mix_wrap(out, Synth.resonate(Synth.noise(0.09, 0.001, 0.03, 1.0, rng), 1500.0, 1100.0, 900.0), off + s * STEP, 0.16)   # clap
		if lvl >= 1 and bar % 2 == 1:
			Synth.mix_wrap(out, _snare(rng), off + 15 * STEP, 0.1)
		if (lvl >= 1 and bar == 7) or (lvl >= 2 and bar == 3):
			for s in range(8, 16):
				Synth.mix_wrap(out, _snare(rng), off + s * STEP, 0.08 + 0.025 * float(s - 8))
		for s in 16:
			if lvl >= 1:
				Synth.mix_wrap(out, _hat(rng, 0.012), off + s * STEP, 0.08 if s % 4 == 2 else 0.045)
			elif s % 4 == 2:
				Synth.mix_wrap(out, _hat(rng, 0.015), off + s * STEP, 0.08)
		if lvl >= 2:
			for s in [2, 6, 10, 14]:
				Synth.mix_wrap(out, _hat(rng, 0.06), off + s * STEP, 0.05)
			if bar % 4 == 0:
				Synth.mix_wrap(out, Synth.resonate(Synth.noise(1.2, 0.002, 0.45, 1.0, rng), 7000.0, 5000.0, 4000.0), off, 0.11)   # crash
			if bar == 7:   # riser into the loop start
				Synth.mix_wrap(out, Synth.sweep(float(16 * STEP) / Synth.RATE, Synth.midi_hz(57), Synth.midi_hz(81), 3, 0.5, 4.0), off, 0.035)
		# bass: saw octaves (8ths; 16ths at match point)
		var bstep := 1 if lvl >= 2 else 2
		for s in range(0, 16, bstep):
			var n: int = r - 12 + (12 if (s / bstep) % 2 == 1 else 0)
			Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), bstep * STEP - 120, 3, 0.5, false), off + s * STEP, 0.2 if s % 4 == 0 else 0.15)
		# brass stabs (syncopated)
		var stabs := [0, 3, 6] if lvl == 0 else [0, 3, 6, 10]
		for i in stabs.size():
			for n in [r + 12, r + 12 + third, r + 19]:
				Synth.mix_wrap(out, _trumpet(Synth.midi_hz(n), int(STEP * (1.8 if i == 0 else 1.2))), off + int(stabs[i]) * STEP, 0.075 if i == 0 else 0.055)
		# duel riff ("hic" square lead), call (bars 0/4) + answer (1/5), shifted with the chord
		if lvl >= 1:
			var riff: Array = riff_a if bar % 2 == 0 else riff_b
			for s in 16:
				if int(riff[s]) == -99:
					continue
				var o: int = int(riff[s])
				if not minor[bar] and (o == 3 or o == 10):
					o += 1
				var n: int = 57 + (r - 45) + o
				var hic := s == 0 or s == 8
				Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n), STEP * 2 - 150, 1, 0.25, hic), off + s * STEP, 0.075)
				if lvl >= 2:
					Synth.mix_wrap(out, _chip_note(Synth.midi_hz(n + 12), STEP * 2 - 150, 1, 0.125, false), off + s * STEP, 0.035)


## ---- tutorial hint blip ----------------------------------------------------------------------------
## Short friendly two-note "bloop" (soft sine + triangle, slight scoop into pitch) + tiny sparkle, in C
## pentatonic (runtime transposes to the music key). v0 C5-G5, v1 D5-A5, v2 E5-C6; ~0.3 s, soft attack.
func _gen_tutorial_hint(_rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var pairs := [[72, 79], [74, 81], [76, 84]]
	var pr: Array = pairs[v % pairs.size()]
	var b := Synth.buf(0.34)
	for i in 2:
		var f := Synth.midi_hz(float(pr[i]))
		var at := int(i * 0.075 * R)
		Synth.mix_into(b, Synth.sweep(0.16, f * 0.97, f, 0, 0.004, 0.06), at, 0.5 if i == 0 else 0.6)
		Synth.mix_into(b, Synth.sweep(0.12, f * 0.97, f, 2, 0.004, 0.035), at, 0.12)
	Synth.mix_into(b, _bell(Synth.midi_hz(float(pr[1]) + 12.0), 0.18, 0.05), int(0.08 * R), 0.07)
	return Synth.fade_tail(b, 0.03)


## ---- Game over extras / versus end screen / boss telegraph -------------------------------------
## "NEUER REKORD!" (~1.6 s, layered on stats_done v1): rubber-stamp thump, cymbal swell, trumpet
## triad up to a held major chord, music-box glitter run. C major like stats_done (E/A dings).
func _gen_go_record(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.7)
	Synth.mix_into(b, Synth.sweep(0.25, 110.0, 45.0, 0, 0.002, 0.08), 0, 0.7)   # stamp body
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.08, 0.0005, 0.02, 1.0, rng), 1800.0, 900.0, 1200.0), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.35, 0.12, 1.0, rng), 6000.0, 9000.0, 5000.0), 0, 0.18)   # swell
	var arp := [72, 76, 79]
	for i in arp.size():
		Synth.mix_into(b, _trumpet(Synth.midi_hz(arp[i]), int(0.12 * R)), int((0.08 + 0.1 * i) * R), 0.26)
	for n in [72, 76, 79, 84]:
		Synth.mix_into(b, _trumpet(Synth.midi_hz(n), int(1.0 * R), true), int(0.38 * R), 0.09)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.1, 0.002, 0.5, 1.0, rng), 8000.0, 6000.0, 5000.0), int(0.38 * R), 0.16)
	for i in 6:
		Synth.mix_into(b, _musicbox(Synth.midi_hz([84, 88, 91, 96, 100, 103][i]), 0.35), int((0.42 + 0.055 * i) * R), 0.16)
	return Synth.fade_tail(b, 0.08)


## MVP crown / podium crown (~0.9 s): glassy "pling-pling" up a fifth + shimmer, register follows the
## player's hiccup voice (v = pid).
func _gen_go_mvp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var hp: float = HICKS_PITCH[v % HICKS_PITCH.size()]
	var tr := clampi(int(round(6.0 * log(hp) / log(2.0))), -5, 5)
	Synth.mix_into(b, _bell(Synth.midi_hz(84 + tr), 0.7, 0.35), 0, 0.35)
	Synth.mix_into(b, _bell(Synth.midi_hz(91 + tr), 0.8, 0.4), int(0.09 * R), 0.4)
	Synth.mix_into(b, _celesta(Synth.midi_hz(96 + tr), 0.5), int(0.16 * R), 0.18)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.6, 0.05, 0.25, 1.0, rng), 9000.0, 7000.0, 4000.0), int(0.08 * R), 0.1)
	return Synth.fade_tail(b, 0.06)


## Versus draw end screen (~2.3 s, Music bus instead of the winner fanfare): short drum roll that
## fizzles, two deflated tuba/bassoon "wah-wah" steps down, then a hopeful "nochmal?" question up
## (A minor like the versus music), woodblock button.
func _gen_versus_match_draw(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.4)
	for i in 9:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.02, 1.0, rng), 2500.0, 2000.0, 2500.0), int(i * 0.05 * R), 0.2 - 0.012 * i)
	Synth.mix_into(b, _tuba(Synth.midi_hz(45), int(0.38 * R)), int(0.5 * R), 0.4)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(57), int(0.38 * R)), int(0.5 * R), 0.25)
	Synth.mix_into(b, _tuba(Synth.midi_hz(44), int(0.6 * R)), int(0.92 * R), 0.4)
	Synth.mix_into(b, _bassoon(Synth.midi_hz(56), int(0.6 * R)), int(0.92 * R), 0.25)
	Synth.mix_into(b, Synth.sweep(0.5, Synth.midi_hz(56), Synth.midi_hz(54), 2, 0.05, 0.3), int(0.92 * R), 0.1)
	for i in 3:   # "noch-mal?" rising
		Synth.mix_into(b, _marimba(Synth.midi_hz([69, 72, 76][i]), int(0.3 * R)), int((1.6 + 0.13 * i) * R), 0.4)
	Synth.mix_into(b, _musicbox(Synth.midi_hz(83), 0.5), int(1.99 * R), 0.25)
	Synth.mix_into(b, _woodblock(true), int(2.15 * R), 0.25)
	return Synth.fade_tail(b, 0.06)


## Podium block lands (~0.45 s): short whoosh into a wooden stage thump; v0 last places (low, dry),
## v1 2nd place, v2 winner (bigger, + low boom).
func _gen_vs_podium(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.14, 0.11, 0.02, 1.0, rng), 700.0, 2400.0 + 400.0 * v, 900.0), 0, 0.3)
	var at := int(0.12 * R)
	var f: float = [140.0, 175.0, 210.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.2, f * 1.4, f * 0.6, 0, 0.001, 0.06), at, 0.7)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.0005, 0.03, 1.0, rng), 1100.0, 700.0, 600.0), at, 0.5)
	Synth.mix_into(b, _woodblock(v == 2), at, 0.25)
	if v == 2:
		Synth.mix_into(b, Synth.sweep(0.35, 80.0, 40.0, 0, 0.002, 0.15), at, 0.6)
	return Synth.fade_tail(b, 0.03)


## Boss attack telegraph (~0.85 s = TELL_TIME, ends where the attack starts): warning riser + pulsing
## alarm that accelerates. v0 generic (spasm/spout/steam), v1 slam (heavy sub-riser + target-lock
## clicks), v2 inhale/suck (air sucked inward, falling noise).
func _gen_boss_tell(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.9)
	var base: float = [220.0, 110.0, 330.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.85, base, base * 2.0, 3, 0.25, 0.6), 0, 0.22)
	var t := 0.0
	var gap := 0.2
	while t < 0.78:   # accelerating alarm pips
		Synth.mix_into(b, Synth.sweep(0.05, base * 4.0, base * 4.2, 1, 0.002, 0.02, 0.3), int(t * R), 0.22)
		t += gap
		gap = maxf(gap * 0.72, 0.05)
	if v == 1:
		Synth.mix_into(b, Synth.sweep(0.85, 40.0, 75.0, 0, 0.3, 0.6), 0, 0.6)
		for k in 3:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), 3200.0, 3200.0, 900.0), int((0.05 + 0.06 * k) * R), 0.5)
	elif v == 2:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.85, 0.5, 0.2, 1.0, rng), 4000.0, 600.0, 1500.0), 0, 0.45)
	else:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.85, 0.6, 0.15, 1.0, rng), 900.0, 3500.0, 1500.0), 0, 0.3)
	return Synth.fade_tail(b, 0.02)


## Target lock (~0.45 s): metallic "klack" + two short beeps; v0 slam launch (target fixed),
## v1 whale dive lock (watery, lower).
func _gen_boss_lock(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	var f: float = 1800.0 if v == 0 else 1100.0
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.01, 1.0, rng), f * 1.6, f * 1.2, 700.0), 0, 0.6)
	Synth.mix_into(b, _bell(f * 0.5, 0.3, 0.08), 0, 0.2)
	for k in 2:
		Synth.mix_into(b, Synth.sweep(0.06, f, f, 1, 0.002, 0.03, 0.4), int((0.1 + 0.11 * k) * R), 0.25)
	if v == 1:
		Synth.mix_into(b, Synth.sweep(0.3, 300.0, 120.0, 0, 0.01, 0.1), int(0.05 * R), 0.35)   # bloop
	return Synth.fade_tail(b, 0.02)


## Boss phase change (game.boss_phase_changed, v = phase-2): the shockwave that shoves everyone away -
## sub drop + body slam at t=0 (hitstop), cracking crust, air-blast whoosh outwards; higher + longer per phase.
func _gen_boss_phase(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var ph := clampi(v, 0, 2)
	var dur := 1.1 + 0.15 * ph
	var b := Synth.buf(dur)
	var f0 := 62.0 + 8.0 * ph
	Synth.mix_into(b, Synth.sweep(0.55 + 0.1 * ph, f0, f0 * 0.5, 0, 0.002, 0.3), 0, 0.85)          # sub drop
	Synth.mix_into(b, Synth.sweep(0.12, 190.0 + 30.0 * ph, 80.0, 0, 0.001, 0.05), 0, 0.5)          # body slam
	Synth.mix_into(b, Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 0, 0.45)                           # transient
	for k in 3 + ph:                                                                                # crust cracks
		var at := int((0.03 + 0.05 * k + rng.randf_range(0.0, 0.03)) * R)
		var fc := rng.randf_range(1400.0, 2600.0) + 300.0 * ph
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), fc, fc * 0.9, 900.0), at, 0.28)
	var n := int((dur - 0.05) * R)                                                                  # air-blast whoosh
	var w := PackedFloat32Array()
	w.resize(n)
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var cut := lerpf(0.35, 0.04, k)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * cut
		w[i] = lp * pow(1.0 - k, 1.6) * minf(float(i) / (0.03 * R), 1.0)
	Synth.mix_into(b, w, int(0.02 * R), 0.55)
	var rt := 45 + 3 * ph                                                                           # rising minor-third brass hit
	for m in [rt + 12, rt + 15, rt + 19]:
		var f := Synth.midi_hz(m)
		Synth.mix_into(b, Synth.sweep(0.5 + 0.1 * ph, f * 0.97, f, 1, 0.004, 0.25, 0.35), int(0.04 * R), 0.09)
	return Synth.fade_tail(b, 0.05)


## ---- Doenermann: Doenerspiess-Rotation (diaphragm_boss P.SPIESS) ----------------------------------
## boss_spiess (Start der Rotation): Messer-Schliff am Spiess (resonantes Rauschen glissando hoch), schwerer
## Luftzug, Grillmotor springt an (brummender Saege-Hum, der hochdreht) + zwei Metall-Klacks. v1 = P3 (3 Arme, schneller).
func _gen_boss_spiess(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 1.5
	var b := Synth.buf(dur)
	var fast := 1.0 + 0.25 * v
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.45, 0.02, 0.2, 0.9, rng), 1800.0, 5200.0 * fast, 600.0), 0, 0.55)   # shhhing
	Synth.mix_into(b, _metal(rng, 920.0 + 120.0 * v, 0.08), int(0.38 * R), 0.35)                                       # klack
	Synth.mix_into(b, _metal(rng, 1240.0 + 120.0 * v, 0.06), int(0.5 * R), 0.25)
	var n := int(0.9 * R)                                                                                              # whoosh
	var w := PackedFloat32Array()
	w.resize(n)
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.3, sin(PI * k))
		w[i] = lp * sin(PI * k) * (0.6 + 0.4 * sin(TAU * 5.0 * fast * k))
	Synth.mix_into(b, w, int(0.3 * R), 0.9)
	var m := int(1.1 * R)                                                                                              # motor spin-up
	var mo := PackedFloat32Array()
	mo.resize(m)
	var ph := 0.0
	for i in m:
		var k := float(i) / m
		var f := lerpf(38.0, 70.0 * fast, sqrt(k))
		ph = fmod(ph + f / R, 1.0)
		mo[i] = (Synth.osc(3, ph, 0.5, f / R) * 0.6 + Synth.osc(1, fmod(ph * 2.0, 1.0), 0.5, 2.0 * f / R) * 0.2) * minf(k * 6.0, 1.0) * (1.0 - k) * (0.7 + 0.3 * sin(TAU * f * 0.25 * float(i) / R))
	Synth.mix_into(b, Synth.resonate(mo, 300.0, 520.0, 400.0), int(0.35 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.25, 90.0, 55.0, 0, 0.003, 0.1), int(0.36 * R), 0.4)
	return Synth.fade_tail(b, 0.08)


## boss_spiess_hit: Spiessarm trifft einen Spieler – Fleisch-Klatsch + Metall-Klong + kurzer Wisch zur Seite.
func _gen_boss_spiess_hit(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.07, 0.001, 0.025, 0.7, rng), 700.0, 420.0, 500.0), 0, 0.9)   # klatsch
	Synth.mix_into(b, Synth.sweep(0.12, 160.0 + 15.0 * v, 70.0, 0, 0.001, 0.05), 0, 0.6)                        # thump
	Synth.mix_into(b, _metal(rng, 610.0 + 70.0 * v, 0.07), int(0.004 * R), 0.32)                                # klong
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.02, 0.06, 0.6, rng), 2400.0, 900.0, 900.0), int(0.04 * R), 0.35)   # wisch
	return Synth.fade_tail(b, 0.05)


## ---- Springen / Ebenen -------------------------------------------------------------------------
## jump: kurzes "hupp" – Sohlen-Abdruck (Tick) + federnder Boing-Aufwaertsgleiter + Stoff-Wisch. Leise, 4 Varianten.
func _gen_jump(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	var f: float = 260.0 * pow(2.0, [0, 2, 4, 7][v % 4] / 12.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.008, 0.8, rng), 1500.0, 1500.0, 900.0), 0, 0.6)
	Synth.mix_into(b, Synth.sweep(0.18, f, f * 2.3, 2, 0.004, 0.08), int(0.01 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.18, f * 1.5, f * 3.4, 0, 0.004, 0.06), int(0.012 * R), 0.15)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.03, 0.05, 0.5, rng), 1200.0, 3500.0, 1400.0), int(0.02 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## land: v0 leicht (Tapp + Staub), v1 mittel (Plumps + Knie-Federn), v2 schwer (dumpfer Wumms + Staubwolke + Klapper).
## v0-2 light/medium/heavy, v3-5 alternates (other body pitch + scuff colour) so repeated landings rotate.
func _gen_land(rng: RandomNumberGenerator, v_in: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var v: int = v_in % 3
	var alt: int = v_in / 3
	var b := Synth.buf(0.35 + 0.15 * v)
	var low: float = [150.0, 110.0, 75.0][v] * (0.88 if alt == 1 else 1.0)
	Synth.mix_into(b, Synth.sweep(0.08 + 0.05 * v, low * 1.6, low, 0, 0.001, 0.035 + 0.03 * v), 0, 0.5 + 0.2 * v)
	var sc: float = 1150.0 if alt == 1 else 900.0
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.0005, 0.012, 0.8, rng), sc, sc * 2.0 / 3.0, 700.0), 0, 0.55)
	Synth.mix_into(b, Synth.noise(0.2 + 0.12 * v, 0.01, 0.06 + 0.04 * v, 0.25, rng), int(0.01 * R), 0.25 + 0.1 * v)
	if v >= 1:
		Synth.mix_into(b, Synth.sweep(0.1, 300.0, 520.0, 2, 0.005, 0.04), int(0.07 * R), 0.12)   # knee spring
	if v == 2:
		for k in 3:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 0.9, rng), 2600.0 + 400.0 * k, 2400.0, 800.0), int((0.06 + 0.05 * k + rng.randf_range(0.0, 0.02)) * R), 0.18)
	return Synth.fade_tail(b, 0.05)


## chili_pickup (aufheben, nicht essen): WARM + AUFSTEIGEND + DUR. Kleiner Knack, warmer Koerperton (Grundton
## eine Oktave tiefer, Dreieck), Dur-Arpeggio 1-3-5-8 hoch aus gefilterten Saege-Plucks (mittig, keine Glasspitzen).
## Kontrast zu water_pickup: tiefer Schwerpunkt (~1 kHz), Kontur hoch, Rhythmus 4 gleichmaessige 16tel.
func _gen_chili_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	var root: int = 62 + [0, 2, -2][v % 3]
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.025, 0.0005, 0.008, 0.7, rng), 1800.0, 1400.0, 900.0), 0, 0.15)   # knack
	var body := Synth.sweep(0.2, Synth.midi_hz(root - 12), Synth.midi_hz(root - 12) * 1.03, 2, 0.01, 0.07)
	Synth.mix_into(b, body, int(0.01 * R), 0.16)
	var notes := [0, 4, 7, 12]
	for i in notes.size():
		var f := Synth.midi_hz(root + notes[i])
		var at := int((0.02 + 0.055 * i) * R)
		Synth.mix_into(b, Synth.sweep(0.16, f, f, 2, 0.003, 0.07), at, 0.4 + 0.05 * i)   # warm triangle pluck
		Synth.mix_into(b, Synth.sweep(0.12, f * 2.0, f * 2.0, 0, 0.003, 0.04), at, 0.1)
	return Synth.fade_tail(b, 0.04)


## water_pickup: KUEHL + GLASIG + ABSTEIGENDER TROPFEN. Hoher Glas-Ping, zwei fallende Sinus-Tropfen (Quarte
## abwaerts, keine Terz -> neutral/kuehl), am Ende ein tiefer Blubb. Schwerpunkt hoch (~2-3 kHz), Kontur runter,
## Rhythmus: Ping - Tropf - Tropf (lang-kurz-kurz).
func _gen_water_pickup(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.48)
	var f0: float = 2093.0 * pow(2.0, [0, 2, -2][v % 3] / 12.0)
	Synth.mix_into(b, _bell(f0, 0.3, 0.09), 0, 0.4)
	Synth.mix_into(b, _bell(f0 * 1.5, 0.2, 0.05), 0, 0.12)
	Synth.mix_into(b, Synth.sweep(0.09, f0 * 0.84, f0 * 0.5, 0, 0.002, 0.035), int(0.13 * R), 0.45)
	Synth.mix_into(b, Synth.sweep(0.09, f0 * 0.63, f0 * 0.38, 0, 0.002, 0.035), int(0.22 * R), 0.4)
	Synth.mix_into(b, Synth.sweep(0.1, 520.0, 240.0, 0, 0.003, 0.04), int(0.31 * R), 0.14)   # blubb
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.04, 0.001, 0.012, 1.0, rng), 5200.0, 4000.0, 1500.0), int(0.13 * R), 0.08)   # spritz
	return Synth.fade_tail(b, 0.04)


## drop_ping (Drop erscheint, 3D): v0/1 Chili (warmes Dur-Quint-Blip hoch), v2/3 Wasser (Glas-Tropfen runter),
## v4/5 sonst (Gurke/Doener/Powerups: weiches Doppel-Glockerl). Kurz + leise, Sfx hebt die Tonhoehe je Ebene.
func _gen_drop_ping(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.3)
	var k := v % 2
	match v / 2:
		0:
			var f := Synth.midi_hz(67 + 2 * k)
			Synth.mix_into(b, Synth.resonate(Synth.sweep(0.1, f, f, 2, 0.003, 0.04), f * 2.5, f * 1.5, f * 1.5), 0, 0.5)
			Synth.mix_into(b, Synth.sweep(0.14, f * 1.5, f * 1.5, 3, 0.003, 0.06), int(0.06 * R), 0.45)
		1:
			var f := 1760.0 * pow(2.0, (2 * k) / 12.0)
			Synth.mix_into(b, _bell(f, 0.2, 0.06), 0, 0.5)
			Synth.mix_into(b, Synth.sweep(0.08, f * 0.6, f * 0.32, 0, 0.002, 0.03), int(0.07 * R), 0.4)
		_:
			var f := Synth.midi_hz(79 + 2 * k)
			Synth.mix_into(b, _bell(f, 0.2, 0.07), 0, 0.35)
			Synth.mix_into(b, _bell(f * 1.335, 0.2, 0.07), int(0.07 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## heartbeat (Low-HP, pro Spieler): lub-dub. Body 70-110 Hz (ueber dem Sub der Musik/Gefahr-Stem) + kurzer
## gedaempfter Haut-Klick fuer kleine Lautsprecher. v = leicht andere Koerper (no-repeat).
func _gen_heartbeat(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	var f: float = [95.0, 102.0, 90.0][v % 3]
	Synth.mix_into(b, Synth.sweep(0.12, f * 1.2, f * 0.8, 0, 0.004, 0.045), 0, 0.9)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.001, 0.006, 0.5, rng), 700.0, 500.0, 400.0), 0, 0.25)
	Synth.mix_into(b, Synth.sweep(0.12, f * 1.35, f * 0.95, 0, 0.004, 0.04), int(0.16 * R), 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.001, 0.006, 0.5, rng), 800.0, 600.0, 400.0), int(0.16 * R), 0.15)
	return Synth.fade_tail(b, 0.04)


## stomp (Sprung-Angriff, Core): wuchtiger Bass-Hit beim Aufschlag. v0 kurz/niedrig .. v2 aus grosser Hoehe:
## Sub-Drop + Koerper-Wumms + Boden-Knirschen + Truemmer-Klicks + tiefe Druckwelle.
func _gen_stomp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var dur := 0.7 + 0.2 * v
	var b := Synth.buf(dur)
	var f0 := 70.0 - 6.0 * v
	Synth.mix_into(b, Synth.sweep(0.45 + 0.15 * v, f0, f0 * 0.45, 0, 0.001, 0.18 + 0.08 * v), 0, 0.9)
	Synth.mix_into(b, Synth.sweep(0.14, 180.0, 60.0, 0, 0.001, 0.05), 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.09, 0.0005, 0.03, 0.9, rng), 900.0, 400.0, 900.0), 0, 0.5)
	Synth.mix_into(b, Synth.noise(0.3 + 0.1 * v, 0.003, 0.1 + 0.04 * v, 0.12, rng), 0, 0.45 + 0.1 * v)
	for k in 2 + 2 * v:
		var fc := rng.randf_range(1800.0, 3400.0)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.006, 1.0, rng), fc, fc * 0.9, 700.0), int((0.05 + rng.randf_range(0.0, 0.18 + 0.06 * v)) * R), 0.16)
	return Synth.fade_tail(b, 0.06)


## fall_respawn: Sturz ins Aus + Wiedereinstieg - Slide-Pfeife runter, "plopp" + aufsteigendes Glitzer-Arpeggio.
func _gen_fall_respawn(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(1.05)
	var n := int(0.38 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := 1500.0 * pow(0.22, k) * (1.0 + 0.02 * sin(TAU * 7.0 * float(i) / R))
		ph = fmod(ph + f / R, 1.0)
		w[i] = sin(TAU * ph) * minf(k * 20.0, 1.0) * (1.0 - 0.4 * k)
	Synth.mix_into(b, w, 0, 0.35)
	Synth.mix_into(b, Synth.sweep(0.08, 280.0, 900.0, 0, 0.002, 0.04), int(0.42 * R), 0.5)
	Synth.mix_into(b, Synth.noise(0.05, 0.001, 0.015, 0.6, rng), int(0.42 * R), 0.2)
	var notes := [79, 83, 86, 91]
	for i in notes.size():
		Synth.mix_into(b, _bell(Synth.midi_hz(notes[i]), 0.35, 0.12), int((0.5 + 0.06 * i) * R), 0.2)
	return Synth.fade_tail(b, 0.05)


## plat_step: Schritt auf einer Plattform. v0-3 Holz (Nachtmarkt-Kisten: hohles Klopfen),
## v4-7 Metall (Kuechen-Theke: gedaempftes Klonk), v8-11 Eis (Eisdiele: knirschiges Klicken). Kurz + leise.
func _gen_plat_step(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := Synth.buf(0.16)
	var j := rng.randf_range(0.92, 1.08)
	match v / 4:
		0:
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.018, 0.8, rng), 420.0 * j, 360.0 * j, 160.0), 0, 0.8)
			Synth.mix_into(b, Synth.sweep(0.07, 190.0 * j, 150.0 * j, 0, 0.001, 0.025), 0, 0.4)
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.004, 1.0, rng), 2200.0, 2200.0, 900.0), 0, 0.25)
		1:
			Synth.mix_into(b, _metal(rng, 520.0 * j, 0.025), 0, 0.35)
			Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.0005, 0.01, 0.9, rng), 1300.0 * j, 1100.0 * j, 500.0), 0, 0.6)
			Synth.mix_into(b, Synth.sweep(0.05, 160.0, 120.0, 0, 0.001, 0.02), 0, 0.3)
		_:
			for k in 3:
				var fc := rng.randf_range(2500.0, 4200.0)
				Synth.mix_into(b, Synth.resonate(Synth.noise(0.012, 0.0003, 0.004, 1.0, rng), fc, fc, 900.0), int(rng.randf_range(0.0, 0.02) * Synth.RATE), 0.45)
			Synth.mix_into(b, Synth.sweep(0.04, 4200.0 * j, 3900.0 * j, 0, 0.001, 0.012), 0, 0.12)
			Synth.mix_into(b, Synth.sweep(0.05, 130.0, 100.0, 0, 0.001, 0.02), 0, 0.35)
	return Synth.fade_tail(b, 0.02)


## ---- Knoedel-Hopser (W3+, springt auf Ebenen) ----------------------------------------------------
## kn_crouch (0,55 s Ansetzen = Ansage): Teig quetscht sich - matschiges Knautschen + angestrengtes,
## steigendes "hnnnng" (Saege durch Mund-Formanten) + kleines Knarzen. Endet kurz vor dem Absprung.
func _gen_kn_crouch(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	var f0 := 130.0 * pow(2.0, [0, 3, -2][v % 3] / 12.0)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.22, 0.01, 0.08, 0.5, rng), 480.0, 260.0, 180.0), 0, 0.6)
	var n := int(0.45 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(1.7, k) * (1.0 + 0.03 * sin(TAU * 9.0 * float(i) / R))
		ph = fmod(ph + f / R, 1.0)
		w[i] = (2.0 * ph - 1.0) * minf(k * 8.0, 1.0) * (0.4 + 0.6 * k) * minf((1.0 - k) * 12.0, 1.0)
	Synth.mix_into(b, Synth.resonate(w, 600.0, 900.0, 220.0), int(0.06 * R), 0.5)
	for k in 2:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.03, 0.001, 0.01, 0.7, rng), 1100.0 + 300.0 * k, 900.0, 300.0), int((0.15 + 0.17 * k) * R), 0.25)
	return Synth.fade_tail(b, 0.03)


## kn_jump: Absprung - federnder Teig-"bwoing" (Sinus 150 -> 520 Hz mit Wabbeln) + Luftzug.
func _gen_kn_jump(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.4)
	var f0 := 150.0 * pow(2.0, [0, 2, -3][v % 3] / 12.0)
	var n := int(0.32 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var f := f0 * pow(3.4, sqrt(k)) * (1.0 + 0.08 * sin(TAU * 18.0 * float(i) / R) * (1.0 - k))
		ph = fmod(ph + f / R, 1.0)
		w[i] = sin(TAU * ph) * minf(k * 40.0, 1.0) * pow(1.0 - k, 1.5)
	Synth.mix_into(b, w, 0, 0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.001, 0.015, 0.6, rng), 350.0, 300.0, 200.0), 0, 0.45)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.04, 0.1, 0.5, rng), 800.0, 2600.0, 1200.0), int(0.02 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## kn_land: matschiger Aufprall - nasser Teig-Klatsch + tiefer Plumps (Bass-Budget) + Schmatz-Blubber.
func _gen_kn_land(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, Synth.sweep(0.25, 95.0 + 8.0 * v, 45.0, 0, 0.001, 0.09), 0, 0.85)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.12, 0.0008, 0.04, 0.6, rng), 320.0 + 30.0 * v, 220.0, 260.0), 0, 0.9)
	Synth.mix_into(b, Synth.noise(0.06, 0.0005, 0.02, 0.35, rng), 0, 0.35)
	for k in 3 + v:
		Synth.mix_into(b, _bubble(rng, 250.0, 520.0), int((0.06 + 0.05 * k + rng.randf_range(0.0, 0.03)) * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.15, 0.02, 0.05, 0.4, rng), 700.0, 400.0, 300.0), int(0.08 * R), 0.25)
	return Synth.fade_tail(b, 0.05)


## jump_pad (game.jump_pad_used): Sprungpolster - Feder-Klong beim Eintreten + grosses federndes "BOOO-ING"
## (Sinus mit abklingendem Wabbeln) + Aufwaerts-Sweep (Pfeife + Luftzug), ~0.75 s. v = Tonhoehe.
func _gen_jump_pad(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.8)
	var f0: float = 110.0 * pow(2.0, [0, 2, -2][v % 3] / 12.0)
	Synth.mix_into(b, _metal(rng, 380.0 + 40.0 * v, 0.05), 0, 0.25)                                  # spring klong
	Synth.mix_into(b, Synth.sweep(0.08, 140.0, 70.0, 0, 0.001, 0.03), 0, 0.5)                         # pad thump
	var n := int(0.55 * R)
	var w := PackedFloat32Array()
	w.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := f0 * pow(4.0, k) * (1.0 + 0.18 * sin(TAU * 22.0 * t) * exp(-t * 6.0))
		ph = fmod(ph + f / R, 1.0)
		w[i] = (sin(TAU * ph) + 0.25 * sin(TAU * 2.0 * ph)) * minf(k * 60.0, 1.0) * pow(1.0 - k, 1.2)
	Synth.mix_into(b, w, int(0.01 * R), 0.6)
	Synth.mix_into(b, Synth.sweep(0.45, 700.0, 2600.0, 0, 0.05, 0.2), int(0.08 * R), 0.12)            # whistle up
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.5, 0.05, 0.18, 0.6, rng), 600.0, 3200.0, 1300.0), int(0.05 * R), 0.35)
	return Synth.fade_tail(b, 0.05)


## Hoehenwind loop (ambient_wind): two noise bands through a slowly wandering resonant filter (whistle),
## gusts from integer-cycle LFOs (seamless), rendered with pre-roll + equal-power wrap crossfade.
func _wind_bed(out: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var R := Synth.RATE
	var n := out.size()
	var xf := int(0.6 * R)
	var m := n + xf
	var raw := PackedFloat32Array()
	raw.resize(m)
	var lp := 0.0
	var lp2 := 0.0
	var bp_l := 0.0
	var bp_b := 0.0
	for i in m:
		var k := float(i) / n   # integer cycles over n -> modulation identical at i and i + n
		var gust := 0.55 + 0.25 * sin(TAU * 3.0 * k) + 0.15 * sin(TAU * 5.0 * k + 1.3) + 0.05 * sin(TAU * 11.0 * k + 0.4)
		var x := rng.randf_range(-1.0, 1.0)
		lp += (x - lp) * 0.12
		lp2 += (lp - lp2) * 0.02
		var body := (lp - lp2) * (0.6 + 0.4 * gust)
		var fc := 520.0 + 260.0 * sin(TAU * 2.0 * k + 0.7) + 120.0 * sin(TAU * 7.0 * k)
		var f := 2.0 * sin(PI * fc / R)
		bp_l += f * bp_b
		var hp := x * 0.5 - bp_l - 0.08 * bp_b
		bp_b += f * hp
		raw[i] = body * 0.8 + bp_b * 0.22 * gust * gust
	for i in n:
		if i < xf:
			var a := float(i) / xf
			out[i] += raw[i] * sqrt(a) + raw[n + i] * sqrt(1.0 - a)
		else:
			out[i] += raw[i]


## ---- Grabscher (Kueche, Kriech-Zombie: buddelt sich ein, Erdriss-Ansage, packt Spieler) ----------
## Zombie groan: jittery low glottal saw through two vowel formants (f1/f2 glide a->b), breathy noise,
## pitch curve f0 -> f1 over dur. Shared by spawn/burst/grab/release/die.
func _zgroan(rng: RandomNumberGenerator, dur: float, f0: float, f1: float, va: Vector2, vb: Vector2, breath := 0.35, gurgle := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int(dur * R)
	var src := PackedFloat32Array()
	src.resize(n)
	var ph := 0.0
	var jit := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.004
		var f := lerpf(f0, f1, k) * (1.0 + 0.12 * jit + gurgle * 0.18 * sin(TAU * 23.0 * t))
		ph = fmod(ph + f / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.05, 1.0) * minf((dur - t) / 0.12, 1.0)
		src[i] = (Synth.osc(3, ph, 0.5, f / R) * (1.0 - breath) + lp * breath * 2.0) * e
	var a := Synth.resonate(src.duplicate(), va.x, vb.x, 120.0)
	var b := Synth.resonate(src, va.y, vb.y, 200.0)
	for i in n:
		a[i] = tanh((a[i] + 0.6 * b[i]) * 1.6)
	return a


## Dirt: low rumble + crumbling soil grains + a few pebbles.
func _zdirt(rng: RandomNumberGenerator, dur: float, grains: int, thump := 0.0) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(dur)
	Synth.mix_into(b, Synth.noise(dur, 0.01, dur * 0.4, 0.06, rng), 0, 1.6)
	if thump > 0.0:
		Synth.mix_into(b, Synth.sweep(0.28, rng.randf_range(95.0, 120.0), 40.0, 0, 0.002, 0.12), 0, thump)
	for k in grains:
		var t := pow(rng.randf(), 1.4) * (dur - 0.05)
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.02, 0.0005, 0.008, 0.7, rng), rng.randf_range(1500.0, 2800.0), 1200.0, 700.0), int(t * R), rng.randf_range(0.15, 0.4))
	for k in 3:
		Synth.mix_into(b, Synth.sweep(0.02, rng.randf_range(900.0, 1600.0), 600.0, 2, 0.001, 0.012), int(rng.randf_range(0.0, dur - 0.05) * R), 0.2)
	return b


## Spawn (~0.8 s): drawn-out "uuurrgh" + shuffling knees on the tiles.
func _gen_gr_spawn(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.85)
	var f := 78.0 + 9.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.75, f, f * 0.82, Vector2(380, 900), Vector2(520, 1100), 0.3, 0.4), 0, 0.8)
	for k in 3:   # crawl shuffle
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.07, 0.01, 0.03, 0.5, rng), 1300.0, 900.0, 800.0), int((0.1 + 0.2 * k + rng.randf_range(0.0, 0.05)) * R), 0.35)
	return Synth.fade_tail(b, 0.04)


## Dig in (0.4 s DIG): grunt + quick frantic scratching into the soil.
func _gen_gr_dig(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.55)
	Synth.mix_into(b, _zgroan(rng, 0.22, 110.0 + 10.0 * v, 85.0, Vector2(600, 1000), Vector2(450, 900), 0.45), 0, 0.5)
	var t := 0.04
	while t < 0.42:
		var sc := Synth.resonate(Synth.noise(rng.randf_range(0.03, 0.05), 0.002, 0.025, 0.5, rng), rng.randf_range(1700.0, 2500.0), 1000.0, 600.0)
		Synth.mix_into(b, sc, int(t * R), rng.randf_range(0.3, 0.5))
		t += rng.randf_range(0.04, 0.07)
	Synth.mix_into(b, _zdirt(rng, 0.4, 8), int(0.12 * R), 0.6)
	return Synth.fade_tail(b, 0.03)


## Earth crack warning (exactly the 0.8 s CRACK, ends right before gr_burst): ground rumble swelling up,
## crack clicks accelerating, muffled groan from below. Positional = where the player will get grabbed.
const GR_CRACK_S := 0.8
func _gen_gr_crack(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var n := int((GR_CRACK_S - 0.015) * R)
	var b := PackedFloat32Array()
	b.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var k := float(i) / n
		ph = fmod(ph + lerpf(38.0, 70.0, k) * (1.0 + 0.05 * v) / R, 1.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.02, 0.07, k)
		b[i] = (Synth.osc(2, ph) * 0.7 + lp * 2.2) * lerpf(0.2, 1.0, k * k)
	var t := 0.05
	var gap := 0.16
	while t < GR_CRACK_S - 0.05:   # cracks speed up toward the burst
		var c := Synth.resonate(Synth.noise(0.025, 0.0003, 0.01, 1.0, rng), rng.randf_range(2200.0, 3600.0), 1600.0, 900.0)
		Synth.mix_into(b, c, int(t * R), lerpf(0.3, 0.75, t / GR_CRACK_S))
		t += gap * rng.randf_range(0.8, 1.2)
		gap = maxf(gap * 0.8, 0.04)
	var g := _zgroan(rng, 0.5, 70.0, 95.0, Vector2(300, 700), Vector2(380, 800), 0.4)
	var lp2 := 0.0
	for i in g.size():   # muffled: under the floor
		lp2 += (g[i] - lp2) * 0.08
		g[i] = lp2
	Synth.mix_into(b, g, int(0.25 * R), 1.4)
	return Synth.fade_tail(b, 0.01)


## Burst out (~0.7 s): dirt eruption thump + crumbling + short "RAAH!".
func _gen_gr_burst(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.75)
	Synth.mix_into(b, _zdirt(rng, 0.6, 14, 0.9), 0, 0.9)
	var f := 120.0 + 12.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.38, f * 1.25, f * 0.9, Vector2(700, 1150), Vector2(650, 1050), 0.35, 0.3), int(0.04 * R), 0.75)
	return Synth.fade_tail(b, 0.04)


## Grab (~0.6 s): wet slap on the ankle, grip squeeze, greedy "hnnngh".
func _gen_gr_grab(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.65)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.05, 0.0005, 0.02, 1.0, rng), 900.0, 600.0, 700.0), 0, 0.9)   # slap
	Synth.mix_into(b, Synth.sweep(0.1, 220.0, 120.0, 0, 0.001, 0.04), 0, 0.5)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.2, 0.05, 0.08, 0.4, rng), 500.0, 1400.0, 500.0), int(0.05 * R), 0.3)   # squeeze
	var f := 95.0 + 10.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.45, f, f * 1.15, Vector2(280, 2000), Vector2(300, 2200), 0.2, 0.6), int(0.12 * R), 0.6)   # "hnngh" (nasal)
	return Synth.fade_tail(b, 0.04)


## Release (~0.4 s): sticky "schlupp" pull-off + disappointed grunt down.
func _gen_gr_release(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.45)
	Synth.mix_into(b, Synth.sweep(0.08, 300.0, 900.0, 0, 0.002, 0.03), 0, 0.45)   # pop
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.06, 0.001, 0.02, 0.8, rng), 1200.0, 2400.0, 800.0), 0, 0.3)
	Synth.mix_into(b, _zgroan(rng, 0.3, 100.0 + 8.0 * v, 70.0, Vector2(500, 950), Vector2(400, 800), 0.4), int(0.08 * R), 0.55)
	return Synth.fade_tail(b, 0.03)


## Die (~0.9 s): groan sinking away + collapsing into a dirt pile.
func _gen_gr_die(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.95)
	var f := 105.0 + 10.0 * v
	Synth.mix_into(b, _zgroan(rng, 0.6, f, f * 0.55, Vector2(650, 1050), Vector2(350, 750), 0.35, 0.5), 0, 0.75)
	Synth.mix_into(b, _zdirt(rng, 0.5, 12, 0.4), int(0.35 * R), 0.7)
	return Synth.fade_tail(b, 0.05)


## Grabscher: player tears free ("LOSGERISSEN!", ~0.55 s): dirt/cloth rip noise sweeping up, whoosh,
## bright rising pluck (relief), the zombie's surprised "uh?" underneath.
func _gen_gr_break(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(0.6)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.16, 0.005, 0.06, 1.0, rng), 900.0, 4200.0, 900.0), 0, 0.8)   # rip
	for k in 5:
		Synth.mix_into(b, Synth.resonate(Synth.noise(0.015, 0.0005, 0.006, 1.0, rng), rng.randf_range(2000.0, 3500.0), 1500.0, 900.0), int(rng.randf_range(0.0, 0.12) * R), 0.4)
	Synth.mix_into(b, Synth.resonate(Synth.noise(0.3, 0.06, 0.1, 1.0, rng), 600.0, 2600.0, 1200.0), int(0.05 * R), 0.35)   # whoosh
	var r: int = 72 + [0, 2, 4][v % 3]
	for i in 3:
		Synth.mix_into(b, _marimba(Synth.midi_hz(r + [0, 4, 7][i]), int(0.18 * R)), int((0.08 + 0.06 * i) * R), 0.32)
	Synth.mix_into(b, _zgroan(rng, 0.2, 120.0, 170.0, Vector2(500, 1300), Vector2(600, 1500), 0.4), int(0.12 * R), 0.3)
	return Synth.fade_tail(b, 0.03)


## Theme wave "ZOMBIE-HORDE!" (~2 s): low brass "dun-dun-DUUN" (A minor, like the wave announcer),
## a choir of zombie groans swelling in, dirt thump on the hit.
func _gen_wave_zombies(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.1)
	var hits := [[0.0, 45, 0.22], [0.25, 45, 0.22], [0.55, 44, 1.1]]
	for h in hits:
		var at := int(float(h[0]) * R)
		var ln := int(float(h[2]) * R)
		Synth.mix_into(b, _tuba(Synth.midi_hz(int(h[1]) - 12), ln), at, 0.45)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(int(h[1])), ln, float(h[2]) > 0.5), at, 0.18)
		Synth.mix_into(b, _trumpet(Synth.midi_hz(int(h[1]) + 3), ln, float(h[2]) > 0.5), at, 0.12)
	Synth.mix_into(b, Synth.sweep(0.4, 90.0, 38.0, 0, 0.002, 0.18), int(0.55 * R), 0.6)
	Synth.mix_into(b, _zdirt(rng, 0.6, 10), int(0.55 * R), 0.5)
	for i in 4:   # groan choir
		var f: float = [70.0, 84.0, 98.0, 62.0][i]
		Synth.mix_into(b, _zgroan(rng, 1.3, f, f * 0.85, Vector2(400 + 60 * i, 900), Vector2(520, 1100 - 40 * i), 0.35, 0.4), int((0.5 + 0.08 * i) * R), 0.28)
	return Synth.fade_tail(b, 0.1)


## Theme wave "GEISTERSTUNDE!" (~2.2 s): midnight clock (3 deep bell strikes), theremin "uuuuo" glide
## above, airy whisper noise.
func _gen_wave_geister(rng: RandomNumberGenerator, _v: int) -> PackedFloat32Array:
	var R := Synth.RATE
	var b := Synth.buf(2.3)
	for i in 3:
		Synth.mix_into(b, _bell(Synth.midi_hz(57 if i < 2 else 52), 1.4, 0.7), int(i * 0.42 * R), 0.4 if i < 2 else 0.5)
	var n := int(1.7 * R)
	var th := PackedFloat32Array()
	th.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var t := float(i) / R
		var f := Synth.midi_hz(lerpf(76.0, 81.0, smoothstep(0.0, 0.4, k)) - 7.0 * smoothstep(0.55, 1.0, k)) * (1.0 + 0.012 * sin(TAU * 5.5 * t))
		ph = fmod(ph + f / R, 1.0)
		th[i] = sin(TAU * ph) * minf(t / 0.3, 1.0) * minf((1.7 - t) / 0.4, 1.0)
	Synth.mix_into(b, th, int(0.35 * R), 0.22)
	Synth.mix_into(b, Synth.resonate(Synth.noise(1.6, 0.5, 0.6, 1.0, rng), 2500.0, 5500.0, 1800.0), int(0.3 * R), 0.18)
	return Synth.fade_tail(b, 0.1)
