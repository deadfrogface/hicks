extends Node
## Teil 1 von res://scripts/audio/sfx.gd (nach Abhängigkeiten aufgeteilt, nur verschoben).
## Einstieg und Doku: res://scripts/audio/sfx.gd. Jeder Teil erbt vom vorigen; Namen hier hängen nur von diesem oder früheren Teilen ab.

## Beat clock (see header): n = beats / bars since the current song started.
signal beat(n: int)
signal bar(n: int)

const SfxGen = preload("res://scripts/audio/sfx_gen.gd")
const Manifest = preload("res://scripts/audio/audio_manifest.gd")

const NAMES := SfxGen.NAMES
const HICKS_PITCH := SfxGen.HICKS_PITCH
const PLAYER_VOICES := SfxGen.PLAYER_VOICES   # P1..P4 hicks voice params (pitch, formants, rasp, ...)
const POOL_SIZE := 14
const POOL_3D_SIZE := 20
const MAX_SAME_PER_FRAME := 3

## Per-sound base volume in dB.
const BusSetup = preload("res://scripts/audio/bus_setup.gd")
## Per-sound trim in dB. Samples are already loudness-normalised per category in the bake
## (see SfxGen.LOUDNESS_DB / audio/loudness.txt), so these are only mix tweaks.
const GAIN_DB := {
	"hicks": 0.0, "shot": -5.0, "hit": -3.0, "chili": -2.0, "water": -2.0,
	"burp": -1.0, "explode": -1.0, "enemy_die": -3.0, "boss": -1.0,
	"igel_fart": -1.0, "igel_roll": -5.0, "frog_yawn": -2.0, "frog_suck": -3.0,
	"frog_snap": -2.0, "combo": -3.0, "life_lost": 0.0, "boss_stinger": 0.0,
	"game_over": 0.0, "victory": 0.0,
	"llama_spit": -1.0, "puddle_splat": -2.0, "puddle_step": -5.0,
	"elite_spawn": -1.0, "elite_hit": -3.0, "elite_die": -1.0, "elite_tell": -3.0, "elite_stomp": -1.0,
	# Welt-Elites (world_elite.gd): tells = telegraph (clear, over the carpet), attacks heavy; boeller hiss is dense -> -2
	"elite_walze_tell": -2.0, "elite_boeller_tell": -3.5, "elite_frost_tell": -2.0, "elite_walze": -1.0, "elite_boeller": 0.0, "elite_frost": -1.5,
	"ui_move": -6.0, "ui_select": -2.0, "ui_back": -3.0, "ui_error": -3.0,
	"ui_join": -2.0, "ui_leave": -4.0, "title_hic": -9.0,
	"ui_pause": -2.0, "ui_unpause": -2.0,
	"mega_hicks": 1.0, "overheat": -4.0,
	"barrel_hit": -3.0, "barrel_break": -1.0, "crate_hit": -4.0, "crate_break": -1.0,
	"combo_tick": -7.0, "highscore": 0.0,
	"mint_spawn": -2.0, "mint_frost_hit": -2.0, "mint_die": -1.0, "emote": 0.0,
	"sprint_start": -7.0, "pickup": -3.0, "pickle_pickup": 0.0,
	"grill_burn": -3.0, "stall_creak": -3.0, "stall_crash": 0.0,
	"ice_slide": -4.0, "softserve_shot": -2.0, "softserve_hit": -2.0, "scoop_roll": -3.0, "scoop_split": -1.0, "scoop_die": 0.0,
	"softserve_tell": -3.0, "scoop_spawn": -3.0,
	"grillmeister_throw": -2.0, "grillmeister_sizzle": 0.0, "grillmeister_tell": -2.0, "grillmeister_intro": 0.0,
	"grillmeister_die": 1.0, "grillmeister_hit": -4.0,
	"eiskoenig_intro": 0.0, "eiskoenig_frost_tell": -1.0, "eiskoenig_frost": 0.0, "eiskoenig_throw": -2.0,
	"eiskoenig_hit": -4.0, "eiskoenig_die": 1.0,
	"suppenkasper_intro": 0.0, "suppenkasper_throw": -2.0, "suppenkasper_splash": -1.0, "suppenkasper_steam_tell": -1.0,
	"suppenkasper_steam": -1.0, "suppenkasper_hit": -4.0, "suppenkasper_die": 1.0,
	"zuckerwatte_intro": 0.0, "zuckerwatte_tell": -1.0, "zuckerwatte_puff": -2.0, "zuckerwatte_hit": -5.0,
	"zuckerwatte_split": -1.0, "zuckerwatte_die": 0.0, "zuckerwatte_flock_die": -6.0,
	"perk_offer": -2.0, "perk_pick": -2.0, "perk_timeout": -5.0,
	"versus_round_start": -2.0, "versus_round_win": -1.0, "versus_round_draw": -2.0, "versus_match_win": 0.0,
	"stats_tick": -8.0, "stats_done": -3.0, "miniboss_rage": 0.0,
	"gr_break": -2.0, "wave_zombies": 0.0, "wave_geister": 0.0,
	"gr_spawn": -6.0, "gr_dig": -4.0, "gr_crack": -1.0, "gr_burst": -2.0, "gr_grab": 0.0, "gr_release": -3.0, "gr_die": -3.0,
	"go_record": -2.0, "go_mvp": -4.0, "versus_match_draw": 0.0, "vs_podium": -4.0, "boss_tell": -3.0, "boss_lock": -4.0, "boss_phase": -2.0, "boss_spiess": -1.0, "boss_spiess_hit": -3.0, "jump": -7.0, "land": -5.0, "chili_pickup": -1.0, "water_pickup": -1.0, "stomp": 0.0, "fall_respawn": -2.0, "plat_step": -11.0, "kn_crouch": -2.5, "kn_jump": -7.0, "kn_land": -3.0, "jump_pad": -2.0, "edge_teeter": -9.0, "fall_warn": -6.0, "drop_ping": -9.0, "heartbeat": -8.0,
	"popcorn_spawn": -5.0, "popcorn_tell": -4.0, "popcorn_pop": -3.0, "popcorn_hit": -7.0, "popcorn_die": -3.0,
	"rutschkugel_spawn": -5.0, "rutschkugel_tell": -4.0, "rutschkugel_roll": -3.0, "rutschkugel_bounce": -2.0, "rutschkugel_hit": -6.0, "rutschkugel_die": -3.0,
	"mod_eiszeit": -2.0, "mod_nachtschicht": -2.0, "mod_glaskanone": -2.0, "mod_dauerhicks": -2.0, "mod_turbo": -2.0, "mod_gurkenregen": -2.0, "mod_generic": -2.0,
	"zapfenmoewe_spawn": -4.0, "zapfenmoewe_tell": -3.0, "zapfenmoewe_hit": -6.0, "zapfenmoewe_die": -3.0,
	"eiszapfen_tell": -3.0, "eiszapfen_impact": -2.0,
	"powerup_turbo": -2.0, "powerup_schild": -2.0, "shield_break": 0.0,
	"laternengeist_spawn": -4.0, "laternengeist_blink": -2.0, "laternengeist_tell": -4.0, "laternengeist_shot": -3.0, "laternengeist_hit": -5.0, "laternengeist_die": -3.0, "laternengeist_ember_hit": -6.0,
	"revive": -1.0, "arena_kueche": -2.0, "arena_nachtmarkt": -2.0, "arena_eisdiele": -2.0, "chain_zap": -3.0, "chain_chord": 1.0, "tutorial_prompt": -2.0, "tutorial_done": -2.0, "tutorial_hint": -4.0,
	"pretzel_whistle": -5.0, "pretzel_spawn": -4.0, "pretzel_hit": -5.0, "pretzel_dash": -3.0,
	"pretzel_rage": -2.0, "pretzel_die": 0.0,
	"whale_spawn": 1.0, "whale_spout": 0.0, "whale_steam": 0.0, "whale_dive": 0.0, "whale_crash": 1.0,
	"whale_hit": -4.0, "whale_die": 2.0, "whale_suck": 0.0, "whale_stinger": 0.0,
	"mole_dig": -3.0, "mole_emerge": -1.0, "mole_warn": -1.0, "mole_burp": 0.0,
}
## Alternative names -> canonical sound name (hick/hiccup are handled as "hicks").
const ALIASES := {
	"shoot": "shot", "schuss": "shot", "fire": "shot", "player_shot": "shot", "hicks_shot": "shot",
	"player_shoot": "shot", "player_fire": "shot",
	"gm_spawn": "grillmeister_intro", "gm_intro": "grillmeister_intro", "gm_throw": "grillmeister_throw",
	"gm_flambe_tell": "grillmeister_tell", "gm_flambe": "grillmeister_sizzle", "gm_sizzle": "grillmeister_sizzle",
	"gm_die": "grillmeister_die", "gm_hit": "grillmeister_hit", "sausage_land": "grill_burn",
	"grillmaster_intro": "grillmeister_intro", "grillmaster_spawn": "grillmeister_intro", "grillmaster_throw": "grillmeister_throw",
	"grillmaster_sizzle": "grillmeister_sizzle", "grillmaster_die": "grillmeister_die", "grillmaster_hit": "grillmeister_hit",
	"grillmaster_tell": "grillmeister_tell", "grill_boss_intro": "grillmeister_intro", "grill_boss_throw": "grillmeister_throw",
	"grill_boss_sizzle": "grillmeister_sizzle", "grill_boss_die": "grillmeister_die", "grill_boss_hit": "grillmeister_hit",
	"perk_tick": "perk_timeout", "perk_countdown": "perk_timeout", "perk_choose": "perk_pick", "perk_chosen": "perk_pick",
	"perk_select": "perk_pick", "perk_offered": "perk_offer",
	"vs_round_start": "versus_round_start", "round_start": "versus_round_start", "vs_countdown": "versus_round_start",
	"vs_round_won": "versus_round_win", "round_win": "versus_round_win", "vs_match_won": "versus_match_win",
	"match_win": "versus_match_win", "vs_round_draw": "versus_round_draw", "round_draw": "versus_round_draw",
	"count_tick": "stats_tick", "score_tick": "stats_tick", "stat_tick": "stats_tick", "stats_count": "stats_tick",
	"count_done": "stats_done", "stats_finish": "stats_done", "stats_complete": "stats_done",
	"gr_escape": "gr_break", "grabscher_break": "gr_break", "losgerissen": "gr_break", "wave_zombie": "wave_zombies", "wave_ghosts": "wave_geister", "wave_geist": "wave_geister",
	"grabscher_spawn": "gr_spawn", "grabscher_dig": "gr_dig", "grabscher_crack": "gr_crack", "grabscher_tell": "gr_crack", "gr_tell": "gr_crack",
	"grabscher_burst": "gr_burst", "grabscher_grab": "gr_grab", "grabscher_release": "gr_release", "grabscher_die": "gr_die", "gr_emerge": "gr_burst",
	"new_record": "go_record", "neuer_rekord": "go_record", "record": "go_record", "mvp": "go_mvp", "mvp_crown": "go_mvp", "crown": "go_mvp",
	"vs_draw": "versus_match_draw", "match_draw": "versus_match_draw", "podium": "vs_podium", "podest": "vs_podium",
	"doener_spiess": "boss_spiess", "spiess": "boss_spiess", "spiess_hit": "boss_spiess_hit", "doener_spiess_hit": "boss_spiess_hit",
	"pad_launch": "jump_pad", "sprungpolster": "jump_pad", "jumppad": "jump_pad", "pad_jump": "jump_pad",
	"knoedel_crouch": "kn_crouch", "knoedel_jump": "kn_jump", "knoedel_land": "kn_land", "kn_tell": "kn_crouch", "kn_stomp": "kn_land",
	"jump_stomp": "stomp", "stampf": "stomp", "ground_pound": "stomp", "player_stomp": "stomp", "stomp_land": "stomp", "jump_attack": "stomp",
	"respawn_fall": "fall_respawn", "fall_out": "fall_respawn", "fell_out": "fall_respawn", "out_of_bounds": "fall_respawn", "fall_reset": "fall_respawn",
	"platform_step": "plat_step", "step_platform": "plat_step", "player_jump": "jump", "jump_start": "jump", "springen": "jump", "landing": "land", "player_land": "land", "jump_land": "land", "landen": "land",
	"pickup_chili": "chili_pickup", "chili_collect": "chili_pickup", "pickup_water": "water_pickup", "pickup_wasser": "water_pickup", "wasser_pickup": "water_pickup", "water_collect": "water_pickup",
	"telegraph": "boss_tell", "boss_telegraph": "boss_tell", "target_lock": "boss_lock", "boss_target": "boss_lock",
	"lantern_spawn": "laternengeist_spawn", "lantern_blink": "laternengeist_blink", "lantern_tell": "laternengeist_tell", "lantern_shot": "laternengeist_shot",
	"lantern_hit": "laternengeist_hit", "lantern_die": "laternengeist_die", "laternen_geist_blink": "laternengeist_blink", "blink": "laternengeist_blink",
	"irrlicht": "laternengeist_shot", "irrlicht_shot": "laternengeist_shot", "irrlicht_hit": "laternengeist_ember_hit", "ember_hit": "laternengeist_ember_hit",
	"pc_spawn": "popcorn_spawn", "pc_tell": "popcorn_tell", "pc_pop": "popcorn_pop", "pc_hit": "popcorn_hit", "pc_die": "popcorn_die",
	"popcorn_tuete_die": "popcorn_die", "popcorn_burst": "popcorn_die",
	"rk_spawn": "rutschkugel_spawn", "rk_tell": "rutschkugel_tell", "rk_roll": "rutschkugel_roll", "rk_bounce": "rutschkugel_bounce",
	"rk_hit": "rutschkugel_hit", "rk_die": "rutschkugel_die", "rutsch_kugel_roll": "rutschkugel_roll",
	"zm_spawn": "zapfenmoewe_spawn", "zm_tell": "zapfenmoewe_tell", "zm_hit": "zapfenmoewe_hit", "zm_die": "zapfenmoewe_die",
	"ez_tell": "eiszapfen_tell", "ez_impact": "eiszapfen_impact", "icicle_tell": "eiszapfen_tell", "icicle_impact": "eiszapfen_impact",
	"powerup_shield": "powerup_schild", "shield_on": "powerup_schild",
	"schild_break": "shield_break", "shield_broken": "shield_break", "shield_pop": "shield_break",
	"lg_spawn": "laternengeist_spawn", "lg_blink": "laternengeist_blink", "lg_tell": "laternengeist_tell",
	"lg_shot": "laternengeist_shot", "lg_hit": "laternengeist_hit", "lg_die": "laternengeist_die",
	"lg_ember_hit": "laternengeist_ember_hit", "lg_irrlicht": "laternengeist_irrlicht", "lg_irrlicht_loop": "laternengeist_irrlicht",
	"lg_ember": "laternengeist_irrlicht", "irrlicht_loop": "laternengeist_irrlicht", "laternengeist_irrlicht_loop": "laternengeist_irrlicht",
	"rage": "miniboss_rage", "boss_rage": "miniboss_rage", "miniboss_raged": "miniboss_rage",
	"zw_spawn": "zuckerwatte_intro", "zw_intro": "zuckerwatte_intro", "zw_tell": "zuckerwatte_tell",
	"zw_puff": "zuckerwatte_puff", "zw_hit": "zuckerwatte_hit", "zw_split": "zuckerwatte_split",
	"zw_die": "zuckerwatte_die", "flock_die": "zuckerwatte_flock_die", "zw_flock_die": "zuckerwatte_flock_die",
	"zausel_spawn": "zuckerwatte_intro", "zausel_die": "zuckerwatte_die", "zausel_hit": "zuckerwatte_hit",
	"sticky_cloud": "zw_cloud", "zuckerwatte_cloud": "zw_cloud",
	"sk_spawn": "suppenkasper_intro", "sk_intro": "suppenkasper_intro", "sk_throw": "suppenkasper_throw",
	"sk_splash": "suppenkasper_splash", "sk_steam_tell": "suppenkasper_steam_tell", "sk_tell": "suppenkasper_steam_tell",
	"sk_steam": "suppenkasper_steam", "sk_hit": "suppenkasper_hit", "sk_die": "suppenkasper_die",
	"suppenkasper_spawn": "suppenkasper_intro", "soup_splash": "suppenkasper_splash", "steam_zone": "steam_hiss",
	"sk_steam_hiss": "steam_hiss", "sk_hiss": "steam_hiss",
	"ek_spawn": "eiskoenig_intro", "ek_intro": "eiskoenig_intro", "ek_frost_tell": "eiskoenig_frost_tell",
	"ek_tell": "eiskoenig_frost_tell", "ek_frost": "eiskoenig_frost", "ek_throw": "eiskoenig_throw",
	"ek_hit": "eiskoenig_hit", "ek_die": "eiskoenig_die", "eiskoenig_spawn": "eiskoenig_intro",
	"eiskoenig_tell": "eiskoenig_frost_tell", "eiskonig_spawn": "eiskoenig_intro", "ice_king_spawn": "eiskoenig_intro",
	"ice_king_hit": "eiskoenig_hit", "ice_king_die": "eiskoenig_die", "frost_circle": "eiskoenig_frost",
	"grillmeister_spawn": "grillmeister_intro", "grillmeister_flambe": "grillmeister_sizzle",
	"grillmeister_flambe_tell": "grillmeister_tell", "sausage_throw": "grillmeister_throw",
	"stall_fall": "stall_crash", "stall_tilt": "stall_creak", "grill_hot": "grill_burn",
	"ice_slip": "ice_slide", "eis_slide": "ice_slide", "eis_rutschen": "ice_slide", "slide_ice": "ice_slide", "player_slide": "ice_slide",
	"softeis_shot": "softserve_shot", "softeis_schuss": "softserve_shot", "softeis_fire": "softserve_shot", "softserve_fire": "softserve_shot",
	"softeis_kanone": "softserve_shot", "softserve_cannon": "softserve_shot", "ice_cream_shot": "softserve_shot", "softserve_squirt": "softserve_shot",
	"softeis_hit": "softserve_hit", "softeis_treffer": "softserve_hit", "softserve_splat": "softserve_hit", "ice_cream_hit": "softserve_hit", "softeis_splat": "softserve_hit",
	"kugel_roll": "scoop_roll", "kugel_rollen": "scoop_roll", "scoop_rolling": "scoop_roll", "ice_scoop_roll": "scoop_roll", "kugelkumpel_roll": "scoop_roll",
	"kugel_split": "scoop_split", "kugel_teilen": "scoop_split", "kugel_teilt": "scoop_split", "scoop_splits": "scoop_split", "kugelkumpel_split": "scoop_split",
	"kugel_die": "scoop_die", "kugel_tod": "scoop_die", "kugel_death": "scoop_die", "scoop_death": "scoop_die", "scoop_pop": "scoop_die", "kugelkumpel_die": "scoop_die",
	"ice_scoop_split": "scoop_split", "ice_scoop_die": "scoop_die",
	"softeis_tell": "softserve_tell", "softeis_charge": "softserve_tell", "softserve_charge": "softserve_tell",
	"scoop_hit": "softserve_hit", "kugel_hit": "softserve_hit", "kugel_spawn": "scoop_spawn", "kugelkumpel_spawn": "scoop_spawn",
	"pretzel_tell": "pretzel_whistle", "pretzel_signal": "pretzel_whistle", "pretzel_squad": "pretzel_whistle",
	"brezel_whistle": "pretzel_whistle", "brezel_tell": "pretzel_whistle", "brezel_die": "pretzel_die",
	"brezel_spawn": "pretzel_spawn", "brezel_hit": "pretzel_hit", "brezel_dash": "pretzel_dash",
	"brezel_rage": "pretzel_rage", "pretzel_death": "pretzel_die", "pretzel_crunch": "pretzel_die",
	"gurke_pickup": "pickle_pickup", "gurke": "pickle_pickup", "pickle": "pickle_pickup", "sour": "pickle_pickup",
	"item_pickup": "pickup", "sprint_whoosh": "sprint_start", "sprint_loop": "sprint",
	"wasabi_spawn": "whale_spawn", "wasabi_suck": "whale_suck", "wasabi_spout": "whale_spout",
	"wasabi_steam": "whale_steam", "wasabi_dive": "whale_dive", "wasabi_crash": "whale_crash",
	"wasabi_hit": "whale_hit", "wasabi_die": "whale_die", "wasabi_stinger": "whale_stinger",
	"wasabi_whale_spawn": "whale_spawn", "wasabi_whale_die": "whale_die", "whale_blow": "whale_spout",
	"whale_slam": "whale_crash", "whale_land": "whale_crash", "whale_submerge": "whale_dive", "whale_death": "whale_die",
	"peppermint_spawn": "mint_spawn", "peppermint_hit": "mint_frost_hit", "peppermint_frost_hit": "mint_frost_hit",
	"peppermint_die": "mint_die", "ghost_mint_spawn": "mint_spawn", "ghost_mint_hit": "mint_frost_hit",
	"ghost_mint_frost_hit": "mint_frost_hit", "ghost_mint_die": "mint_die", "mint_ghost_spawn": "mint_spawn",
	"mint_ghost_hit": "mint_frost_hit", "mint_ghost_die": "mint_die", "frost_hit": "mint_frost_hit",
	"mint_hit": "mint_frost_hit", "mint_death": "mint_die", "cold_shock": "mint_frost_hit", "frost_loop": "frost",
	"water_barrel_hit": "barrel_hit", "water_barrel_break": "barrel_break", "fass_hit": "barrel_hit", "fass_break": "barrel_break",
	"chili_crate_hit": "crate_hit", "chili_crate_break": "crate_break", "kiste_hit": "crate_hit", "kiste_break": "crate_break",
	"barrel_destroy": "barrel_break", "prop_splash": "puddle_splat", "barrel_splash": "puddle_splat",
	"water_splash": "puddle_splat", "prop_wobble": "crate_hit", "crate_destroy": "crate_break", "combo_hit": "combo_tick",
	"wave_start": "announce_wave", "boss_intro": "announce_boss", "last_player": "announce_last_player",
	"announce_last": "announce_last_player",
	"player_revive": "revive", "revived": "revive", "player_revived": "revive", "revive_sfx": "revive",
	"mole_burrow": "mole_dig", "mole_hide": "mole_dig", "mole_tunnel": "mole_dig", "mole_dig_in": "mole_dig",
	"mole_up": "mole_emerge", "mole_surface": "mole_emerge", "mole_out": "mole_emerge",
	"mole_warning": "mole_warn", "mole_rumble": "mole_warn", "mole_charge": "mole_warn", "mole_grumble": "mole_warn",
	"mole_pop": "mole_burp", "mole_burst": "mole_burp", "mole_ruelps": "mole_burp", "mole_rulps": "mole_burp",
	"burp_mole": "mole_burp", "mole_shock": "mole_burp", "mole_blast": "mole_burp", "mole_shockwave": "mole_burp",
	"mole_daze": "mole_dazed", "mole_stun": "mole_dazed", "mole_stunned": "mole_dazed", "mole_dizzy": "mole_dazed",
	"spit": "llama_spit", "lama_spit": "llama_spit", "llama": "llama_spit",
	"puddle": "puddle_splat", "splat": "puddle_splat", "spit_land": "puddle_splat",
	"puddle_sizzle": "puddle_step", "puddle_bubble": "puddle_step",
	"elite": "elite_spawn", "elite_death": "elite_die", "gold_elite_tell": "elite_tell", "gold_elite_stomp": "elite_stomp",
	"elite_move": "elite_stomp", "elite_shockwave": "elite_stomp",
	"ui_click": "ui_select", "ui_confirm": "ui_select", "ui_accept": "ui_select", "menu_select": "ui_select",
	"ui_cancel": "ui_back", "menu_back": "ui_back",
	"ui_focus": "ui_move", "ui_tick": "ui_move", "menu_move": "ui_move", "ui_nav": "ui_move",
	"ui_ready": "ui_select", "player_join": "ui_join", "player_joined": "ui_join", "player_leave": "ui_leave", "player_left": "ui_leave",
	"ui_hic": "title_hic", "logo_hic": "title_hic",
	"ui_deny": "ui_error",
	"hint": "tutorial_hint", "ui_hint": "tutorial_hint", "tutorial_tip": "tutorial_hint", "tip": "tutorial_hint", "hint_blip": "tutorial_hint",
}
## Max simultaneous voices per sound name (oldest same-name voice is stolen beyond that).
const VOICE_LIMIT := {
	"hicks": 8, "shot": 8, "hit": 6, "explode": 4, "enemy_die": 5, "burp": 4,
	"igel_roll": 3, "igel_fart": 3, "combo": 2, "boss_stinger": 1, "game_over": 1, "victory": 1,
	"puddle_step": 2, "elite_spawn": 2, "elite_hit": 3, "elite_tell": 2, "elite_stomp": 2,
	"elite_walze_tell": 2, "elite_boeller_tell": 2, "elite_frost_tell": 2, "elite_walze": 2, "elite_boeller": 2, "elite_frost": 2, "ui_move": 2, "ui_select": 2, "ui_back": 2, "ui_join": 2, "ui_leave": 2, "title_hic": 1,
	"ui_error": 1, "ui_pause": 1, "ui_unpause": 1,
	"mega_hicks": 4, "overheat": 2,
	"mole_dig": 3, "mole_emerge": 3, "mole_warn": 3, "mole_burp": 3,
	"mint_spawn": 3, "mint_frost_hit": 3, "mint_die": 3, "emote": 4,
	"sprint_start": 4, "pickup": 3, "pickle_pickup": 2,
	"ice_slide": 2, "softserve_shot": 4, "softserve_hit": 4, "scoop_roll": 2, "scoop_split": 3, "scoop_die": 3, "softserve_tell": 2, "scoop_spawn": 2,
	"grill_burn": 3, "stall_creak": 2, "stall_crash": 2, "grillmeister_throw": 3, "grillmeister_sizzle": 2,
	"grillmeister_tell": 1, "grillmeister_intro": 1, "grillmeister_die": 1, "grillmeister_hit": 3,
	"suppenkasper_intro": 1, "suppenkasper_throw": 2, "suppenkasper_splash": 3, "suppenkasper_steam_tell": 2,
	"suppenkasper_steam": 2, "suppenkasper_hit": 3, "suppenkasper_die": 1,
	"zuckerwatte_intro": 1, "zuckerwatte_tell": 2, "zuckerwatte_puff": 2, "zuckerwatte_hit": 3, "zuckerwatte_split": 2,
	"zuckerwatte_die": 1, "zuckerwatte_flock_die": 3,
	"perk_offer": 1, "perk_pick": 4, "perk_timeout": 1,
	"versus_round_start": 2, "versus_round_win": 1, "versus_round_draw": 1, "versus_match_win": 1,
	"stats_tick": 3, "stats_done": 1, "miniboss_rage": 1,
	"gr_break": 2, "wave_zombies": 1, "wave_geister": 1,
	"gr_spawn": 2, "gr_dig": 2, "gr_crack": 3, "gr_burst": 2, "gr_grab": 2, "gr_release": 2, "gr_die": 3,
	"go_record": 1, "go_mvp": 2, "versus_match_draw": 1, "vs_podium": 4, "boss_tell": 2, "boss_lock": 2, "boss_phase": 1, "boss_spiess": 1, "boss_spiess_hit": 2, "jump": 3, "land": 3, "chili_pickup": 2, "water_pickup": 2, "stomp": 2, "fall_respawn": 2, "plat_step": 3, "kn_crouch": 2, "kn_jump": 3, "kn_land": 3, "jump_pad": 2, "edge_teeter": 2, "fall_warn": 2, "drop_ping": 3, "heartbeat": 4,
	"popcorn_spawn": 2, "popcorn_tell": 2, "popcorn_pop": 2, "popcorn_hit": 2, "popcorn_die": 2,
	"rutschkugel_spawn": 2, "rutschkugel_tell": 2, "rutschkugel_roll": 2, "rutschkugel_bounce": 2, "rutschkugel_hit": 2, "rutschkugel_die": 3,
	"mod_eiszeit": 1, "mod_nachtschicht": 1, "mod_glaskanone": 1, "mod_dauerhicks": 1, "mod_turbo": 1, "mod_gurkenregen": 1, "mod_generic": 1,
	"zapfenmoewe_spawn": 2, "zapfenmoewe_tell": 2, "zapfenmoewe_hit": 2, "zapfenmoewe_die": 2, "eiszapfen_tell": 3, "eiszapfen_impact": 3,
	"powerup_turbo": 2, "powerup_schild": 2, "shield_break": 3,
	"laternengeist_spawn": 2, "laternengeist_blink": 3, "laternengeist_tell": 2, "laternengeist_shot": 3, "laternengeist_hit": 3, "laternengeist_die": 3, "laternengeist_ember_hit": 2,
	"eiskoenig_intro": 1, "eiskoenig_frost_tell": 2, "eiskoenig_frost": 2, "eiskoenig_throw": 2, "eiskoenig_hit": 3, "eiskoenig_die": 1,
	"revive": 2, "arena_kueche": 1, "arena_nachtmarkt": 1, "arena_eisdiele": 1, "chain_zap": 4, "chain_chord": 1, "tutorial_prompt": 1, "tutorial_done": 1, "tutorial_hint": 1,
	"pretzel_whistle": 2, "pretzel_spawn": 1, "pretzel_hit": 3, "pretzel_dash": 3, "pretzel_rage": 2, "pretzel_die": 3,
	"whale_spawn": 1, "whale_spout": 2, "whale_steam": 2, "whale_dive": 2, "whale_crash": 2, "whale_hit": 3,
	"whale_die": 1, "whale_suck": 2, "whale_stinger": 1,
	"elite_die": 3, "barrel_hit": 4, "barrel_break": 3, "crate_hit": 4, "crate_break": 3, "combo_tick": 3,
}
const VOICE_LIMIT_DEFAULT := 4
## Density ducking: each doubling of already-playing same-name voices lowers a new one by this.
const DENSITY_DB_PER_DOUBLING := 2.5
## Minimum seconds between two triggers of the same sound (extra calls are dropped).
const MIN_INTERVAL := {
	"puddle_step": 0.15, "puddle_splat": 0.05, "elite_spawn": 0.3, "elite_hit": 0.07, "elite_tell": 0.2, "elite_stomp": 0.12,
	"elite_walze_tell": 0.25, "elite_boeller_tell": 0.25, "elite_frost_tell": 0.25, "elite_walze": 0.15, "elite_boeller": 0.15, "elite_frost": 0.15,
	"elite_die": 0.08, "llama_spit": 0.06, "ui_move": 0.05, "ui_select": 0.04, "ui_back": 0.05, "title_hic": 0.2, "overheat": 0.15,
	"mint_spawn": 0.12, "mint_frost_hit": 0.06, "mint_die": 0.05,
	"ice_slide": 0.15, "softserve_shot": 0.04, "softserve_hit": 0.04, "scoop_roll": 0.1, "scoop_split": 0.05,
	"chain_chord": 0.15, "tutorial_prompt": 0.3, "tutorial_hint": 1.2, "grill_burn": 0.15, "grillmeister_hit": 0.05, "eiskoenig_hit": 0.06, "suppenkasper_hit": 0.06, "zuckerwatte_hit": 0.06, "perk_timeout": 0.3, "versus_round_start": 0.15, "versus_round_win": 0.5, "versus_round_draw": 0.5, "stats_tick": 0.03, "popcorn_spawn": 0.2, "popcorn_tell": 0.3, "popcorn_pop": 0.12, "popcorn_hit": 0.1, "popcorn_die": 0.08, "rutschkugel_spawn": 0.2, "rutschkugel_tell": 0.3, "rutschkugel_roll": 0.25, "rutschkugel_bounce": 0.08, "rutschkugel_hit": 0.08, "rutschkugel_die": 0.06, "zapfenmoewe_spawn": 0.2, "zapfenmoewe_tell": 0.15, "zapfenmoewe_hit": 0.08, "zapfenmoewe_die": 0.06, "eiszapfen_tell": 0.08, "eiszapfen_impact": 0.06, "powerup_turbo": 0.1, "powerup_schild": 0.1, "shield_break": 0.05, "laternengeist_spawn": 0.15, "laternengeist_blink": 0.06, "laternengeist_tell": 0.15, "laternengeist_shot": 0.08, "laternengeist_hit": 0.06, "laternengeist_die": 0.06, "laternengeist_ember_hit": 0.15, "stats_done": 0.3, "miniboss_rage": 0.5, "gr_break": 0.15, "wave_zombies": 2.0, "wave_geister": 2.0, "gr_spawn": 0.25, "gr_dig": 0.1, "gr_crack": 0.05, "gr_burst": 0.06, "gr_grab": 0.1, "gr_release": 0.1, "gr_die": 0.06, "go_record": 1.0, "go_mvp": 0.3, "vs_podium": 0.08, "boss_tell": 0.4, "boss_lock": 0.3, "boss_phase": 1.0, "boss_spiess": 0.5, "boss_spiess_hit": 0.08, "jump": 0.07, "land": 0.08, "chili_pickup": 0.12, "water_pickup": 0.12, "stomp": 0.1, "fall_respawn": 0.3, "plat_step": 0.06, "kn_crouch": 0.1, "kn_jump": 0.08, "kn_land": 0.07, "jump_pad": 0.1, "edge_teeter": 2.0, "fall_warn": 0.3, "drop_ping": 0.12, "zuckerwatte_flock_die": 0.05, "zuckerwatte_puff": 0.1, "zuckerwatte_tell": 0.3, "zuckerwatte_split": 0.1, "suppenkasper_splash": 0.05, "suppenkasper_steam_tell": 0.3, "suppenkasper_steam": 0.15, "suppenkasper_throw": 0.1, "eiskoenig_frost_tell": 0.3, "eiskoenig_frost": 0.15, "eiskoenig_throw": 0.1,
	"pretzel_whistle": 0.25, "pretzel_hit": 0.05, "pretzel_dash": 0.08, "pickup": 0.05,
	"barrel_hit": 0.03, "crate_hit": 0.03, "barrel_break": 0.04, "crate_break": 0.04, "combo_tick": 0.045,
	"whale_hit": 0.05, "pretzel_die": 0.05, "pretzel_spawn": 0.2, "pretzel_rage": 0.2, "scoop_die": 0.05, "scoop_spawn": 0.1,
	"softserve_tell": 0.2, "grillmeister_throw": 0.1, "grillmeister_tell": 0.3,
	"mole_dig": 0.04, "mole_emerge": 0.04,   # warn/burp: no interval, several moles may sync up
}
const PRIORITY := ["revive", "arena_kueche", "arena_nachtmarkt", "arena_eisdiele", "grillmeister_intro", "eiskoenig_intro", "eiskoenig_die", "suppenkasper_intro", "suppenkasper_die", "zuckerwatte_intro", "zuckerwatte_die", "perk_offer", "perk_pick", "perk_timeout", "versus_round_start", "versus_round_win", "versus_round_draw", "versus_match_win", "stats_done", "wave_zombies", "wave_geister", "go_record", "go_mvp", "vs_podium", "boss_tell", "boss_lock", "boss_phase", "boss_spiess", "stomp", "fall_respawn", "miniboss_rage", "chain_chord", "life_lost", "combo", "boss_stinger", "elite_spawn", "game_over", "victory", "mega_hicks", "mole_burp",
	"announce_wave", "announce_boss", "announce_last_player", "announce_revive", "highscore"]
