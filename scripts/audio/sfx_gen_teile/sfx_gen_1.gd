extends RefCounted
## Teil 1 von res://scripts/audio/sfx_gen.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx_gen.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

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
		var s := Synth.osc(3, ph) * saw + (Synth.osc(1, ph, duty) - (2.0 * duty - 1.0)) * (1.0 - saw)   # DC-free pulse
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
		src[i] = (Synth.osc(3, ph) * 0.7 + Synth.osc(1, ph, 0.3) * 0.3) * e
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
		b[i] = (Synth.osc(3, p1) + Synth.osc(3, p2) + Synth.osc(1, p3) * 0.8 + lp * 0.8) * e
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
		var flap := 0.55 + 0.45 * Synth.osc(1, fph, 0.6)          # lip flapping
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var e := minf(t / 0.015, 1.0) * (1.0 - pow(k, 3.0))
		b[i] = (Synth.osc(3, ph) * 0.6 + Synth.osc(1, ph, 0.2) * 0.3 + lp * 0.5) * flap * e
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
		src[i] = (Synth.osc(3, ph) * 0.7 + lp * (0.25 + 0.4 * k)) * e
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
			src[i] = Synth.osc(3, ph) * e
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
			tone[i] = (Synth.osc(3, p1) + Synth.osc(3, p2)) * pow(k, 1.6)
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