const AUTO_PAUSE_FILTER := true
const PAUSE_CUTOFF_HZ := 700.0
const PAUSE_DB := -4.0
const PAUSE_SWEEP := 0.5
## Breather between waves (waves.wave_cleared -> next wave_started / music_wave): the arena music goes
## darker and a bit quieter (Music-bus low-pass ~2 kHz, -2.5 dB), kitchen stems drop to base+lead;
## everything opens again with the next wave (stage switch on the bar). Not during boss music.
const BREAK_LPF_X := 0.69      # pause-sweep position -> 20 kHz * (700/20000)^0.69 ~ 2 kHz
const BREAK_DB := -2.5
const BREAK_IN := 0.9
const BREAK_OUT := 0.45
var _break_on := false
var _break_x := 0.0
## Danger -> intensity stem (same stem as chili heat): enemy density (alive / 12) + hurt/downed players
## (whole team < 35 % HP + 2 enemies, or 12 enemies + half the team hurt; density alone never).
const DANGER_SCAN := 0.5
var _danger := 0.0
var _danger_t := 0.0
const EMOTE_THROTTLE := 0.35
const SPRINT_ON_DELAY := 0.08     # sprinting must hold this long before the loop starts
const SPRINT_OFF_DELAY := 0.25    # ... and be off this long before it stops (hysteresis)
const PICKLE_KINDS := ["gurke", "pickle", "gherkin", "gurkenglas", "sour"]
const PICKLE_TIME := 5.0
const CHAIN_DUCK_DB := -3.0
const INTRO_DUCK_DB := -6.0
const EK_DIE_DUCK_DB := -10.0       # eiskoenig_die: short near-silence for the shatter
const FLAMBE_DUCK_DB := -3.0       # grillmeister_sizzle (gm_flambe) whoosh
## Telegraph duck: boss_tell/boss_lock/gr_crack/kn_crouch dip the music + ambience (wind) through the stinger
## duck (_duck_for, same-depth requests only extend the hold -> no re-attack) and the carpet voices (shots,
## hits, steps) via _tell_x at fire time. Spam guard: >= TELL_SPAM_N tells in TELL_SPAM_WIN s -> half depth,
## the hold just keeps extending (one steady dip instead of pumping).
const TELL_DUCK_KEYS := ["boss_tell", "boss_lock", "gr_crack", "kn_crouch", "elite_walze_tell", "elite_boeller_tell", "elite_frost_tell"]
## Tells baked to the exact world_elite.gd TELL time -> only tiny pitch spread (duration stays within ~2 %).
const TELL_TIGHT_PITCH := ["elite_walze_tell", "elite_boeller_tell", "elite_frost_tell"]
const TELL_MUSIC_DB := -4.0
const TELL_CARPET_DB := -4.0
const TELL_HOLD := 0.35
const TELL_ATTACK := 0.03
const TELL_RELEASE := 0.6
const TELL_SPAM_N := 4
const TELL_SPAM_WIN := 4.0
var _tell_until := 0.0
var _tell_x := 0.0
var _tell_times: Array = []
## 4P chaos: SFX-bus envelope / voice count -> carpet voices up to CHAOS_CARPET_DB quieter and, above
## CHAOS_STEAL_X, limited to half their voice limit (new ones dropped), so tells + hiccups come through.
const CHAOS_CARPET_DB := 3.0
const CHAOS_ENV_FROM_DB := -14.0
const CHAOS_ENV_FULL_DB := -8.0
const CHAOS_STEAL_X := 0.5
var _chaos_x := 0.0
## Small level spread for repeated sounds (carpet, tier <= 2 and VOL_RAND_EXTRA), +- dB.
const VOL_RAND_DB := 1.0
const VOL_RAND_EXTRA := ["land", "jump_pad", "pickup", "chili_pickup", "water_pickup", "pickle_pickup", "burp", "kn_land",
	"gr_grab", "gr_release", "gr_break", "gr_burst", "enemy_die"]
const DUCK_ATTACK := 0.06          # s, one-pole in dB
const DUCK_RELEASE := 0.8
const STINGER_DENSITY_SCALE := 0.55  # at full density duck, stinger ducks are 55 % shallower (fewer pumps)
const AMB_SIDECHAIN_DB := 1.5      # extra ambience duck at full SFX density
const NIGHT_AMB_DB := -1.5         # night market bed (crowd chatter) sits lower than the kitchen
var _duck_reqs: Array = []         # [[amount_db, until_s], ...]
var _amb_duck_db := 0.0
const NIGHT_ARENAS := ["nachtmarkt", "night_market", "nightmarket", "night"]
## Arena change stinger (arena_<target>, v = stage): starts with the new track on its bar line,
## ducks music + ambience. Not on the first arena of a game (ARENA_STINGER_QUIET s after the game appears).
## Mini-boss music layer: while a mini boss (group "minibosses") lives, its stem (mb_<kind>_sN, same
## tempo/key/stage, sample-locked slot of the arena music's AudioStreamSynchronized) fades in on the
## first bar after its intro jingle and out on the next bar after it dies/frees. One layer at a time,
## newest boss wins. Kinds by script: suppenkasper -> sk (kueche), zausel -> zw + grill_master -> gm
## (nachtmarkt), eiskoenig -> ek (eisdiele); a boss outside its arena gets no layer.
const MB_KINDS := {"suppenkasper.gd": "sk", "zausel.gd": "zw", "grill_master.gd": "gm", "eiskoenig.gd": "ek"}
const MB_SLOTS := {"kueche": ["sk", "zh", "gs"], "night": ["zw", "gm", "zh", "gs"], "ice": ["ek", "zh", "gs", "i1", "i2", "i3", "wv"]}
## Eisdiele wave accents: own sample-locked slots next to the mb/theme slot (own gain, bar-synced), so
## W11-W15 each sound their own on top of the stage: W11 i1 glass harmonica + sleigh bells, W12 i2 pizzicato
## + snow crunch (under the ZOMBIE-HORDE layer), W13 i3 choir + storm + tom fills (under GEISTERSTUNDE),
## W14 Eiskoenig (ek), after he is gone / in the break wv = whale pre-roll (drone, sonar, whale call) into the
## W15 Wasabi-whale boss. Accents rest while a mini-boss lives and in the break (breather), except the
## pre-roll; -3 dB while a theme layer plays. Only baked stages get a slot (mb_i1_s2 ...).
const WAVE_ACCENT := {11: "i1", 12: "i2", 13: "i3", 14: "wv"}
const ACCENT_KINDS := ["i1", "i2", "i3", "wv"]
const ACC_FADE_IN := 0.5
const ACC_FADE_OUT := 0.9
const ACC_UNDER_THEME_DB := -3.0
var _accent := ""                 # wanted accent (scan)
var _acc_req := "-"               # pending bar-synced request ("-" none, "" off, kind)
var _acc_cur := ""
var _acc_up := false
var _acc_g := 0.0
var _acc_mul := 1.0
var _acc_applied := 0.0
var _wave_mb_gone := false        # a mini-boss left during this wave (W14: pre-roll may start)
## Theme waves (waves.theme_wave(n, theme) / waves.wave_theme, Gegner): the same layer slot plays mb_zh_sN
## (ZOMBIE-HORDE: dragging toms + groan drone + grumbling bassoon) or mb_gs_sN (GEISTERSTUNDE: theremin
## glides + clock ticks + airy pad) while no mini boss claims it; starts on the bar after the wave stinger,
## leaves on the bar after the next wave starts without a theme.
const THEME_LAYER := {"zombies": "zh", "geister": "gs"}
const THEME_LAYER_DELAY := 1.2      # s after the theme wave starts (stinger) before the layer may enter
var _theme_layer := ""
var _theme_t := 0.0
const MB_INTRO_S := 2.6             # s after the boss appears (intro jingle) before the layer may start
const MB_FADE_IN := 0.35
const MB_FADE_OUT := 0.6
const MB_SCAN := 0.25
var _mb_cur := ""                   # kind whose slot is (fading) audible
var _mb_g := 0.0                    # its linear gain
var _mb_up := false                 # fading in (true) or out
var _mb_req := "-"                  # pending request ("-" none, "" off, kind)
var _mb_req_after := 0.0
var _mb_seen := {}                  # instance id -> [first seen time, kind]
var _mb_scan_acc := 0.0
var _mb_applied := -1.0
var _mb_rage_on := false
## Versus (game.vs_round_started / vs_round_won / vs_match_won, auto-connected): countdown "3-2-1"
## spaced on the music beat (2 beats, capped by the round gap) so "LOS!" (versus_round_start v3, on
## vs_round_started) lands on the grid; versus_round_win in the winner's voice colour (pid, draw = v4,
## draw -> versus_round_draw "hm?", music duck); versus_match_win = big fanfare jingle (Music bus). Own music: game.versus -> "fight"
## resolves to versus_s0..s2 (A minor like the stingers, 176 BPM, same loop grid; s0 neutral, s1 someone
## leads, s2 match point), automatic at versus start, bar-synced switch on vs_round_started; coop -> back.
var _vs_t := 0.0                      # game time (pauses with the tree, follows time_scale)
var _vs_cd_at := -1.0                 # expected round start (game time); -1 = no countdown pending
var _vs_cd_next := 0                  # next count index 0..2
var _vs_cd_step := 0.7
var _vs_seen_pending := false
var _vs_stage := 0                    # versus music: 0 neutral, 1 someone leads, 2 match point
## Popcorn-Tuete (popcorn_tuete.gd, Gegner pc_* -> popcorn_*): spawn (bag rustle + kernel rattle), tell
## (0.9 s rising sizzle), pop (volley, pitch 0.88-1.15), hit (paper crunch, -7 dB, 0.1 s), die (bag burst).
## Rutsch-Kugel (Gegner rk_* -> rutschkugel_*): spawn, tell (0.7 s wind-up crunch), roll (1.2 s one-shot;
## loop_start("rk_roll", node) = node-bound icy roll loop), bounce (glassy, play("rk_bounce", pos, speed)
## -> pitch), hit, die (ice shards).
## Zapfen-Moewe (zm_* -> zapfenmoewe_spawn/tell/hit/die) + Eiszapfen (icicle.gd / versus hazard, ez_* ->
## eiszapfen_tell (0.9 s creak/crack warning, positional) / eiszapfen_impact (max 3 voices, 60 ms apart)).
## Versus power-ups (player.powerup / take_damage): powerup_turbo (howling riser + whoosh), powerup_schild
## (warm swell + glass ping), shield_break (glass shatter + energy collapse) – pitch toward the player's voice;
## turbo/schild run a quiet loop on the player while active.
## Laternen-Geist (lantern_ghost.gd): lg_spawn, lg_blink (glassy out/in teleport), lg_tell, lg_shot
## (+ hum loop "laternengeist_irrlicht" auto-attached to the new lantern_ember orb), lg_ember_hit, lg_hit, lg_die.
## Mini-boss rage (enemy_base.check_rage -> Sfx "miniboss_rage"): growl + brass stab (music duck -3 dB);
## while the newest mini boss rages (is_raging) its music layer is lifted by MB_RAGE_DB.
const MB_RAGE_DB := 2.0
var _mb_lift := 1.0
## Game over / stats screen: music_game_over() -> game_over jingle (-> highscore jingle on a new record)
## -> calm "stats_loop" fades in on the Music bus (STATS_FADE_IN). It fades out as soon as music
## starts again (new run / title) or the game node it belongs to is freed (reload_current_scene).
##   Sfx.play("stats_tick")            # one per count-up step; consecutive ticks (< 0.35 s) climb a
##                                     # major pentatonic; play("stats_tick", null, n) = explicit step n
##   Sfx.play("stats_done")            # numbers finished; play("stats_done", null, 1) = big (record)
const STATS_FADE_IN := 2.5
const STATS_FADE_OUT := 0.8
const STATS_GAP := 0.4               # s after the last jingle ends
var _stats_player: AudioStreamPlayer
var _stats_state := 0                # 0 off, 1 waiting for jingles, 2 playing / fading
var _stats_t := 0.0
var _stats_g := 0.0
var _stats_game: WeakRef
var _stats_tick_t := -10.0
var _stats_tick_n := 0
var _go_record := false
var _elite_burst := 0
var _elite_burst_t := -10.0
var _go_pending_t := -1.0            # run_stats_ready seen, game_over jingle not (yet) requested
var _run_stats: Array = []
const HS_SCRIPT := "res://scripts/highscore.gd"
## Perks (game.perk_offer(pid, ids) / perk_chosen(pid, id, level), auto-connected): offer jingle once
## per offer round on the next beat (music key, light duck), pick pling per player (level -> pitch,
## player colour, positional), countdown ticks for the last PERK_TICKS s of the earliest open offer.
const PERK_SIGNALS := {"perk_offer": "_on_perk_offer", "perk_chosen": "_on_perk_chosen"}
const PERK_DUCK_DB := -3.0
const PERK_BEAT_WAIT := 0.6         # s: no beat by then -> play anyway
const PERK_TICKS := 3               # ticks at 3, 2, 1 s left (last one higher)
const PERK_LEVEL_SEMIS := [0, 2, 4, 7, 9, 12]
var _perk_deadline := {}            # pid -> time the offer auto-picks
var _perk_offer_pending := -1.0     # time the offer jingle was requested (-1 = none)
var _perk_offer_last := -100.0
var _perk_tick_sec := -1
var _perk_pick_pid := -1
const ARENA_STINGER_DUCK_DB := -6.0
const ARENA_STINGER_QUIET := 4.0
const ARENA_STINGER_WAIT := 8.0      # s: no matching track switch by then -> drop it
## Arena-bound loops: released ARENA_SWEEP_S after leaving their arena if the owner is still around.
const ARENA_LOOPS := {"grill_sizzle": "night", "ice_slide": "ice", "scoop_roll": "ice", "steam_hiss": "kueche", "zw_cloud": "night"}
const ARENA_SWEEP_S := 1.5
var _stinger_pending := ""
var _stinger_until := 0.0
var _stinger_ok_after := 0.0
var _arena_sweep_at := -1.0
const ICE_ARENAS := ["eisdiele", "ice", "ice_cream", "icecream", "gelateria", "ice_parlour", "ice_parlor"]
const ICE_AMB_DB := 0.0
const SLIDE_ON := 0.45            # auto ice-slide loop: drift amount on/off (hysteresis)
const SLIDE_OFF := 0.25
var _ice := false
var _amb_ice := 0.0
var _ambient_ice_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _title_scene_id := 0
var _title_guard_until := -1.0
const TITLE_GUARD_S := 3.0
var _wind_x := 0.0
var _wind_target := 0.0
var _wind_scan := 0.0
const WIND_DB := 3.0      # vs the arena ambience base (wind_loop renders at -29 dB RMS)
const WIND_MIN := 0.6     # one player up (splitscreen: the rest stay on the ground)
const WIND_IN := 2.0
const WIND_OUT := 2.5
var _slide := {}                  # pid -> loop handle
const CHAIN_SIGNALS := ["hicks_chain", "chain_triggered", "hicks_chain_triggered", "chain"]
const CHAIN_MULTI_SIGNALS := ["hicks_chain_multi", "chain_multi"]
const REVIVE_SIGNALS := ["player_revived", "revived"]
const REVIVE_DEDUPE := 0.5         # s per pid (announce hook + signal for the same revive)
var _revive_last := {}
const CHAIN_DEDUPE_MS := 150  # hicks_chain + hicks_chain_multi same event: multi wins
var _chain_pending: Array = []
var _chain_multi_ms := -100000
## Frost status (set_frost)
const FROST_ON := 0.25
const FROST_OFF := 0.12
const FROST_HOLD := 0.4
const FROST_DECAY := 1.0        # per second after the hold
const CLASH_DB := -4.0          # frost + overheat on the same player: both loops this much quieter
const COMBO_TICK_DEGREES := [0, 2, 4, 7, 9]   # major pentatonic, octave per 5 levels
## Announcer queue
const ANNOUNCE_DUCK_DB := -6.0
const ANNOUNCE_GAP := 0.12      # s between queued lines
## queued lines older than this are dropped (boss stinger never)
const ANNOUNCE_MAX_WAIT := {"announce_wave": 3.0, "announce_boss": 5.0, "announce_last_player": 8.0, "announce_revive": 3.0}
const ANNOUNCE_KINDS := {"wave": "announce_wave", "boss": "announce_boss", "last_player": "announce_last_player",
	"last": "announce_last_player", "revive": "announce_revive"}
## Overheat loops (per player)
const OH_ON := 0.70
const OH_OFF := 0.62
const OH_KETTLE_ON := 0.90
const OH_KETTLE_OFF := 0.84
const OH_STEAM_DB := -6.0
const OH_KETTLE_DB := -9.0
const OH_SHARE_DB_PER_DOUBLING := 3.0   # several overheating players share one gain
const OH_SMOOTH := 0.15
const MEGA_DUCK_DB := -4.0
const MOLE_DUCK_DB := -3.0
## Heat music layer
const MHEAT_ON := 0.70
const MHEAT_OFF := 0.62
const MHEAT_IN := 0.8          # s, fade in (0 -> full)
const MHEAT_OUT := 1.5         # s, fade out
const MHEAT_MIN_LIN := 0.45    # layer gain at 70 % (-7 dB), 1.0 at 100 %
const MHEAT_RISE := 0.25       # smoothing of the hottest player's heat (s)
const MHEAT_FALL := 0.8
const MHEAT_PHASER_DEPTH := 0.5   # boss: phaser depth at full heat (0 = off)
const MHEAT_PHASER_COMP_DB := -4.5  # phaser sums dry+wet -> pull the music down by this at full depth
const CHILI_ON := 0.18
const CHILI_OFF := 0.12
const WATER_HOLD := 5.0
const RHYTHM_LIN := [0.0, 0.42, 0.68, 0.86, 1.0]   # gain by affected-player count 0..4
const RHYTHM_FADE := 0.45
## Sub-heavy sounds share one budget so booms don't stack into mud/clipping.
const SUB_GROUP := ["explode", "mega_hicks", "mole_burp", "mole_emerge", "boss", "elite_die", "elite_spawn", "elite_walze", "elite_boeller", "elite_frost",
	"barrel_break", "crate_break", "whale_crash", "whale_die", "stall_crash", "grillmeister_die", "eiskoenig_die", "eiskoenig_frost", "suppenkasper_die", "gr_burst", "boss_phase", "boss_spiess", "stomp", "kn_land"]
const SUB_LIMIT := 4               # non-priority sub sounds are dropped beyond this
const SUB_DB_PER_DOUBLING := 3.0
## Mix tiers (global voice budget): 3 = hiccups, player feedback, boss/enemy tells + boss attacks, jingles/UI;
## 2 = enemy hits/spawns/deaths/shots; 1 = ambient details. A full budget steals the lowest tier first (oldest),
## never a higher tier; tier 1 is dropped above GLOBAL_SOFT_LIMIT, tiers 1/2 get extra density ducking.
const GLOBAL_VOICE_LIMIT := 18       # voices across both pools (UI excluded)
const GLOBAL_SOFT_LIMIT := 12        # tier-1 details are dropped from here on
const TIER_DUCK_DB := {1: 4.0, 2: 3.0}   # extra duck at full budget (linear from 8 voices to the limit)
const TIER_DUCK_FROM := 8
const TIER_FEEDBACK := ["hicks", "mega_hicks", "burp", "life_lost", "revive", "pickup", "pickle_pickup", "chili", "water",
	"overheat", "emote", "shield_break", "chain_zap", "eiszapfen_impact", "elite_stomp", "elite_walze", "elite_boeller", "elite_frost", "heartbeat",
	"grillmeister_throw", "grillmeister_sizzle", "grillmeister_die", "eiskoenig_frost", "eiskoenig_throw", "eiskoenig_die",
	"suppenkasper_throw", "suppenkasper_steam", "suppenkasper_die", "zuckerwatte_puff", "zuckerwatte_split", "zuckerwatte_die",
	"whale_spawn", "whale_dive", "whale_crash", "whale_spout", "whale_suck", "whale_die", "explode", "gr_crack", "gr_grab", "gr_burst", "gr_break",
	"boss_spiess_hit", "land", "chili_pickup", "water_pickup", "jump_pad"]
const TIER_DETAIL := ["puddle_step", "sprint_start", "ice_slide", "scoop_roll", "rutschkugel_roll", "laternengeist_blink",
	"laternengeist_ember_hit", "stall_creak", "grill_burn", "mole_dig", "frog_suck", "igel_roll", "igel_fart",
	"zuckerwatte_flock_die", "frog_yawn", "whale_steam", "popcorn_hit", "puddle_splat", "jump", "plat_step"]
const TIER_TELL_SUFFIX := ["_tell", "_warn", "_intro", "_rage", "_whistle", "_stinger"]
var _tier_cache := {}
## Generic positional loops (loop_start/loop_stop). Streams come from SfxGen.MUSIC_TRACKS.
const LOOPS := {
	"mole_dazed": {"limit": 3, "db": -2.0, "cat": "ambient", "duration": 1.8},
	"sprint": {"limit": 4, "db": -1.0, "cat": "ambient", "duration": 0.0, "stream_pid": "sprint_p%d"},
	"grill_sizzle": {"limit": 3, "db": -2.0, "cat": "ambient", "duration": 0.0, "stream": "grill_sizzle_loop"},
	"ice_slide": {"limit": 2, "db": -4.0, "cat": "ambient", "duration": 0.0, "stream": "ice_slide_loop"},
	"laternengeist_irrlicht": {"limit": 4, "db": -2.0, "cat": "ambient", "duration": 0.0, "stream": "laternengeist_irrlicht_loop"},
	"zw_cloud": {"limit": 3, "db": -2.0, "cat": "ambient", "duration": 0.0, "stream": "zw_cloud_loop"},
	"steam_hiss": {"limit": 3, "db": -2.0, "cat": "ambient", "duration": 0.0, "stream": "steam_hiss_loop"},
	"turbo": {"limit": 4, "db": -2.0, "cat": "ambient", "duration": 6.0, "stream": "turbo_loop"},
	"schild": {"limit": 4, "db": -2.0, "cat": "ambient", "duration": 8.0, "stream": "schild_loop"},
	"rutschkugel_roll": {"limit": 3, "db": -1.0, "cat": "ambient", "duration": 0.0, "stream": "scoop_roll_loop"},   # only via loop_start(); play() = one-shot
	"scoop_roll": {"limit": 3, "db": -1.0, "cat": "ambient", "duration": 0.0, "stream": "scoop_roll_loop"},
	"grillmeister_sizzle": {"limit": 1, "db": 2.0, "cat": "ambient", "duration": 2.0, "stream": "grill_sizzle_loop"},
	"whale_suck": {"limit": 2, "db": 0.0, "cat": "ambient", "duration": 2.2, "stream": "whale_suck_loop", "rise": 1.5},
	"frost": {"limit": 4, "db": -3.0, "cat": "ambient", "duration": 3.0},
}
const LOOP_FADE_IN := 0.08
const LOOP_FADE_OUT := 0.15
const LOOP_DENSITY_DB := 2.0
const PRIORITY_BOOST_DB := 1.5
## Per-sound density ducking override (dB per doubling of same-name voices).
const DENSITY_OVERRIDE := {"shot": 3.5, "hicks": 1.5}   # hicks: 8 voices -> -4.8 dB (was -7.9), stays on top in 4P
const DYN_DUCK_MAX_DB := 4.0
const DYN_DUCK_START_DB := -20.0   # SFX-bus peak where ducking starts
const DYN_DUCK_FULL_DB := -8.0     # ... and reaches DYN_DUCK_MAX_DB
const DYN_DUCK_ATTACK := 0.22
const DYN_DUCK_RELEASE := 1.8
const MUSIC_DUCK_FLOOR_DB := -8.0
const CATEGORIES := ["voice", "impact", "ambient", "ui", "jingle", "music", "ambience"]
const SETTINGS_PATH := "user://audio.cfg"
const SETTINGS_BUSES := ["Master", "SFX", "Music", "Ambient"]
const AMBIENT_FADE := 1.5
const XFADE := 0.45               # equal-power crossfade (s) for music switches
const MUSIC_FADE_OUT := 0.6       # music(false) / game over fade (s)
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const TRACKS := ["title", "fight", "boss"]
const BOSS_VARIANTS := ["", "whale"]
const HICKS_RAND := 0.11          # +- random pitch per hiccup
const HICKS_OUTLIER_CHANCE := 0.1 # chance of a very high / very low hiccup
const HICKS_HEAT_PITCH := 0.15    # pitch raise at heat 1.0
const HICKS_JITTER := 0.012       # s, 0..this delay so 4P fire doesn't phase-lock
const SHOT_JITTER := 0.010
const SHOT_RAND := 0.04           # extra +- pitch on top of the 0.35 voice nudge
const STEM_OFF_DB := -60.0
const WAVE_FADE := 1.5            # seconds for stem fades
const DUCK_DB := -10.0

# --- 3D positional settings (applied to the AudioStreamPlayer3D pool in _ready) ---
## Inverse-distance falloff: gentle, never fully silent before max_distance.
@export var attenuation_model := AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
## Distance (m) at which volume starts dropping; large so all split-screen listeners hear it.
@export var unit_size := 18.0
## Beyond this distance (m) the sound is inaudible.
@export var max_distance := 100.0
## 0 = mono-ish, 1 = full panning. Reduced because several cameras share one output.
@export var panning_strength := 0.5
## Extra dB headroom for 3D sounds.
@export var max_db := 3.0

## Opt-in profiler (tests): usec per _process section + play() calls; see profile_snapshot().
var profile_enabled := false
var _prof := {}
var _prof_last := 0
var _prio_set := {}
var _bk_key := ""
var _bk_fam := ""
var _bk_bl := 1.0
var _bk_per_loop := 32
var _act_frame := -1
var _act := {}                 # key -> active voices (this frame)
var _act_voices := 0
var _sprint_acc := 0.0
var _loop_acc := 0.0
var _loops_dirty := false
var _oh_acc := 0.0
var _dd_acc := 0.0
const SLOW_TICK := 1.0 / 30.0  # loops / overheat parameter updates
const SPRINT_TICK := 0.05

var sfx_volume_db := 0.0
var music_volume_db := -6.0
var ambient_volume_db := -3.0
var autosave_settings := true
var _cat_vol := {}              # category -> linear 0..1
var _last_play := {}            # sound -> ticks msec of last trigger
var _save_due := -1.0
var _ambient_player: AudioStreamPlayer
var _amb_x := 0.0               # fade position 0..1
var _amb_dir := 0.0
var _amb_intensity := 0.5
var _dyn_duck_db := 0.0
var _player_nodes := {}        # pid -> WeakRef(Node3D)
var _oh := {}                  # pid -> overheat loop state
var _loops := []               # active loops: {h, key, node(WeakRef|null), pos, p3, p2, t, until, g, out}
var _loop_free3: Array[AudioStreamPlayer3D] = []
var _loop_free2: Array[AudioStreamPlayer] = []
var _loop_next := 1
var _sfx_env := 0.0
var _duck_db := 0.0            # tweened by stingers
var _wave_boost_db := 0.0
var _wave := 1
var _ann_queue := []          # [{key, arg, t}]
var _ann_busy_until := 0.0
var _ann_bypass := false
var _ann_last := {}            # key -> time last started
var _last_stream: AudioStream
var _hs_pending := false
var _hs_req_t := 0.0
var _pause_on := false
var _pause_manual := false
var _pause_x := 0.0          # 0 = open, 1 = fully filtered
var _pause_db := 0.0
var _boss_variant := ""        # "" = diaphragm boss music, "whale" = wasabi whale theme
var _beat_song := ""
var _beat_n := -1
var _bar_n := -1
var _beat_idx := -1
var _beat_player: AudioStreamPlayer = null
var _beat_key := ""
var _beat_wait_player: AudioStreamPlayer = null
var _beat_wait_pos := 0.0
var _sprint := {}              # pid -> {on, t_on, t_off, h}
var _sprint_manual := {}       # pid -> {on, node}
var _hicks_mode := {}          # pid -> {mode, until}
var _pickle_bank: Array = []   # [player][variant] pickle hiccups
var _last_pickle := {}
var _game_ref: WeakRef = null
var _game_scan_t := 0.0
var _night := false
var _arena := ""
var _amb_night := 0.0
var _ambient_night_player: AudioStreamPlayer
var _tut_ref: WeakRef = null
var _tut_step := -1
var _tut_done := false
var _last_emote := {}         # pid -> last emote style k
var _emote_t := {}             # pid -> last emote time (signal throttle)
var _frost := {}               # pid -> {lvl, t, on, h}
var _endless_stage := 0
var _endless_syncs := {}       # "endless_sN" -> AudioStreamSynchronized(full, heat)
var _mheat_manual := -1.0
var _mheat_smooth := 0.0
var _mheat_on := false
var _mheat_g := 0.0
var _mheat_comp_db := 0.0
const LAND_VARIANT := {"land_soft": 0, "land_light": 0, "land_low": 0, "land_mid": 1, "land_medium": 1, "land_hard": 2, "land_heavy": 2, "land_high": 2}
const LAND_H := [1.2, 3.0]      # fall height (m) thresholds light | medium | heavy
const JUMP_AUTO_VY := 6.5       # auto-detect: upward body velocity above the hiccup hop (HOP_VEL 5) = a real jump
const LAND_GRAVITY := 32.4       # player.gd GRAVITY 24 * FALL_MUL 1.35 (fall_speed -> height; 2.4 m jump = medium)
const LAND_AUTO_MIN_H := 0.9    # auto-detect: only drops above a hiccup hop (~0.5 m) make a landing sound
var _land_v := -1
var _force_v := -1              # stomp / plat_step variant for the next play()
var _stomp_t := {}              # pid -> time of last stomp (swallows the landed() thud of the same touch-down)
var _pst := {}                  # pid -> {"y": last y, "acc": step distance}
const STOMP_H := [3.5, 5.0]     # stomp = landing >= STOMP_MIN_H (2.6 m: platform drop v0, jump pad 4.5 m v1, higher v2)
const STEP_STRIDE := 1.7        # m per platform step (SPEED 8 -> ~4.7 steps/s)
const STEP_MIN_SPEED := 1.2
const STEP_MIN_Y := 0.3         # standing higher than this on a floor = platform / ramp / bridge
var _fell_t := {}               # pid -> last fall_respawn (s), dedup signal vs. fallback
## Hoehen-Cues: jump/land/jump_pad/stomp a bit brighter per level (tier 0 ground / 1 island / 2 upper level,
## from the y of the sound's player node or position; game.gd island tops 1.2-2.0 m, tier 2 3.5-3.8 m).
## Multiplies onto the usual pitch spread + pid voice; tells are not in the list.
const HEIGHT_PITCH_KEYS := ["jump", "land", "jump_pad", "stomp"]
const HEIGHT_TIER_Y := [0.5, 2.8]
const HEIGHT_PITCH := [1.0, 1.03, 1.06]
## Kanten-Warnung (_update_edge, 10 Hz): standing/creeping on a raised floor with a drop >= EDGE_DROP within
## EDGE_PROBE m (game.ground_height probes) for EDGE_HOLD s -> soft positional "edge_teeter" at the player.
## Re-arms only after EDGE_REARM s away from the edge, per player max one per EDGE_THROTTLE s. Running over the
## edge / jumping down (speed >= EDGE_SLOW or airborne) stays silent - normal platform gameplay.
## Below the arena floor (y < VOID_Y, falling): "fall_warn" whistle once, stopped on player.fell_out (the
## fall_respawn cue takes over) or when the player is caught (y back >= 0).
const EDGE_SCAN := 0.1
const EDGE_PROBE := 0.45
const EDGE_DROP := 1.0
const EDGE_MIN_Y := 0.9
const EDGE_SLOW := 1.5
const EDGE_HOLD := 0.5
const EDGE_REARM := 0.8
const EDGE_THROTTLE := 8.0
const VOID_Y := -0.8
var _edge := {}                 # pid -> {"near": s near, "away": s away, "armed": bool, "t": last cue, "fall": bool, "voice": player}
var _edge_acc := 0.0
## Drop-Spawn-Ping: pickup.gd nodes (group "pickups", kind) entering the tree -> soft 3D "drop_ping" at the drop
## (variant chili / water / other), pitch per level like the height cues but wider (+0/+6/+12 %).
## No spawn signal in game.gd (spawn_pickup) -> node_added + deferred check. Drop rain: max DROP_RAIN_N per s.
const DROP_TIER_PITCH := [1.0, 1.06, 1.12]
const DROP_RAIN_N := 3
const DROP_GRACE := 1.5        # no pings in the first s of a scene (initial layout)
var _drop_type := -1
var _drop_times: Array = []
var _scene_t0 := 0.0
var _scene_id := 0
## Low-HP-Herzschlag (_update_heart, polled 10 Hz via the players group cache): alive, not downed, hp < HB_ON of
## max_hp (off >= HB_OFF) -> lub-dub at the player (3D, so each split-screen camera hears its own player loudest),
## interval HB_SLOW (at HB_ON) .. HB_FAST (near 0). Several hurt players: -HB_SHARE_DB per doubling. Stops at
## heal / down / death / game over / pause / versus off; danger stem on -> HB_DANGER_DB (no stacking with it).
const HB_ON := 0.30
const HB_OFF := 0.36
const HB_SLOW := 0.95
const HB_FAST := 0.45
const HB_SHARE_DB := 3.0
const HB_DANGER_DB := -2.0
const HB_FADE_BEATS := 3       # first beats softer (fade in)
var _hb := {}                  # pid -> {"on": bool, "next": t, "n": beats}
var _hb_acc := 0.0
var _hb_db := 0.0
const RESPAWN_JUMP_Y := 3.0     # y rises this much in one frame from below -2 = _fall_respawn teleport
var _jump_api := false          # game calls jump/land itself -> auto-detection for that kind stops
var _land_api := false
var _air_auto := false
var _last_land_t := -1.0
var _air := {}                  # pid -> {"vy": float, "air": bool, "peak": float, "t_exp": float}
const BOSS_LIFT := [0.0, 0.0, 0.55, 0.85, 1.0]   # by phase digit of the playing boss key (boss_pN / whale_pN)
const BOSS_LIFT_DB := 4.5        # Music-bus high shelf at full lift
const BOSS_LIFT_IN := 0.8        # s ramp in (starts on the bar the phase loop switches)
const BOSS_LIFT_OUT := 1.5       # s ramp out after boss death
const BOSS_LIFT_COMP_DB := -1.2  # keep the music level steady while the shelf brightens it
var _blift := 0.0
var _blift_comp_db := 0.0
var _chili_on_pid := {}        # pid -> hysteresis flag
var _water_until := {}         # pid -> expiry (drink / wasser pickup)
var _rhy_chili_n := 0          # counts applied on the bar
var _rhy_water_n := 0
var _rhy_chili_want := 0
var _rhy_water_want := 0
var _rhy_chili_g := 0.0
var _rhy_water_g := 0.0
var _versus_syncs := {}
var _boss_syncs := {}
var _fight_sync: AudioStreamSynchronized
var _stem_tweens := {}
var _last_hick := {}           # bank index -> last variant index (legacy; RR uses _rr_*)
var _rr_bag := {}              # bag_key -> remaining variant indices
var _rr_last := {}             # bag_key -> last index (so a new bag doesn't start with it)
var _jitter_q: Array = []      # delayed hicks/shot emits: {t, key, stream, pitch, extra_db, pos, p3, pid}
var _heat := {}                # player id -> 0..1

var _bank := {}            # name -> Array[AudioStream]
