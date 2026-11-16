## Sfx – audio autoload for HICKS!  (Autoload name: `Sfx`)
##
## Sounds are baked by Godot from code (scripts/audio/bake_audio.gd -> res://audio/**.wav,
## list in scripts/audio/audio_manifest.gd). If a baked file is missing, that variant is
## synthesized at runtime via sfx_gen.gd (identical audio). Works with the Dummy driver.
##
## Beat clock (for dancing visuals): signals on the Sfx autoload
##   Sfx.beat.connect(func(n: int): ...)   # n = beat count since the current song started (0, 1, ...)
##   Sfx.bar.connect(func(n: int): ...)    # n = bar count (4 beats), fires together with the downbeat
##   Sfx.get_bpm() -> float                # 0 if no music; title ~132, fight ~165, boss/whale per phase
##   Sfx.get_beat_phase() -> float         # 0..1 inside the current beat (0 = on the beat)
##   Timing = active music player's playback position + time since last mix - output latency, on the
##   track's own 16th grid (MUSIC_TRACKS / STEPS_PER_BEAT), so it follows loops, crossfades and tempo
##   changes (boss phases, endless stages). Counting restarts when the song changes (title/fight/boss);
##   phase/stage switches keep counting. Only emitted while music plays.
##
## Sprint: automatic – Sfx polls group "players" (property `sprinting` == true and alive) and runs a
##   per-player pant + tippy-steps loop (voice per pid, max 4, quiet) with a "sprint_start" whoosh.
##   Manual override: Sfx.set_sprint(pid, on, node = null).
## Pickups: automatic – connects game.pickup(pid, kind) / game.sour_changed(pid, on) (node in group
##   "game"). kind "gurke" -> "pickle_pickup" (jar plop + sour "ääh" in player voice) and pickle hiccups
##   for 5 s; other kinds -> generic "pickup" plop. Manual: Sfx.set_hicks_mode(pid, "pickle", 5.0)
##   ("" = normal). Pickle hiccups: faster/higher/shorter + sour squeak (hicks_pickle_p*_v*).
## Hiccup chain (2+ players hiccup within 0.2 s): Sfx.play_chain(length, pids = [], pos = null)
##   -> "chain_zap" at each involved player (or pos) + "chain_chord" (2 = fifth, 3 = major triad,
##   4 = maj9 + glitter arp; sung by the hiccup voices, transposed to the running music's key,
##   priority, short music duck). Also play("chain_zap", pos), play("chain_chord", null, length).
##   Automatic if the game node (group "game") has signal hicks_chain / chain_triggered / chain
##   and hicks_chain_multi(players, hits) (3/4 chain, wins over a same-frame hicks_chain)
##   with args (length, pids[, pos]) or (pids[, pos]).
## Tutorial: "tutorial_prompt" (pling + tiny hic echo) when a new hint shows, "tutorial_done" (check
##   jingle) when the step's action was done – automatic by watching the game's "Tutorial" node
##   (scripts/input/tutorial.gd: step / _done_at). UI category, global, also plays while paused.
## Night market (arena "nachtmarkt"): automatic via game.arena_changed(name) (+ game.arena_name at
##   connect) or Sfx.set_arena(name): fight/endless music switches to the night variant (erhu lead,
##   lantern bells, wok/woodblock percussion; same tempo/stage/heat layer) at the next bar, the arena
##   ambience crossfades to the night-market loop (crowd babble, lantern hum, wok sizzles). Other
##   arena -> back. Hazards: loop_start("grill_sizzle", node, dur) / loop_stop(node), play("grill_burn"),
##   play("stall_creak"), play("stall_crash").
## Arena rotation (game.ARENA_CYCLE kueche W1-5 / nachtmarkt W6-10 / eisdiele W11-15, cyclic): every
##   arena_changed crossfades music family + ambience at the next bar; the new track starts with a
##   one-bar stinger arena_<target> (v = stage: key + tempo of the target music, ducks music/ambience),
##   not on the first arena of a game. Arena-bound loops (grill_sizzle, ice_slide, scoop_roll) left
##   over after a change are released after ARENA_SWEEP_S. music_wave(n) also falls back from a dead
##   boss's music to fight if nobody switched back.
## Eisdiele (arena "eisdiele", W11-15 +15k): same automatic path as the night market -> ice_s0..s6 music
##   (celesta arp, glockenspiel line, spoon-on-glass tinks; same tempo/stage/heat layer, bar-synced)
##   and the eisdiele ambience (fridge hum in the bass budget, waffle-cone cracks), crossfade both ways.
##   Players drifting on the ice get an automatic per-player ice_slide loop (velocity vs. stick,
##   arena traction). SFX: ice_slide (one-shot; loop via loop_start("ice_slide", node)),
##   softserve_shot, softserve_hit, scoop_roll (one-shot; loop via loop_start("scoop_roll", node)),
##   scoop_split, scoop_die – aliases softeis_*, kugel_*, eis_*, ice_cream_*, scoop_* (see ALIASES).
## Grillmeister mini boss: grillmeister_intro (prio jingle, ducks music), grillmeister_throw,
##   grillmeister_sizzle (one-shot; loop via loop_start), grillmeister_tell, grillmeister_hit,
##   grillmeister_die – aliases gm_*, grillmaster_*, grill_boss_*.
## Eiskoenig mini boss (eisdiele W14/W29, scripts/enemies/eiskoenig.gd, frost_circle.gd): eiskoenig_intro
##   (global jingle, intro duck), eiskoenig_frost_tell, eiskoenig_frost (frost wave), eiskoenig_throw,
##   eiskoenig_hit (throttled), eiskoenig_die (shatter + melt, short deep duck) – aliases ek_*.
## Suppenkasper mini boss (kueche W4/W19, scripts/enemies/suppenkasper.gd, soup_blob.gd, steam_zone.gd):
##   suppenkasper_intro (global jingle, v by wave, intro duck), _throw, _splash, _steam_tell, _steam,
##   _hit (throttled, 3 voices), _die – aliases sk_*; loop "steam_hiss" via loop_start(node).
## Zuckerwatte-Zausel mini boss (nachtmarkt W8/W23, scripts/enemies/zausel.gd, sticky_cloud.gd):
##   zuckerwatte_intro (calliope + music box, v by wave, intro duck), _tell, _puff, _hit (throttled),
##   _split, _die, _flock_die (tiny pop, 3 voices, 50 ms) – aliases zw_*, flock_die; loop "zw_cloud".
## Pretzel gang: pretzel_spawn, pretzel_whistle (= pretzel_tell), pretzel_dash, pretzel_rage,
##   pretzel_hit, pretzel_die (positional; aliases brezel_*).
##
## Wasabi whale boss
##   Sounds (positional): whale_spawn, whale_spout, whale_steam, whale_dive, whale_crash, whale_hit,
##       whale_die, whale_suck (one-shot via play) – aliases wasabi_*.
##   Suction loop: Sfx.loop_start("whale_suck", node, dur) / Sfx.loop_stop(node); pitch rises over dur.
##   Music: boss variant "whale" (own theme, phases 1-4, own stingers) – picked automatically when
##       music_track("boss") / music_boss_phase() runs while a whale is in group "bosses";
##       explicit: music_track("boss_whale"), music_track("boss", "whale"), music_boss_variant("whale").
##
## Public API
##   Sfx.play(sfx_name: String, pos = null, player_id: int = -1) -> void
##       sfx_name: "hicks", "shot", "hit", "chili", "water", "burp", "explode", "enemy_die",
##                 "boss", "igel_fart", "igel_roll", "frog_yawn", "frog_suck", "frog_snap",
##                 "combo", "life_lost", "boss_stinger", "game_over", "victory",
##                 "llama_spit", "puddle_splat", "puddle_step", "elite_spawn", "elite_hit",
##                 "elite_die", "ui_move", "ui_select", "ui_back", "ui_error", "ui_pause", "ui_join", "ui_leave", "title_hic",
##                 "ui_unpause"  (aliases: "hick", "hiccup" + ALIASES below; unknown -> push_warning)
##                 ui_* sounds always play globally (pos ignored).
##       pos:      Vector3 or Node3D -> positional AudioStreamPlayer3D (pooled)   [default for 3D]
##                 null / Vector2 / Node2D / anything else -> global AudioStreamPlayer (pooled)
##                 If pos is a Node with a `pid` property and player_id == -1, pid is used.
##       player_id: 0..3 = that player's hiccup voice; also nudges "shot"/"burp" pitch.
##                 -1 = random voice. >= 4 wraps with extra pitch.
##                 For "combo" this is the combo LEVEL (1 = lowest ping, rises per level).
##   Sfx.play_hicks(player_id: int = 0, pos = null) -> void   # = play("hicks", pos, player_id)
##   Sfx.play_combo(level: int, pos = null) -> void           # = play("combo", pos, level)
##   Sfx.play_combo_tick(level: int, pid := -1, pos = null)   # tiny soft blip per combo hit, pitch rises
##       pentatonically per level, glitter from level 8; throttled (>= 45 ms apart, max 3 voices)
##   Props (positional, impact): "barrel_hit", "barrel_break" (water barrel), "crate_hit", "crate_break"
##       (chili crate); aliases water_barrel_*, chili_crate_*, fass_*, kiste_*; "prop_hit"/"prop_break"
##       pick barrel vs crate from the node (prop.gd `kind`, else name/groups/script containing
##       barrel|fass|water, else crate); barrel_break already contains the water gush + splash
##       (extra splash: "prop_splash"/"barrel_splash" -> puddle_splat)
##   Sfx.music_highscore() / play("highscore")  # triumphant 3.6 s jingle on the Music bus.
##       After game over: plays right AFTER the game_over jingle (queued, either call order works,
##       0.25 s grace for the other call); otherwise immediately (stops the music like victory).
##   Sfx.music_paused(on: bool)   # soft low-pass sweep (+ -4 dB) on the Music bus; also automatic
##       when the SceneTree is paused while music runs (AUTO_PAUSE_FILTER)
##   music_track("menu") = "title" (own theme: 16 bars, hiccup hook)
##   Emote: auto-connected to Inputs.emote(pid) (deferred, if the signal exists); throttled 0.35 s per
##       player; play("emote", node, pid) = taunt in the player's voice (yodel / giggle / raspberry,
##       3 per player, never the same twice in a row)
##   Peppermint ghost (positional): "mint_spawn", "mint_frost_hit", "mint_die"
##       aliases peppermint_*, ghost_mint_*, mint_ghost_*, frost_hit, mint_hit
##   Frost status: Sfx.loop_start("frost", player_node, duration) (generic loop, max 4, pitch from the
##       node's pid voice) or comfortably Sfx.set_frost(pid, amount 0..1, node = null): amount is held
##       0.4 s then decays (1/s) unless refreshed -> just call it while the cold acts; loop on >= 0.25,
##       off < 0.12, louder with amount. With overheat at the same time both loops are mixed quieter.
##   Endless music: music_wave(n) for n >= 11 (non-boss waves) switches "fight" to endless stage
##       1 + (n - 11) / 2 (max 6): +1 semitone and +6 BPM per stage, denser drums; bar-synced
##       crossfade; heat layer works there too. Boss waves (n % 5 == 0) keep the stage.
##   Sfx.set_heat(player_id: int, heat: float, pos_or_node = null) -> void
##       heat 0..1 (values > 1 are treated as 0..100). Raises that player's hiccup pitch and
##       drives the per-player overheat loop: steam hiss from 70 % (off below 62 %), kettle
##       whistle + alarm beeps from 90 % (off below 84 %); volume/pitch/pulse rise with heat.
##       Position: pos_or_node, else the last Node3D that played a sound with that pid
##       (e.g. player.gd's Sfx.play(..., self, pid)), else global. 4 players share a gain.
##   play("overheat", pos, pid)   # one-shot: steam burst (>=70 %) or kettle+alarm (>=90 %)
##   play("mega_hicks", pos, pid) # hic-hic-HIIICK + sub/boom; player voice; priority, ducks music
##   Burp mole: play("mole_dig"/"mole_emerge"/"mole_warn"(0.8 s, ends right before the burst)/
##       "mole_burp"(priority, light duck), node)
##   Sfx.loop_start(name: String, node_or_pos = null, duration: float = 0.0) -> int   # handle, -1 = unknown
##       positional loop that follows the Node3D and stops by itself when the node leaves the tree
##       (or after `duration` s if > 0). Same node + same name -> returns the running handle.
##       Loops: "mole_dazed" (max 3 at once, oldest is replaced). play("mole_dazed", node) = 1.8 s loop.
##   Sfx.loop_stop(handle_or_node_or_name) -> void   # int handle, Node (all its loops) or loop name
##   Announcer (global, priority, music duck -6 dB; queued so it never overlaps another announcer
##   line or the boss-phase stinger – a boss stinger jumps the queue):
##     Sfx.announce(kind: String, arg := -1)   # kind: "wave" (arg = wave n), "boss",
##         "last_player" (arg = pid -> ends with that player's hicks), "revive" (arg = pid)
##     = play("announce_wave", null, n) / "announce_boss" / "announce_last_player" / "announce_revive"
##     aliases: wave_start, boss_intro, last_player (announce("revive") still works)
##   Revive: play("revive", player, pid) – rising hiccup arp + pad swell in the player's colour;
##     automatic via player.gd revive() -> announce("revive", pid) and, if present,
##     game signal player_revived(player|pid) / revived (has_signal, freed-safe, 0.5 s dedupe per pid).
##     aliases: player_revive, revived, player_revived
##   PLAYER_VOICES (P1..P4): hicks pitch + timbre per pid – see sfx_gen.gd PLAYER_VOICES:
##     P1 "hic" mid/round | P2 "hiip" high/squeaky | P3 "hupp" low/buzzy | P4 "heck" nasal/raspy.
##     mega_hicks, overheat one-shots (whistle) and the kettle loop use the same colour.
##   Heat music layer (automatic via set_heat): hottest player (smoothed) >= 70 % fades in the
##       fight_heat stem (latin/chili percussion + mariachi chip trumpets, 0.8 s in, -7..0 dB for
##       70..100 %), < 62 % fades it out (1.5 s). Boss tracks: a mild phaser shimmer on the Music bus.
##   Sfx.music_heat(x: float) -> void   # manual heat intensity 0..1; x < 0 = back to automatic
##   Sfx.music_heat_level() -> float     # current layer gain 0..1 (debug/tests)
##   Chili / water rhythm stems (automatic): fight_chili / *_water, sample-locked on every arena,
##       stage, versus and boss/whale / miniboss stack. Chili = Latin bongo/guiro/shaker while
##       set_heat >= 18 % (off 12 %); water = drippy pluck/marimba 16ths while sour/pickle or
##       after play("water")/pickup water (5 s). Intensity by number of affected players
##       (1..4 → -7.5..0 dB), fade in/out starts on the bar. Mid-high only (bass budget).
##   Sfx.music_rhythm_level(kind: String) -> float  # "chili" | "water", current gain 0..1
##       Hiccups: 7 baked variants / player (round-robin bag, no repeat until the bag is empty),
##       player voice colour, random +-11 % pitch, 0..12 ms timing jitter, ~10 % squeaky/deep outliers.
##       Shot: 7 transients, same round-robin (per pid), micro pitch + 0..10 ms jitter; aliases shoot/schuss/fire.
##   play("boss_stinger", null, phase)  # phase 1..4 stinger (ducks the music briefly)
##   Sfx.stop_all() -> void            # stop all SFX (not music)
##
## Music (global, seamless loops; tracks: "title", "fight", "boss")
##   Sfx.music(on: bool, track: String = "") -> void
##       music(true)  -> resumes the last track, or "title" if none was played yet
##                       (backwards compatible with the old single loop)
##       music(true, "fight") == music_track("fight");  music(false) stops.
##   Sfx.music_track(track: String) -> void   # "title" | "fight" | "boss" (uses current boss phase)
##       Switching while music plays happens on the next bar line (no tempo glitch).
##   Sfx.music_boss_phase(phase: int, stinger: bool = true) -> void
##       1..4, each phase is a faster baked loop; if the boss loop is playing it switches on
##       the next bar, keeping the bar position. On an actual phase change a stinger plays
##       (unless stinger == false) and the music ducks briefly. Leaving "boss" resets the phase.
##   Sfx.music_wave(wave: int) -> void
##       Fight intensity by wave: stems fade in over ~1.5 s (W1 base, W2 +lead, W3 +extra,
##       W4+ +hiccup-gag layer, W6+ slightly louder). Stems play sample-locked in one
##       AudioStreamSynchronized. If neither fight nor boss is playing, starts "fight".
##   Sfx.current_track() -> String
##
## Buses (created at runtime if missing; both send to Master): "SFX", "Music".
##   Sfx.set_bus_volume(bus: String, linear: float) -> void   # 0..1, 0 = mute
##   Sfx.get_bus_volume(bus: String) -> float                 # 0..1 (0 if muted)
##   Sfx.sfx_volume_db / Sfx.music_volume_db : float          # extra per-player offsets
##   Layout reference: res://audio/default_bus_layout.tres (project.godot not changed).
##
## Mixer categories (internal gains on top of the buses; linear 0..1, 0 = silent):
##   "voice", "impact", "ambient", "ui", "jingle" (SFX by SfxGen.CATEGORY), "music" (all
##   music players), "ambience" (the arena ambience loop).
##   Sfx.set_category_volume(cat: String, linear: float) -> void
##   Sfx.get_category_volume(cat: String) -> float
##   Bus volumes incl. Master: set_bus_volume("Master" | "SFX" | "Music" | "Ambient", linear)
##   Sfx.save_settings() -> void / Sfx.load_settings() -> void   # user://audio.cfg
##       Loaded automatically at startup; set_bus_volume/set_category_volume autosave
##       (debounced) while `autosave_settings` is true.
##
## Arena ambience (Ambient bus, well below the music):
##   Sfx.ambient(on: bool) -> void                 # 1.5 s fade in/out, seamless loop
##   Sfx.ambient_intensity(x: float) -> void       # 0..1 (default 0.5): -9 dB .. +3 dB
##
## Mix priorities / dynamic ducking:
##   PRIORITY sounds (life_lost, combo, boss_stinger, elite_spawn, game_over, victory, ui_*)
##   get +PRIORITY_BOOST_DB, skip density ducking and are never stolen by other voices.
##   Music AND ambience are ducked (SFX never): stingers/chain/intro/flambé set hold-type
##   duck requests (deepest active wins, retriggers only extend the hold -> no re-attack
##   pumping; attack DUCK_ATTACK, release DUCK_RELEASE), plus a slow SFX-density duck
##   (SFX-bus peak follower + voice count, up to DYN_DUCK_MAX_DB, attack 220 ms, release
##   1.8 s). Music takes min(stinger, density) (not the sum), floor MUSIC_DUCK_FLOOR_DB.
##   Ambience follows the same envelope plus AMB_SIDECHAIN_DB extra from SFX density so
##   chatter/sizzle never masks hiccups (targets: audio/loudness.txt "mix targets").
##   Tiers (_tier): 3 = hicks, player feedback, tells/intros/boss attacks, jingles, UI; 2 = enemy hits/spawns/
##   deaths; 1 = ambient details (TIER_DETAIL / ambient category). Global budget GLOBAL_VOICE_LIMIT voices:
##   a full budget steals lowest tier first (oldest), never a higher tier (tier 3 may overrun into free
##   voices); tier 1 is dropped from GLOBAL_SOFT_LIMIT on; tiers 1/2 get TIER_DUCK_DB extra at full budget.
##   Stinger ducks scale down by STINGER_DENSITY_SCALE while the density duck is already active.
##
## Throttling: besides voice limits, MIN_INTERVAL spaces out repeated triggers of the same
## sound (e.g. puddle_step from several puddles/players, elite_spawn for a whole wave).
##
## 3D tuning (split-screen with up to 4 listeners -> gentle falloff), see @export vars below.
extends Node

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
	"puddle_step": 0.15, "puddle_splat": 0.05, "elite_spawn": 0.3, "elite_hit": 0.07, "hit": 0.08, "elite_tell": 0.2, "elite_stomp": 0.12,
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
var _hicks_bank := []      # player index -> Array[AudioStream]
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool_i := 0
var _pool3d_i := 0
var _rng := RandomNumberGenerator.new()
var _frame_counts := {}
var _frame := -1
var _gen: SfxGen
var _baked_count := 0
var _synth_count := 0
var _raw_count := 0           # baked WAVs read without the import cache (fallback)

const UI_MOVE_REPEAT_WIN := 0.22   # ui_move within this of the previous one = held stick repeat
const UI_MOVE_REPEAT_DB := -4.0
const UI_MOVE_REPEAT_MIN := 0.11
const JOIN_STAGGER := 0.16          # several joins at once (autojoin, 4 pads) -> one after the other
var _ui_move_last := -10.0
var _join_q: Array = []             # [key, pid]
var _join_next := 0.0

var _music_player: AudioStreamPlayer          # the active (newest) music player
var _music_players: Array[AudioStreamPlayer] = []   # ring of 3 for crossfades
var _jingle_player: AudioStreamPlayer
var _music := {}             # baked track key ("title", "boss_p2", ...) -> AudioStreamWAV
var _music_on := false
var _cur_key := ""           # key currently assigned to the player
var _want_key := ""          # key that should be playing
var _last_track := ""        # "title" | "fight" | "boss" (for music(true))
var _boss_phase := 1
var _switch_bar := -1        # bar index (0..7) at which to switch, -1 = immediately
var _switch_deadline := 0.0
var _last_pos := 0.0
var _render_queue: Array[String] = []
var _music_thread: Thread
var _thread_key := ""
var _sfx_bus := &"Master"
var _music_bus := &"Master"


func _enter_tree() -> void:
	BusSetup.ensure()   # SFX + Music buses, Master limiter, SFX compressor
	_sfx_bus = SFX_BUS if AudioServer.get_bus_index(SFX_BUS) != -1 else &"Master"
	_music_bus = MUSIC_BUS if AudioServer.get_bus_index(MUSIC_BUS) != -1 else &"Master"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	_connect_ui_inputs.call_deferred()
	_rng.randomize()
	if AudioServer.get_bus_index(_sfx_bus) == -1:
		_enter_tree()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = _sfx_bus
		add_child(p)
		_pool.append(p)
	for i in POOL_3D_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = _sfx_bus
		p3.attenuation_model = attenuation_model
		p3.unit_size = unit_size
		p3.max_distance = max_distance
		p3.panning_strength = panning_strength
		p3.max_db = max_db
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		_pool3d.append(p3)
	for i in 3:
		var mp := AudioStreamPlayer.new()
		mp.bus = _music_bus
		mp.volume_db = -80.0
		mp.set_meta("x", 0.0)      # equal-power fade position 0..1 (gain = sin(x*pi/2))
		mp.set_meta("dir", 0.0)    # +1 fading in, -1 fading out, 0 steady
		add_child(mp)
		_music_players.append(mp)
	_music_player = _music_players[0]
	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.bus = _music_bus
	add_child(_jingle_player)
	_stats_player = AudioStreamPlayer.new()
	_stats_player.bus = _music_bus
	_stats_player.volume_db = -80.0
	add_child(_stats_player)
	_load_bank()
	_load_music()
	_report_load()
	_connect_inputs.call_deferred()
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") != -1 else _music_bus
	add_child(_ambient_player)
	if _music.has("ambient"):
		_ambient_player.stream = _music["ambient"]
	_ambient_night_player = AudioStreamPlayer.new()
	_ambient_night_player.bus = _ambient_player.bus
	add_child(_ambient_night_player)
	_ambient_ice_player = AudioStreamPlayer.new()
	_ambient_ice_player.bus = _ambient_player.bus
	add_child(_ambient_ice_player)
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = _ambient_player.bus
	add_child(_wind_player)
	load_settings()


func _process(delta: float) -> void:
	if not _join_q.is_empty():
		_join_tick()
	var prof := profile_enabled
	if prof:
		_prof_last = Time.get_ticks_usec()
		_prof["frames"] = int(_prof.get("frames", 0)) + 1
	# fallback renders (only when baked files are missing)
	if _music_thread and not _music_thread.is_alive():
		var pcm: PackedByteArray = _music_thread.wait_to_finish()
		_music_thread = null
		_music[_thread_key] = SfxGen.Synth.pcm_to_wav(pcm, true)
		_try_build_fight_sync()
	if _music_thread == null and not _render_queue.is_empty():
		_thread_key = _render_queue.pop_front()
		var gen := _get_gen()
		if gen == null:
			_render_queue.clear()
		else:
			var t := Thread.new()
			if t.start(gen.render_music_pcm.bind(_thread_key)) == OK:
				_music_thread = t
	if prof: _pt("render")
	_update_music()
	if prof: _pt("music")
	_update_beat()
	if prof: _pt("beat")
	_flush_jitter()
	_update_duck(delta)
	_update_dyn_duck(delta)
	if prof: _pt("dyn_duck")
	_update_fades(delta)
	if prof: _pt("fades")
	_update_ambient(delta)
	_update_wind(delta)
	_update_title_guard()
	if prof: _pt("ambient")
	_update_overheat(delta)
	if prof: _pt("overheat")
	_update_frost(delta)
	if prof: _pt("frost")
	_update_sprint(delta)
	_update_air(delta)
	_update_edge(delta)
	_update_heart(delta)
	if prof: _pt("sprint")
	_update_game_hooks(delta)
	_update_tutorial()
	if prof: _pt("hooks")
	_update_loops(delta)
	if prof: _pt("loops")
	_update_music_heat(delta)
	_update_boss_lift(delta)
	_update_music_rhythm(delta)
	if prof: _pt("music_heat")
	_update_announce()
	_sweep_arena_loops()
	_update_perks()
	_update_mb(delta)
	_update_stats(delta)
	_update_versus(delta)
	_update_sched()
	_update_boss_tell()
	_update_mod()
	_update_highscore()
	_update_pause(delta)
	if _save_due > 0.0 and Time.get_ticks_msec() / 1000.0 >= _save_due:
		save_settings()
	if prof: _pt("misc")


func _pt(sec: String) -> void:
	var now := Time.get_ticks_usec()
	_prof[sec] = int(_prof.get(sec, 0)) + now - _prof_last
	_prof_last = now


## Profiler: {section: usec total, "frames", "play_us", "play_n", "voices_max", ...}; reset=true clears.
func profile_snapshot(reset: bool = false) -> Dictionary:
	var d := _prof.duplicate()
	var v := 0
	for p in _pool:
		if p.playing: v += 1
	for p in _pool3d:
		if p.playing: v += 1
	d["voices_now"] = v
	d["loops_now"] = _loops.size()
	for L in _loops:
		d["loop:" + String(L.key)] = int(d.get("loop:" + String(L.key), 0)) + 1
	if reset:
		_prof.clear()
	return d


func _exit_tree() -> void:
	if _music_thread:
		_music_thread.wait_to_finish()
		_music_thread = null
	for p in _pool:
		p.stop()
		p.stream = null
	for p in _pool3d:
		p.stop()
		p.stream = null
	for mp in _music_players:
		mp.stop()
		mp.stream = null
	if _jingle_player:
		_jingle_player.stop()
		_jingle_player.stream = null
	if _stats_player:
		_stats_player.stop()
		_stats_player.stream = null
	if _ambient_player:
		_ambient_player.stop()
		_ambient_player.stream = null
	if _ambient_night_player:
		_ambient_night_player.stop()
		_ambient_night_player.stream = null
	if _ambient_ice_player:
		_ambient_ice_player.stop()
		_ambient_ice_player.stream = null
	if _wind_player:
		_wind_player.stop()
		_wind_player.stream = null
	for st in _oh.values():
		for k in ["steam3", "steam2", "kettle3", "kettle2"]:
			st[k].stop()
			st[k].stream = null
	for L in _loops.duplicate():
		_loop_release(L, true)
	if _save_due > 0.0:
		save_settings()


# ---------------------------------------------------------------- public API

func play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	if not profile_enabled:
		_play(sfx_name, pos, player_id)
		return
	var t0 := Time.get_ticks_usec()
	_play(sfx_name, pos, player_id)
	var dt := Time.get_ticks_usec() - t0
	_prof["play_us"] = int(_prof.get("play_us", 0)) + dt
	_prof["play_n"] = int(_prof.get("play_n", 0)) + 1
	var pk: String = "k:" + String(ALIASES.get(sfx_name.to_lower(), sfx_name.to_lower()))
	_prof[pk] = int(_prof.get(pk, 0)) + dt
	_prof["n" + pk] = int(_prof.get("n" + pk, 0)) + 1


func _play(sfx_name: String, pos = null, player_id: int = -1) -> void:
	var key: String = sfx_name.to_lower()
	var mk: String = ALIASES.get(key, key)
	if mk.ends_with("_intro") or mk.ends_with("_die"):
		_mb_kick()
	key = ALIASES.get(key, key)
	if key == "ui_select" and _title_logo_hic():
		key = "title_hic"   # title.gd:55 uses ui_select for the logo hiccup -> own soft blip (confirm stays ui_select)
	if LAND_VARIANT.has(key):
		_land_v = int(LAND_VARIANT[key])
		key = "land"
	if not _air_auto:
		if key == "jump":
			_jump_api = true
		elif key == "land":
			_land_api = true
	if (key == "stats_tick" or key == "stats_done") and _vs_end_t > 0.0:
		var rm := _vs_end_remap(key, player_id)
		key = rm[0]
		player_id = rm[1]
	if key == "gr_release" and pos is Vector3 and _gr_early_release(pos):
		key = "gr_break"   # torn free early (Input mash/shake or shot free) = "LOSGERISSEN!", not the timeout release
	if key.begins_with("ui_"):
		pos = null   # menu sounds are always global
	if pos is Node3D and is_instance_valid(pos) and "pid" in pos:
		var pv = pos.get("pid")
		if pv is int:
			_player_nodes[pv] = weakref(pos)
			if player_id < 0:
				player_id = pv
	if key == "water" and player_id >= 0:
		_water_until[player_id] = Time.get_ticks_msec() / 1000.0 + WATER_HOLD
	if key == "chili" and player_id >= 0 and float(_heat.get(player_id, 0.0)) < CHILI_ON:
		_chili_on_pid[player_id] = true   # brief pulse until set_heat catches up
	if key == "prop_hit" or key == "prop_break":
		key = ("barrel_" if _is_barrel(pos) else "crate_") + key.substr(5)
	if key == "highscore":
		music_highscore()
		return
	if key.begins_with("tutorial_") or key == "chain_chord":
		pos = null   # global
	if (key.begins_with("announce_") or key == "boss_stinger") and not _ann_bypass:
		_ann_request(key, player_id)
		return
	if key.begins_with("announce_"):
		pos = null   # announcer is always global
	var stream: AudioStream
	var pitch := 1.0
	var extra_db := 0.0
	var rr_bag := ""          # no-repeat guard after the rate/interval checks (see below)
	var rr_cands: Array = []
	if key == "hicks" or key == "hick" or key == "hiccup":
		key = "hicks"
		if _hicks_bank.is_empty():
			return
		var bank_i := _rng.randi() % _hicks_bank.size() if player_id < 0 else player_id % _hicks_bank.size()
		var variants: Array = _hicks_bank[bank_i]
		var pickle := player_id >= 0 and hicks_mode(player_id) == "pickle" and _pickle_bank.size() > bank_i
		if pickle:
			variants = _pickle_bank[bank_i]
			var pv := _rr_next(variants.size(), "pickle:%d" % bank_i)
			_last_pickle[bank_i] = pv
			stream = variants[pv]
			pitch = _rng.randf_range(0.97, 1.06) * (1.0 + HICKS_HEAT_PITCH * float(_heat.get(player_id, 0.0)))
			if player_id >= _hicks_bank.size():
				pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
		else:
			var vi := _rr_next(variants.size(), "hicks:%d" % bank_i)
			_last_hick[bank_i] = vi
			stream = variants[vi]
			pitch = 1.0 + _rng.randf_range(-HICKS_RAND, HICKS_RAND)
			if _rng.randf() < HICKS_OUTLIER_CHANCE:
				pitch *= _rng.randf_range(1.45, 1.8) if _rng.randf() < 0.6 else _rng.randf_range(0.6, 0.72)
			if player_id >= _hicks_bank.size():
				pitch *= 1.0 + 0.11 * float(player_id / _hicks_bank.size())
			if player_id >= 0:
				pitch *= 1.0 + HICKS_HEAT_PITCH * float(_heat.get(player_id, 0.0))
	elif key == "mega_hicks" and _bank.has(key):
		var arr: Array = _bank[key]
		var base_i := (player_id if player_id >= 0 else _rng.randi() % 4) % 4 * 2
		stream = arr[mini(base_i + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.97, 1.03)
		if player_id >= 4:
			pitch *= 1.0 + 0.11 * float(player_id / 4)
		player_id = -1
		_duck(stream, MEGA_DUCK_DB)
	elif (key == "suppenkasper_intro" or key == "zuckerwatte_intro") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[(1 if _wave >= 11 else 0) % arr.size()]   # first appearance (W4/W8) vs. endless (W19/W23) key
		pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB)
	elif (key == "eiskoenig_intro" or key == "eiskoenig_die") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[(1 if _wave >= 20 else 0) % arr.size()] if key == "eiskoenig_intro" else arr[_rr_next(arr.size(), key)]
		if key == "eiskoenig_intro":
			pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB if key == "eiskoenig_intro" else EK_DIE_DUCK_DB)
	elif key == "grillmeister_intro" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pos = null   # jingle: global
		_duck(stream, INTRO_DUCK_DB)
	elif key == "grillmeister_sizzle" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.96, 1.04)
		if _interval_peek(key):
			_duck(stream, FLAMBE_DUCK_DB)
	elif key == "revive" and _bank.has(key):
		var arr: Array = _bank[key]   # player colour: sung a bit higher/lower per voice
		stream = arr[_rr_next(arr.size(), key)]
		pitch = lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.4) if player_id >= 0 else 1.0
		player_id = -1
	elif key == "chain_chord" and _bank.has(key):
		var arr: Array = _bank[key]   # v = length-2, built in C -> transpose to the music's key
		stream = arr[clampi(maxi(player_id, 2) - 2, 0, arr.size() - 1)]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)
		player_id = -1
		_duck(stream, CHAIN_DUCK_DB)
	elif key == "pickle_pickup" and _bank.has(key):
		var arr: Array = _bank[key]   # v = 2*player + k
		var pp := (player_id if player_id >= 0 else _rng.randi() % 4) % 4
		stream = arr[mini(pp * 2 + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.03)
		player_id = -1
	elif key == "emote" and _bank.has(key):
		var arr: Array = _bank[key]   # v = 3*player + k, never the same twice in a row per player
		var pp := (player_id if player_id >= 0 else _rng.randi() % 4) % 4
		var k := _rng.randi() % 3
		if k == int(_last_emote.get(pp, -1)):
			k = (k + 1 + _rng.randi() % 2) % 3
		_last_emote[pp] = k
		stream = arr[mini(pp * 3 + k, arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.03)
		if player_id >= 4:
			pitch *= 1.0 + 0.11 * float(player_id / 4)
		player_id = -1
	elif key == "overheat" and _bank.has(key):
		var arr: Array = _bank[key]
		var urgent: bool = float(_heat.get(player_id, 0.0)) >= OH_KETTLE_ON
		if arr.size() >= 8:   # v = 2*player + urgent (player colour)
			stream = arr[(maxi(player_id, 0) % 4) * 2 + (1 if urgent else 0)]
		else:
			stream = arr[mini((2 if urgent else 0) + _rng.randi() % 2, arr.size() - 1)]
		pitch = _rng.randf_range(0.95, 1.05)
		player_id = -1
	elif LOOPS.has(key) and not _bank.has(key):
		loop_start(key, pos, float(LOOPS[key].get("duration", 2.0)))
		return
	elif key == "mole_warn" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = 1.0   # exact length: must end right before the burst
	elif key == "mole_burp" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.94, 1.04)
		if _interval_peek(key):
			_duck(stream, MOLE_DUCK_DB)
	elif key.begins_with("announce_") and _bank.has(key):
		var arr: Array = _bank[key]
		var i := 0
		if key == "announce_wave":
			var wv := maxi(player_id, 1)
			i = mini(wv, arr.size()) - 1
			if wv > arr.size():
				pitch = minf(1.0 + 0.03 * float(wv - arr.size()), 1.25)
		elif arr.size() > 1:
			i = player_id % 4 if player_id >= 0 else arr.size() - 1
			i = mini(i, arr.size() - 1)
		stream = arr[i]
		player_id = -1
		_duck(stream, ANNOUNCE_DUCK_DB)
	elif key == "boss_stinger" and _bank.has(key):
		var arr: Array = _bank[key]
		if _boss_variant == "whale" and _bank.has("whale_stinger"):
			arr = _bank["whale_stinger"]
		stream = arr[clampi(player_id, 1, arr.size()) - 1]
		player_id = -1
		_duck(stream)
	elif key == "perk_offer" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)   # built in A minor/C -> music key
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB)
	elif key == "perk_pick" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = level 1..; _perk_pick_pid = player colour
		stream = arr[_rr_next(arr.size(), key)]
		var lv := clampi(player_id, 1, PERK_LEVEL_SEMIS.size()) - 1
		pitch = pow(2.0, float(PERK_LEVEL_SEMIS[lv] + _chain_semis()) / 12.0)
		if _perk_pick_pid >= 0:
			pitch *= lerpf(1.0, HICKS_PITCH[_perk_pick_pid % HICKS_PITCH.size()], 0.3)
		player_id = -1
	elif key == "perk_timeout" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = seconds left; 1 = last tick (higher, accented)
		stream = arr[0 if player_id == 1 else 1 + _rng.randi() % maxi(arr.size() - 1, 1)] if arr.size() > 1 else arr[0]
		pitch = 1.5 if player_id == 1 else 1.0
		pos = null
		player_id = -1
	elif key == "popcorn_pop" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.88, 1.15)   # every volley a bit different
	elif key.begins_with("mod_") and _bank.has(key):
		var arr: Array = _bank[key]   # built in C / A minor -> music key
		stream = arr[0]
		pitch = pow(2.0, float(_chain_semis()) / 12.0)
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB)
	elif (key == "powerup_turbo" or key == "powerup_schild" or key == "shield_break") and _bank.has(key):
		var arr: Array = _bank[key]   # pid-aware: pitch toward the player's voice; turbo/schild start the active loop on the player
		stream = arr[_rr_next(arr.size(), key)]
		pitch = lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.3) * _rng.randf_range(0.98, 1.02) if player_id >= 0 else _rng.randf_range(0.97, 1.03)
		_powerup_loop(key, pos)
	elif key == "rutschkugel_bounce" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id >= 0: speed in m/s (9 = dash) -> pitch
		stream = arr[_rr_next(arr.size(), key)]
		pitch = clampf(0.8 + float(player_id) / 30.0, 0.8, 1.3) if player_id >= 0 else _rng.randf_range(0.95, 1.08)
		player_id = -1
	elif key == "laternengeist_shot" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.96, 1.04)
		_lg_attach.call_deferred(pos)   # the orb is added right after this call: give it its hum loop
	elif key == "elite_spawn" and _bank.has(key):
		var arr: Array = _bank[key]   # a whole elite pack: each further spawn within 1.5 s 3 dB quieter (max -9)
		var now := Time.get_ticks_msec() / 1000.0
		_elite_burst = _elite_burst + 1 if now - _elite_burst_t < 1.5 else 0
		_elite_burst_t = now
		extra_db = -3.0 * minf(float(_elite_burst), 3.0)
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.97, 1.03)
	elif key == "versus_round_start" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = 0..2 count, 3 (or -1) = "LOS!"
		var vi := clampi(player_id if player_id >= 0 else 3, 0, arr.size() - 1)
		stream = arr[vi]
		pos = null
		player_id = -1
		if vi == arr.size() - 1:
			_duck(stream, CHAIN_DUCK_DB)
	elif (key == "versus_round_win" or key == "versus_round_draw") and Time.get_ticks_msec() / 1000.0 - _vs_end_t < 1.0:
		return   # match already decided: end jingle only (versus.gd plays round_draw on a match draw)
	elif key == "versus_round_win" and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = winner pid (-1 = draw -> versus_round_draw)
		if player_id < 0 and _bank.has("versus_round_draw"):
			arr = _bank["versus_round_draw"]
			key = "versus_round_draw"
		stream = arr[_rr_next(arr.size(), key)] if player_id < 0 else arr[player_id % arr.size()]
		pos = null
		player_id = -1
		_duck(stream, PERK_DUCK_DB - 2.0)
	elif key == "versus_match_win":
		music_versus_match_win(player_id)
		return
	elif key == "stats_tick" and _bank.has(key):
		var arr: Array = _bank[key]
		var now := Time.get_ticks_msec() / 1000.0
		_stats_tick_n = player_id if player_id >= 0 else (_stats_tick_n + 1 if now - _stats_tick_t < 0.35 else 0)
		_stats_tick_t = now
		var n := mini(_stats_tick_n, 14)
		stream = arr[_rr_next(arr.size(), key)]
		pitch = pow(2.0, float(12 * (n / 5) + int(COMBO_TICK_DEGREES[n % 5])) / 12.0) * _rng.randf_range(0.995, 1.005)
		pos = null
		player_id = -1
	elif key == "stats_done" and _bank.has(key):
		var arr: Array = _bank[key]
		var rec := player_id == 1 or _go_record
		stream = arr[mini(1 if rec else 0, arr.size() - 1)]
		_go_extras(rec)
		_stats_tick_n = 0
		pos = null
		player_id = -1
	elif (key == "stomp" or key == "plat_step") and _bank.has(key):
		var arr: Array = _bank[key]
		var fv := _force_v
		_force_v = -1
		if fv < 0:
			fv = 1 if key == "stomp" else _step_mat() * 4 + _rr_next(4, "plat_step:%d" % player_id)
		stream = arr[clampi(fv, 0, arr.size() - 1)]
		if key == "plat_step":
			pitch = _rng.randf_range(0.94, 1.06)
			var m0: int = clampi(fv, 0, arr.size() - 1) / 4 * 4
			rr_cands = arr.slice(m0, mini(m0 + 4, arr.size()))
			rr_bag = "plat_step:%d" % player_id
		else:
			var now_s := Time.get_ticks_msec() / 1000.0
			if now_s - float(_stomp_t.get(player_id, -9.0)) < 0.2:
				return   # same stomp from signal + direct Sfx.stomp/play call: once
			extra_db += [-4.0, -1.5, 0.0][clampi(fv, 0, 2)]
			_stomp_t[player_id] = now_s
			if _last_land_t >= 0.0 and Time.get_ticks_msec() / 1000.0 - _last_land_t < 0.2:
				_stop_key_voices("land")   # landed() came first: the stomp replaces that thud
	elif key == "drop_ping" and _bank.has(key):
		var arr: Array = _bank[key]
		var ty := clampi(_drop_type if _drop_type >= 0 else 2, 0, 2)
		_drop_type = -1
		stream = arr[mini(ty * 2 + _rr_next(2, "drop_ping:%d" % ty), arr.size() - 1)]
		pitch = _rng.randf_range(0.98, 1.02) * DROP_TIER_PITCH[_height_tier(pos)]
		player_id = -1
	elif key == "land" and _bank.has(key):
		var arr: Array = _bank[key]   # v0 light / v1 medium / v2 heavy: land(who, height) / land_soft / land_heavy, default medium
		var li := clampi(_land_v if _land_v >= 0 else 1, 0, 2)
		if arr.size() >= 6:   # v0-2 light/medium/heavy, v3-5 alternates of the same heights
			rr_cands = [arr[li], arr[li + 3]]
			rr_bag = "land:%d" % li
			stream = rr_cands[_rr_next(2, rr_bag)]
		else:
			stream = arr[mini(li, arr.size() - 1)]
		extra_db += [-4.0, -1.5, 0.0][li]   # light drop quieter, heavy one full
		_land_v = -1
		pitch = _rng.randf_range(0.95, 1.05)
	elif (key == "go_mvp" or key == "vs_podium" or key == "boss_tell" or key == "boss_lock" or key == "boss_phase") and _bank.has(key):
		var arr: Array = _bank[key]   # player_id = variant (go_mvp: pid voice, vs_podium: 0 low/1 2nd/2 winner, boss_*: kind)
		stream = arr[(player_id if player_id >= 0 else _rng.randi()) % arr.size()]
		pitch = _rng.randf_range(0.98, 1.02)
		if key.begins_with("go_") or key == "vs_podium":
			pos = null
		player_id = -1
	elif (key == "wave_zombies" or key == "wave_geister") and _bank.has(key):
		var arr: Array = _bank[key]   # theme wave stinger (waves._announce_theme): global, music ducked like the arena stinger
		stream = arr[0]
		pos = null
		player_id = -1
		_duck(stream, ARENA_STINGER_DUCK_DB)
	elif key == "miniboss_rage" and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[_rr_next(arr.size(), key)]
		pitch = _rng.randf_range(0.97, 1.03)
		_duck(stream, CHAIN_DUCK_DB)
		_mb_kick()
		pos = null   # global accent
	elif key.begins_with("arena_") and _bank.has(key):
		var arr: Array = _bank[key]
		stream = arr[clampi(player_id, 0, arr.size() - 1)]   # v = stage (key + tempo of the target music)
		player_id = -1
		pos = null
		_duck(stream, ARENA_STINGER_DUCK_DB)
	elif key == "tutorial_hint" and _bank.has(key):
		var arr: Array = _bank[key]   # rotate variants (never the same twice), music key, softer when repeated
		var now := Time.get_ticks_msec() / 1000.0
		_hint_rep = _hint_rep + 1 if now - _hint_last < HINT_REPEAT_WINDOW else 0
		if not _interval_peek(key):
			return
		_hint_last = now
		_hint_vi = (_hint_vi + 1 + _rng.randi() % maxi(arr.size() - 1, 1)) % arr.size()
		stream = arr[_hint_vi]
		pitch = pow(2.0, float(_chain_semis()) / 12.0) * _rng.randf_range(0.995, 1.005)
		extra_db = -minf(float(_hint_rep) * HINT_REPEAT_DB, HINT_REPEAT_MAX_DB)
		pos = null
		player_id = -1
	elif key == "combo_tick" and _bank.has(key):
		var arr: Array = _bank[key]
		var lvl := maxi(player_id, 1) - 1
		var semis: int = 12 * (lvl / 5) + int(COMBO_TICK_DEGREES[lvl % 5])
		stream = arr[mini(1 if lvl >= 7 else 0, arr.size() - 1)]
		pitch = pow(2.0, minf(float(semis), 26.0) / 12.0) * 0.75   # level 1 = G5-ish
		player_id = -1
	elif key == "combo" and _bank.has(key):
		var arr: Array = _bank[key]
		var lvl := maxi(player_id, 1)
		stream = arr[mini(lvl, arr.size()) - 1]
		if lvl > arr.size():   # beyond the baked levels: keep climbing (whole tones), capped
			pitch = pow(2.0, minf(float(lvl - arr.size()) * 2.0, 12.0) / 12.0)
		player_id = -1
	elif (key == "ui_join" or key == "ui_leave") and _bank.has(key):
		var arr: Array = _bank[key]   # v = pid (player's own hiccup voice + key)
		stream = arr[maxi(player_id, 0) % arr.size()]
		player_id = -1
		pos = null
	elif key == "ui_move" and _bank.has(key):
		var arr: Array = _bank[key]   # 4 pentatonic ticks, no-repeat; stick hold-repeat gets quieter
		var now_m := Time.get_ticks_msec() / 1000.0
		stream = arr[_rr_next(arr.size(), key)]
		rr_bag = key
		rr_cands = arr
		pitch = _rng.randf_range(0.99, 1.01)
		if now_m - _ui_move_last < UI_MOVE_REPEAT_WIN:
			if now_m - _ui_move_last < UI_MOVE_REPEAT_MIN:
				return   # accelerated stick repeat: max ~9 ticks/s
			extra_db = UI_MOVE_REPEAT_DB
		_ui_move_last = now_m
	elif _bank.has(key):
		var arr: Array = _bank[key]
		var bag := "%s:%d" % [key, player_id] if (key == "shot" or key.ends_with("_shot")) and player_id >= 0 else key
		stream = arr[_rr_next(arr.size(), bag)]
		rr_bag = bag
		rr_cands = arr
		if key == "shot" or key.ends_with("_shot"):
			pitch = _rng.randf_range(1.0 - SHOT_RAND, 1.0 + SHOT_RAND)
		elif key in TELL_TIGHT_PITCH:
			pitch = _rng.randf_range(0.98, 1.02)
		else:
			pitch = _rng.randf_range(0.95, 1.05)
		if player_id >= 0 and (key == "shot" or key == "burp" or key == "powerup_turbo" or key == "powerup_schild" or key == "shield_break"):
			pitch *= lerpf(1.0, HICKS_PITCH[player_id % HICKS_PITCH.size()], 0.35)
	else:
		push_warning("Sfx: unknown sound '%s'" % sfx_name)
		return
	if key in HEIGHT_PITCH_KEYS:
		pitch *= HEIGHT_PITCH[_height_tier(pos)]
	elif key == "heartbeat":
		extra_db += _hb_db
		player_id = -1
	if stream == null or not _rate_ok(key) or not _interval_ok(key):
		return
	# a pick dropped by the rate/interval limits still advanced the bag: never play the same file twice in a row
	if rr_bag != "" and rr_cands.size() > 1 and stream == _rr_played.get(rr_bag):
		var ci := rr_cands.find(stream)
		stream = rr_cands[(ci + 1 + _rng.randi() % (rr_cands.size() - 1)) % rr_cands.size()]
	if rr_bag != "":
		_rr_played[rr_bag] = stream
	if VOL_RAND_DB > 0.0 and (key in VOL_RAND_EXTRA or (_tier(key) < 3 and not key.ends_with("_tell"))):
		extra_db += _rng.randf_range(-VOL_RAND_DB, VOL_RAND_DB)
	if (key == "hicks" or key == "shot") and (HICKS_JITTER > 0.0 or SHOT_JITTER > 0.0):
		var jmax: float = HICKS_JITTER if key == "hicks" else SHOT_JITTER
		if jmax > 0.0:
			var delay := _rng.randf_range(0.0, jmax)
			if player_id >= 0:
				delay += 0.0015 * float(player_id % 4)   # tiny per-pid offset, breaks 4P lock
			if delay >= 0.001:
				var p3 = null
				if pos is Vector3:
					p3 = pos
				elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
					p3 = (pos as Node3D).global_position
				_jitter_q.append({"t": Time.get_ticks_msec() / 1000.0 + delay, "key": key,
					"stream": stream, "pitch": pitch, "extra_db": extra_db, "pos": pos, "p3": p3, "pid": player_id})
				return
	_fire_voice(key, stream, pitch, extra_db, pos)


func _fire_voice(key: String, stream: AudioStream, pitch: float, extra_db: float, pos) -> void:
	var cat_lin := get_category_volume(SfxGen.CATEGORY.get(key, "impact"))
	if cat_lin <= 0.0:
		return
	var active := _count_active(key)
	var vol: float = GAIN_DB.get(key, 0.0) + sfx_volume_db + linear_to_db(cat_lin) + extra_db
	if key in SUB_GROUP:
		var sub := 0
		for k in SUB_GROUP:
			sub += _count_active(k)
		if sub >= SUB_LIMIT and not _is_priority(key):
			return
		vol -= SUB_DB_PER_DOUBLING * log(1.0 + sub) / log(2.0)
	if _is_priority(key):
		vol += PRIORITY_BOOST_DB
	else:
		vol -= float(DENSITY_OVERRIDE.get(key, DENSITY_DB_PER_DOUBLING)) * log(1.0 + active) / log(2.0)
	var tier := _tier(key)
	var gv := _act_voices
	if tier == 1 and gv >= GLOBAL_SOFT_LIMIT:
		if profile_enabled:
			_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
		return
	if tier < 3:
		vol -= float(TIER_DUCK_DB[tier]) * clampf(float(gv - TIER_DUCK_FROM) / float(GLOBAL_VOICE_LIMIT - TIER_DUCK_FROM), 0.0, 1.0)
	if _is_carpet(key):
		if _chaos_x >= CHAOS_STEAL_X and active >= maxi(2, int(VOICE_LIMIT.get(key, VOICE_LIMIT_DEFAULT)) / 2):
			if profile_enabled:
				_prof["chaos_drop:" + key] = int(_prof.get("chaos_drop:" + key, 0)) + 1
			return
		vol += TELL_CARPET_DB * _tell_x - CHAOS_CARPET_DB * _chaos_x
	elif key in TELL_DUCK_KEYS:
		# elite tells: hold through the whole tell (baked to world_elite.gd TELL), action then lands on a clear bed
		_tell_duck(clampf(stream.get_length() / maxf(pitch, 0.5), TELL_HOLD, 0.9) if key in TELL_TIGHT_PITCH else TELL_HOLD)
	_last_stream = stream
	var p3 = null
	if pos is Vector3:
		p3 = pos
	elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
		p3 = (pos as Node3D).global_position
	if p3 != null:
		var pl: AudioStreamPlayer3D = _acquire(_pool3d, key, active)
		if pl == null:
			if profile_enabled:
				_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
			return
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.global_position = p3
		pl.play()
		if profile_enabled:
			_prof["p:" + key] = int(_prof.get("p:" + key, 0)) + 1
	else:
		var pl: AudioStreamPlayer = _acquire(_pool, key, active)
		if pl == null:
			if profile_enabled:
				_prof["drop:" + key] = int(_prof.get("drop:" + key, 0)) + 1
			return
		pl.stream = stream
		pl.pitch_scale = pitch
		pl.volume_db = vol
		pl.play()
		if profile_enabled:
			_prof["p:" + key] = int(_prof.get("p:" + key, 0)) + 1


var _rr_played := {}   # bag -> last stream actually played


## ---- UI: join/leave from the Inputs autoload (Build has no sfx call there), logo hiccup on the title.
func _connect_ui_inputs() -> void:
	var inp := get_node_or_null("/root/Inputs")
	if inp == null:
		return
	if inp.has_signal("player_joined") and not inp.is_connected("player_joined", _on_player_joined):
		inp.connect("player_joined", _on_player_joined)
	if inp.has_signal("player_left") and not inp.is_connected("player_left", _on_player_left):
		inp.connect("player_left", _on_player_left)


func _on_player_joined(pid: int) -> void:
	if Time.get_ticks_msec() < 1500:
		return   # boot autojoin (HICKS_PLAYERS / solo pad) stays silent
	_join_q.append(["ui_join", pid])
	_join_tick()


func _on_player_left(pid: int) -> void:
	_join_q.append(["ui_leave", pid])
	_join_tick()


func _join_tick() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _join_next or _join_q.is_empty():
		return
	var e: Array = _join_q.pop_front()
	_join_next = now + JOIN_STAGGER
	play(String(e[0]), null, int(e[1]))


func _title_logo_hic() -> bool:
	var cs := get_tree().current_scene
	if cs == null or cs.get_script() == null or not String(cs.get_script().resource_path).ends_with("ui/title.gd"):
		return false
	var inp := get_node_or_null("/root/Inputs")
	if inp and inp.has_method("any_pressed") and int(inp.any_pressed("confirm")) != -1:
		return false
	if InputMap.has_action("confirm") and Input.is_action_just_pressed("confirm"):
		return false
	return not Input.is_action_just_pressed("ui_accept")


func _rr_next(n: int, bag_key: String) -> int:
	if n <= 1:
		return 0
	var bag: Array = _rr_bag.get(bag_key, [])
	if bag.is_empty():
		for i in n:
			bag.append(i)
		for i in range(n - 1, 0, -1):
			var j: int = _rng.randi() % (i + 1)
			var tmp: int = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
		if n > 1 and int(bag[n - 1]) == int(_rr_last.get(bag_key, -1)):
			var k: int = _rng.randi() % (n - 1)
			var sw: int = bag[n - 1]
			bag[n - 1] = bag[k]
			bag[k] = sw
	var vi: int = int(bag.pop_back())
	_rr_bag[bag_key] = bag
	_rr_last[bag_key] = vi
	return vi


func _flush_jitter() -> void:
	if _jitter_q.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var keep: Array = []
	for it in _jitter_q:
		if now < float(it.t):
			keep.append(it)
			continue
		var pos = it.pos
		if pos != null and typeof(pos) == TYPE_OBJECT and not is_instance_valid(pos):
			pos = it.p3
		_fire_voice(String(it.key), it.stream, float(it.pitch), float(it.extra_db), pos)
	_jitter_q = keep


func play_hicks(player_id: int = 0, pos = null) -> void:
	play("hicks", pos, player_id)


func play_combo(level: int, pos = null) -> void:
	play("combo", pos, maxi(level, 1))


## Tiny rising blip per combo hit (pid only detunes a hair so simultaneous ticks don't phase).
func play_combo_tick(level: int, _pid := -1, pos = null) -> void:
	play("combo_tick", pos, maxi(level, 1))


func _is_barrel(pos) -> bool:
	if pos is Node and is_instance_valid(pos):
		var n: Node = pos
		if "kind" in n and n.get("kind") is String:   # scripts/fx/prop.gd: kind = "crate" | "barrel"
			return n.get("kind") == "barrel"
		var txt := (String(n.name) + " " + str(n.get_groups()) + " " + str(n.get_script().resource_path if n.get_script() else "")).to_lower()
		for w in ["barrel", "fass", "water", "wasser"]:
			if w in txt:
				return true
	return false


## Highscore jingle on the Music bus; after a game_over jingle it waits for that one to finish.
func music_highscore() -> void:
	_go_record = true
	_hs_pending = true
	_hs_req_t = Time.get_ticks_msec() / 1000.0


func _update_highscore() -> void:
	if not _hs_pending or _jingle_player == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _jingle_player.playing and _jingle_player.get_meta("key", "") == "game_over":
		var st := _jingle_player.stream
		if st and _jingle_player.get_playback_position() < st.get_length() - 0.25:
			return
	elif now - _hs_req_t < 0.25:
		return   # grace: music_game_over() may follow right after (game.gd records the score first)
	_hs_pending = false
	_play_jingle("highscore")


## Pause-menu feel: low-pass sweep on the Music bus (manual; also automatic on tree pause).
func music_paused(on: bool) -> void:
	_pause_manual = on
	_pause_on = on


func _update_pause(delta: float) -> void:
	if AUTO_PAUSE_FILTER and not _pause_manual and is_inside_tree():
		_pause_on = get_tree().paused and _music_on
	var target := 1.0 if _pause_on else 0.0
	var btarget := 1.0 if (_break_on and _music_on and not _is_boss_key(_cur_key)) else 0.0
	if is_equal_approx(_pause_x, target) and is_equal_approx(_break_x, btarget):
		return
	_pause_x = move_toward(_pause_x, target, delta / PAUSE_SWEEP)
	_break_x = move_toward(_break_x, btarget, delta / (BREAK_IN if btarget > _break_x else BREAK_OUT))
	_pause_db = PAUSE_DB * _pause_x + BREAK_DB * _break_x
	var fx := maxf(_pause_x, BREAK_LPF_X * _break_x)
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	for i in AudioServer.get_bus_effect_count(b):
		var e := AudioServer.get_bus_effect(b, i)
		if e is AudioEffectLowPassFilter:
			var on := fx > 0.001
			if AudioServer.is_bus_effect_enabled(b, i) != on:
				AudioServer.set_bus_effect_enabled(b, i, on)
			# exponential sweep 20 kHz -> cutoff
			(e as AudioEffectLowPassFilter).cutoff_hz = 20000.0 * pow(PAUSE_CUTOFF_HZ / 20000.0, fx)
			return


func music(on: bool, track: String = "") -> void:
	if not on:
		_music_on = false
		_break_on = false
		_want_key = ""
		_cur_key = ""
		_fade_all_out()
		return
	if track == "":
		track = _last_track if _last_track != "" else "title"
	music_track(track)


func music_track(track: String, variant: String = "") -> void:
	track = track.to_lower()
	if track == "menu":
		track = "title"
	if track.begins_with("boss"):
		if variant == "" and track.length() > 5:
			variant = track.substr(5)          # "boss_whale" -> "whale"
		track = "boss"
		_boss_variant = _norm_variant(variant) if variant != "" else _detect_boss_variant()
	else:
		_boss_variant = ""
	if not track in TRACKS:
		push_warning("Sfx: unknown music track '%s'" % track)
		return
	if track != "boss":
		_boss_phase = 0
	_last_track = track
	_music_on = true
	_request(_track_key(track))


## Boss music variant: "" (default diaphragm boss) or "whale". Applies at the next bar if the boss plays.
func music_boss_variant(variant: String) -> void:
	_boss_variant = _norm_variant(variant)
	if _music_on and _last_track == "boss":
		_request(_track_key("boss"))


func _norm_variant(v: String) -> String:
	v = v.to_lower()
	if v.contains("whale") or v.contains("wasabi") or v == "wal":
		return "whale"
	return ""


## Whale boss in the tree? (group "bosses" + script/name/scene contains whale/wasabi)
func _detect_boss_variant() -> String:
	if not is_inside_tree():
		return ""
	for b in get_tree().get_nodes_in_group("bosses"):
		if not is_instance_valid(b) or b.get("dead") == true:
			continue
		var sc = b.get_script()
		var path: String = (sc.resource_path if sc is Script else "") + " " + String(b.name) + " " + b.scene_file_path
		if _norm_variant(path) == "whale":
			return "whale"
	return ""


## ---- Springen / Ebenen ----------------------------------------------------------------------
## Explicit hooks (preferred): Sfx.jump(who) on take-off, Sfx.land(who, fall_height_m) on touch-down.
## who = player node or pid. Height picks the variant: < 1.2 m light, < 3 m medium, else heavy.
## Until the game calls them, _update_air() detects real jumps/drops from the player bodies
## (velocity.y > JUMP_AUTO_VY / drop >= LAND_AUTO_MIN_H) - hiccup hops (HOP_VEL 5, ~0.5 m) stay silent.
func jump(who = null) -> void:
	_jump_api = true
	_air_play("jump", who, -1)


func land(who = null, height = 1.5) -> void:
	_land_api = true
	var h: float = float(height) if (height is float or height is int) else 1.5
	_air_play("land", who, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))


## Sprung-Angriff (Core): Sfx.stomp(who, fall_height_m) - or play("stomp", pos, pid), or a player signal
## stomped(player, fall_speed) (auto-connected). < 2.7 m v0 (normal jump, -4 dB), < 4 m v1, else v2. Priority + sub budget.
func stomp(who = null, height = 2.0) -> void:
	var h: float = float(height) if (height is float or height is int) else 2.0
	_air_play("stomp", who, 0 if h < STOMP_H[0] else (1 if h < STOMP_H[1] else 2))


func _on_stomped(player = null, fall_speed = 0.0) -> void:
	var v: float = absf(float(fall_speed)) if (fall_speed is float or fall_speed is int) else 0.0
	var h := v * v / (2.0 * LAND_GRAVITY) if v > 0.0 else 2.0
	if is_instance_valid(player):
		var fh = player.get("last_fall_h")
		if fh is float or fh is int:
			h = float(fh)
	stomp(player if is_instance_valid(player) else null, h)


func _stomp_min_h(player) -> float:
	var sc = player.get_script()
	if sc is Script:
		var m: Dictionary = (sc as Script).get_script_constant_map()
		if m.has("STOMP_MIN_H"):
			return float(m["STOMP_MIN_H"])
	return 1.2


## arena family -> step material: 0 wood (nachtmarkt), 1 metal (kueche), 2 ice (eisdiele)
func _step_mat() -> int:
	return 0 if _night else (2 if _ice else 1)


func _air_play(key: String, who, lv: int) -> void:
	var pid := -1
	var pos = null
	if who is int:
		pid = who
		pos = _player_node(pid)
	elif is_instance_valid(who) and who is Node3D:
		pos = who
		var pv = who.get("pid")
		pid = pv if pv is int else -1
	if key == "land":
		if Time.get_ticks_msec() / 1000.0 - float(_stomp_t.get(pid, -9.0)) < 0.25:
			return   # same touch-down already got the stomp hit
		_land_v = lv
		_last_land_t = Time.get_ticks_msec() / 1000.0
	elif key == "stomp" or key == "plat_step":
		_force_v = lv
	_air_auto = true
	play(key, pos, pid)
	_air_auto = false


## Core player signals (player.gd): jumped(player), landed(player, fall_speed) - auto-connected per player.
func _on_jumped(player = null) -> void:
	if is_instance_valid(player):
		var lc = player.get("_launch_cd")
		if (lc is float or lc is int) and float(lc) > 0.35:
			return   # player.launch() (jump pad) also emits jumped: the pad "boing" is the take-off sound
	_air_play("jump", player if is_instance_valid(player) else null, -1)


## game.jump_pad_used(pad, player): spring boing at the player (untyped: either may be freed)
func _on_jump_pad(pad = null, player = null) -> void:
	var pid := -1
	var pos = null
	if is_instance_valid(player) and player is Node3D:
		pos = player
		var pv = player.get("pid")
		pid = pv if pv is int else -1
	elif is_instance_valid(pad) and pad is Node3D:
		pos = (pad as Node3D).global_position
	play("jump_pad", pos, pid)


## Back to the title (pause menu / game over / scene change): title.gd _ready asks for "title", but the old
## game node's NOTIFICATION_PREDELETE (game.gd _notification -> Sfx.music(false)) can land AFTER that and the
## title stayed silent. For the first seconds of a title scene, music that got switched off is restarted;
## the arena ambience fades out on entering the title.
func _update_title_guard() -> void:
	var cs := get_tree().current_scene if is_inside_tree() else null
	if cs == null:
		return
	var id := cs.get_instance_id()
	if id != _title_scene_id:
		_title_scene_id = id
		var sc = cs.get_script()
		_title_guard_until = Time.get_ticks_msec() / 1000.0 + TITLE_GUARD_S if (sc is Script and (sc as Script).resource_path.ends_with("ui/title.gd")) else -1.0
		if _title_guard_until > 0.0:
			ambient(false)   # quit via pause menu never stops the arena ambience (game over does)
	if _title_guard_until > 0.0 and not _music_on and Time.get_ticks_msec() / 1000.0 < _title_guard_until:
		music_track("title")


func _on_wave_cleared(_n = 0) -> void:
	if _versus_now() or not _music_on or _is_boss_key(_cur_key):
		return
	_break_on = true
	_apply_wave(false)
	_mb_kick()


## ---- Hoehenwind (tier 2) ----------------------------------------------------------------------
## Players standing on a tier-2 platform (game.platforms entry "tier" 2, on its top) -> wind loop on the
## Ambient bus: 0 up -> silent, any -> WIND_MIN, all alive -> 1. Ducked like the ambience, fades on the way down.
func _update_wind(delta: float) -> void:
	if _wind_player == null:
		return
	_wind_scan -= delta
	if _wind_scan <= 0.0:
		_wind_scan = 0.2
		_wind_target = 0.0
		var g = _game_node()
		var plats = g.get("platforms") if g else null
		if plats is Array:
			var alive := 0
			var up := 0
			for p in _grp("players"):
				if not is_instance_valid(p) or not (p is Node3D) or not p.is_in_group("players") or p.get("alive") == false:
					continue
				alive += 1
				var pp := (p as Node3D).global_position
				for pl in plats:
					if pl is Dictionary and int(pl.get("tier", 1)) == 2 and pl.get("rect") is Rect2 \
							and (pl["rect"] as Rect2).grow(0.3).has_point(Vector2(pp.x, pp.z)) and absf(pp.y - float(pl.get("top", 0.0))) < 0.6:
						up += 1
						break
			if up > 0 and alive > 0:
				_wind_target = lerpf(WIND_MIN, 1.0, float(up - 1) / maxf(alive - 1, 1))
	if _wind_x < _wind_target:
		_wind_x = minf(_wind_x + delta / WIND_IN, _wind_target)
	elif _wind_x > _wind_target:
		_wind_x = maxf(_wind_x - delta / WIND_OUT, _wind_target)
	if _wind_x <= 0.0:
		if _wind_player.playing:
			_wind_player.stop()
		return
	if not _wind_player.playing and _music.has("ambient_wind"):
		_wind_player.stream = _music["ambient_wind"]
		_wind_player.play()
	var gw := sin(_wind_x * PI * 0.5) * maxf(get_category_volume("ambience"), 0.0)
	_wind_player.volume_db = ambient_volume_db + WIND_DB + _amb_duck_db + _pause_db + linear_to_db(maxf(gw, 0.0001))


func _on_landed(player = null, fall_speed = 0.0) -> void:
	var v: float = absf(float(fall_speed)) if (fall_speed is float or fall_speed is int) else 0.0
	var h := v * v / (2.0 * LAND_GRAVITY)   # impact speed -> equivalent drop height
	if is_instance_valid(player) and player.has_signal("stomped"):
		var fh = player.get("last_fall_h")   # player.gd sets it right before landed(); >= STOMP_MIN_H -> stomped() follows
		if fh is float or fh is int:
			h = float(fh)
			if h >= _stomp_min_h(player):
				return   # the stomp hit replaces the landing thud
	if h < LAND_AUTO_MIN_H:
		return   # hiccup hops / tiny steps stay silent
	_air_play("land", player if is_instance_valid(player) else null, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))


## player.fell_out(player): emitted after _fall_respawn() moved the player onto game.safe_point(), so the
## positional cue lands at the safe point (no separate safe_point hook needed). Dedup 0.5 s per player.
func _on_fell_out(player = null) -> void:
	if not is_instance_valid(player):
		return
	var pv = player.get("pid")
	if pv is int:
		_fall_warn_stop(pv)
	_fall_respawn_play(player, pv if pv is int else 0)


func _fall_respawn_play(p, pv: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_fell_t.get(pv, -10.0)) < 0.5:
		return
	_fell_t[pv] = now
	if _pst.has(pv) and p is Node3D:
		_pst[pv]["y"] = (p as Node3D).global_position.y   # no fallback re-trigger on the same teleport
	play("fall_respawn", p, pv)


func _height_tier(pos) -> int:
	var y := 0.0
	if pos is Vector3:
		y = pos.y
	elif pos is Node3D and is_instance_valid(pos) and (pos as Node3D).is_inside_tree():
		y = (pos as Node3D).global_position.y
	else:
		return 0
	return 0 if y < HEIGHT_TIER_Y[0] else (1 if y < HEIGHT_TIER_Y[1] else 2)


func _update_edge(delta: float) -> void:
	_edge_acc += delta
	if _edge_acc < EDGE_SCAN:
		return
	var dt := _edge_acc
	_edge_acc = 0.0
	var g = _game_node()
	var gh_ok: bool = g != null and g.has_method("ground_height")
	var now := Time.get_ticks_msec() / 1000.0
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or not p.is_in_group("players"):
			continue
		var pv = p.get("pid")
		if not pv is int:
			continue
		var cb := p as CharacterBody3D
		var es: Dictionary = _edge.get(pv, {})
		if es.is_empty():
			es = {"near": 0.0, "away": 9.0, "armed": true, "t": -99.0, "fall": false, "voice": null}
			_edge[pv] = es
		var pos := cb.global_position
		# below the arena floor: falling out (fell_out comes at player.FALL_RESPAWN_Y)
		if pos.y < VOID_Y and cb.velocity.y < -1.0 and p.get("alive") != false:
			if not es["fall"]:
				es["fall"] = true
				es["voice"] = _play_tracked("fall_warn", p, pv)
		elif es["fall"] and pos.y >= 0.0:
			_fall_warn_stop(pv)   # caught (or respawned without fell_out)
		if not gh_ok or p.get("alive") == false or not cb.is_on_floor() or pos.y < EDGE_MIN_Y:
			es["near"] = 0.0
			es["away"] = float(es["away"]) + dt
			if float(es["away"]) >= EDGE_REARM:
				es["armed"] = true
			continue
		var hv := Vector2(cb.velocity.x, cb.velocity.z)
		var near := false
		if hv.length() < EDGE_SLOW:
			var dirs: Array = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
			if hv.length() > 0.4:
				dirs = [hv.normalized()]
			for d in dirs:
				var q := Vector3(pos.x + d.x * EDGE_PROBE, pos.y, pos.z + d.y * EDGE_PROBE)
				if pos.y - float(g.ground_height(q)) >= EDGE_DROP:
					near = true
					break
		if near:
			es["away"] = 0.0
			es["near"] = float(es["near"]) + dt
			if es["armed"] and float(es["near"]) >= EDGE_HOLD and now - float(es["t"]) >= EDGE_THROTTLE:
				es["armed"] = false
				es["t"] = now
				play("edge_teeter", p, pv)
		else:
			es["near"] = 0.0
			es["away"] = float(es["away"]) + dt
			if float(es["away"]) >= EDGE_REARM:
				es["armed"] = true


## play() and return the voice that started it (to stop it later), or null.
func _play_tracked(key: String, at, pid: int):
	play(key, at, pid)
	var arr: Array = _bank.get(key, [])
	for v in _pool3d + _pool:
		if v.playing and v.stream in arr and v.get_playback_position() < 0.1:
			return v
	return null


func _fall_warn_stop(pv: int) -> void:
	var es: Dictionary = _edge.get(pv, {})
	if es.is_empty():
		return
	es["fall"] = false
	var v = es.get("voice")
	es["voice"] = null
	if v != null and is_instance_valid(v) and v.playing and v.stream in _bank.get("fall_warn", []):
		v.stop()


## Signal autoconnect for one player node; returns whether it has fell_out (-> no teleport fallback).
func _air_connect(p) -> bool:
	if _air_conn.size() > 32:
		for id in _air_conn.keys():
			if not is_instance_id_valid(id):
				_air_conn.erase(id)
	if p.has_signal("jumped") and not p.is_connected("jumped", _on_jumped):
		p.connect("jumped", _on_jumped)
	if p.has_signal("jumped"):
		_jump_api = true
	if p.has_signal("landed") and not p.is_connected("landed", _on_landed):
		p.connect("landed", _on_landed)
	if p.has_signal("landed"):
		_land_api = true
	for sn in ["stomped", "stomp"]:
		if p.has_signal(sn) and not p.is_connected(sn, _on_stomped):
			p.connect(sn, _on_stomped)
	var fell: bool = p.has_signal("fell_out")
	if fell and not p.is_connected("fell_out", _on_fell_out):
		p.connect("fell_out", _on_fell_out)
	return fell


var _air_conn := {}   # player instance id -> has fell_out (signals connected)


func _update_air(delta: float) -> void:
	if not is_inside_tree():
		return
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is CharacterBody3D) or not p.is_in_group("players"):
			continue
		var pid_i: int = p.get_instance_id()
		if not _air_conn.has(pid_i):
			_air_conn[pid_i] = _air_connect(p)   # once per player instance (was: has_signal/is_connected x5 per frame)
		var fell_api: bool = _air_conn[pid_i]
		var pv = p.get("pid")
		if not pv is int or p.get("alive") == false:
			continue
		var cb := p as CharacterBody3D
		var y: float = cb.global_position.y
		var ps: Dictionary = _pst.get(pv, {})
		if ps.is_empty():
			ps = {"y": y, "acc": 0.0}
			_pst[pv] = ps
		# fall_respawn: player.fell_out (core 9734285) plays it directly (_on_fell_out); the teleport detection
		# (y < -2 jumps up onto the surface in one frame) is only the fallback for builds without the signal.
		if not fell_api and float(ps["y"]) < -2.0 and y - float(ps["y"]) > RESPAWN_JUMP_Y:
			_fall_respawn_play(p, pv)
		ps["y"] = y
		# platform steps (wood / metal / ice by arena), only while walking on something above the ground
		var hv := Vector2(cb.velocity.x, cb.velocity.z).length()
		if y > STEP_MIN_Y and hv > STEP_MIN_SPEED and cb.is_on_floor():
			ps["acc"] = float(ps["acc"]) + hv * delta
			if float(ps["acc"]) >= STEP_STRIDE:
				ps["acc"] = 0.0
				_air_play("plat_step", p, _step_mat() * 4 + _rr_next(4, "plat_step:%d" % int(pv)))
		else:
			ps["acc"] = minf(float(ps["acc"]), STEP_STRIDE * 0.6)   # first step comes soon after stepping up
		if _jump_api and _land_api:
			continue   # Core signals drive jump/land: no fallback detection (no doubles)
		var vy: float = cb.velocity.y
		if not _air.has(pv):
			_air[pv] = {"vy": vy, "air": false, "peak": y}
			continue
		var st: Dictionary = _air[pv]
		var pvy: float = st["vy"]
		if vy > JUMP_AUTO_VY and vy > pvy + 4.0 and not _jump_api:   # jump impulse (also out of a hiccup hop)
			_air_play("jump", p, -1)
		if not st["air"]:
			if vy > 0.5 or vy < -2.0:   # take-off (jump/hop) or walked off a ledge
				st["air"] = true
				st["peak"] = y
		else:
			st["peak"] = maxf(float(st["peak"]), y)
			if pvy < -2.5 and vy > pvy + 2.0:   # fall stopped by a floor
				st["air"] = false
				var h: float = float(st["peak"]) - y
				if h >= LAND_AUTO_MIN_H and not _land_api:
					_air_play("land", p, 0 if h < LAND_H[0] else (1 if h < LAND_H[1] else 2))
			elif absf(vy) < 0.05 and absf(pvy) < 0.05:
				st["air"] = false
		st["vy"] = vy


## game.boss_phase_changed(boss, n) (Core): shockwave hit at the boss + phase music. music_boss_phase dedups the
## stinger when the boss already pushed the same phase itself. Untyped: boss may already be freed.
func _on_boss_phase_changed(boss = null, n = 0) -> void:
	var ph: int = int(n) if (n is int or n is float) else 0
	if ph < 2:
		return
	var pos = null
	if is_instance_valid(boss) and boss is Node3D:
		pos = (boss as Node3D).global_position
		if _boss_variant == "" and _last_track == "boss":
			_boss_variant = _detect_boss_variant()
	play("boss_phase", pos, ph - 2)
	music_boss_phase(ph)


## Boss-music intensity per phase: high-shelf "air" lift on the Music bus, ramps in when the new phase loop
## actually starts (= on the bar, _cur_key switch) and back out when the boss music ends (victory/fight).
func _update_boss_lift(delta: float) -> void:
	var target := 0.0
	if _music_on and _is_boss_key(_cur_key):
		target = BOSS_LIFT[clampi(_cur_key.substr(_cur_key.length() - 1).to_int(), 0, BOSS_LIFT.size() - 1)]
	if _blift < target:
		_blift = minf(_blift + delta / BOSS_LIFT_IN, target)
	elif _blift > target:
		_blift = maxf(_blift - delta / BOSS_LIFT_OUT, target)
	else:
		return
	_blift_comp_db = BOSS_LIFT_COMP_DB * _blift
	var bi := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if bi == -1:
		return
	for i in AudioServer.get_bus_effect_count(bi):
		var e := AudioServer.get_bus_effect(bi, i)
		if e is AudioEffectHighShelfFilter:
			var on := _blift > 0.005
			if AudioServer.is_bus_effect_enabled(bi, i) != on:
				AudioServer.set_bus_effect_enabled(bi, i, on)
			(e as AudioEffectHighShelfFilter).gain = db_to_linear(BOSS_LIFT_DB * _blift)
			return


func music_boss_phase(phase: int, stinger: bool = true) -> void:
	phase = clampi(phase, 1, SfxGen.BOSS_PHASES)
	if _last_track == "boss" and _boss_variant == "":
		_boss_variant = _detect_boss_variant()
	var changed := phase != _boss_phase
	_boss_phase = phase
	if changed and stinger:
		play("boss_stinger", null, phase)
	if _music_on and _last_track == "boss":
		_request(_track_key("boss"))


func music_wave(wave: int) -> void:
	_wave = maxi(wave, 1)
	_break_on = false
	_wave_mb_gone = false
	_mb_kick()
	_theme_eval()
	var st := _endless_stage_for(_wave)
	if st != _endless_stage:
		_endless_stage = st
		if _music_on and _last_track == "fight":
			_request(_track_key("fight"))
	if not (_music_on and (_last_track == "fight" or _last_track == "boss")):
		music_track("fight")
	elif _last_track == "boss" and wave % 5 != 0 and not _boss_alive():
		music_track("fight")   # safety net: new wave, boss gone but nobody switched back (arena music + stinger follow)
	_apply_wave(false)


## Any live boss (group "bosses" or enemy with boss_phase, like game.is_boss) that is not dead?
func _boss_alive() -> bool:
	if not is_inside_tree():
		return false
	for grp in ["bosses", "enemies"]:
		for e in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(e) and (grp == "bosses" or "boss_phase" in e) and e.get("dead") != true and not e.is_queued_for_deletion():
				return true
	return false


func set_heat(player_id: int, heat: float, pos_or_node = null) -> void:
	if heat > 1.0:
		heat /= 100.0
	_heat[player_id] = clampf(heat, 0.0, 1.0)
	if pos_or_node is Node3D and is_instance_valid(pos_or_node):
		_player_nodes[player_id] = weakref(pos_or_node)
	elif pos_or_node is Vector3:
		_player_nodes[player_id] = pos_or_node


## Announcer: kind "wave" (arg = wave number), "boss", "last_player" (arg = pid), "revive" (arg = pid).
func announce(kind: String, arg := -1) -> void:
	var k := kind.to_lower()
	k = ANNOUNCE_KINDS.get(k, ALIASES.get(k, k))
	if k == "announce_revive":   # player.gd:401 revive() -> revive sound at the player (after it rejoined "players")
		call_deferred("_on_revived", arg)
	if not k.begins_with("announce_"):
		push_warning("Sfx: unknown announce '%s'" % kind)
		return
	_ann_request(k, arg)


func _ann_request(key: String, arg: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	# same line again right away (e.g. several revives at wave clear) -> once
	if now - float(_ann_last.get(key, -100.0)) < 0.6:
		return
	for q in _ann_queue:
		if q.key == key:
			q.arg = maxi(q.arg, arg) if key == "announce_wave" else q.arg
			return
	var item := {"key": key, "arg": arg, "t": now}
	if now >= _ann_busy_until and _ann_queue.is_empty():
		_ann_play(item)
	elif key == "boss_stinger":
		_ann_queue.push_front(item)
	else:
		_ann_queue.append(item)


func _ann_play(item: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_ann_bypass = true
	_last_stream = null
	play(item.key, null, item.arg)
	_ann_bypass = false
	_ann_last[item.key] = now
	var len := _last_stream.get_length() if _last_stream else 0.5
	_ann_busy_until = now + maxf(len - 0.35, 0.3) + ANNOUNCE_GAP


func _update_announce() -> void:
	if _ann_queue.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _ann_busy_until:
		return
	while not _ann_queue.is_empty():
		var it: Dictionary = _ann_queue.pop_front()
		if it.key == "boss_stinger" or now - float(it.t) <= float(ANNOUNCE_MAX_WAIT.get(it.key, 4.0)):
			_ann_play(it)
			return


## Manual heat intensity for the music layer (0..1); negative = automatic (hottest set_heat player).
func music_heat(x: float) -> void:
	_mheat_manual = clampf(x, 0.0, 1.0) if x >= 0.0 else -1.0


func music_heat_level() -> float:
	return _mheat_g


func music_rhythm_level(kind: String = "chili") -> float:
	return _rhy_water_g if kind == "water" else _rhy_chili_g


## 0..0.9: 0.4 * enemy density (alive / 12) + 0.6 * share of players below 35 % HP or downed.
## Crosses MHEAT_ON (0.70) only when it is crowded AND the team is hurting.
func _danger_level(delta: float) -> float:
	_danger_t -= delta
	if _danger_t > 0.0:
		return _danger
	_danger_t = DANGER_SCAN
	_danger = 0.0
	if not is_inside_tree() or _game_ref == null or _game_ref.get_ref() == null or _versus_now():
		return 0.0
	var n := 0
	for e in _grp("enemies"):
		if is_instance_valid(e) and e.is_in_group("enemies"):
			n += 1
	var pl := []
	for p in _grp("players"):
		if is_instance_valid(p) and p.is_in_group("players"):
			pl.append(p)
	var hurt := 0
	for p in pl:
		if not is_instance_valid(p):
			continue
		var hp = p.get("hp")
		var mh = p.get("max_hp")
		if p.get("alive") == false or p.is_in_group("downed") or ((hp is float or hp is int) and (mh is float or mh is int) and float(mh) > 0.0 and float(hp) < 0.35 * float(mh)):
			hurt += 1
	_danger = clampf(0.4 * minf(n / 12.0, 1.0) + 0.6 * (float(hurt) / maxf(pl.size(), 1)), 0.0, 0.9)
	return _danger


func _update_music_heat(delta: float) -> void:
	var raw := _mheat_manual
	if raw < 0.0:
		raw = 0.0
		for pid in _heat:
			raw = maxf(raw, float(_heat[pid]))
		raw = maxf(raw, _danger_level(delta))
	var tau := MHEAT_RISE if raw > _mheat_smooth else MHEAT_FALL
	_mheat_smooth += (raw - _mheat_smooth) * clampf(delta / tau, 0.0, 1.0)
	if _mheat_manual >= 0.0:
		_mheat_smooth = raw
	var h := _mheat_smooth
	if not _mheat_on and h >= MHEAT_ON:
		_mheat_on = true
	elif _mheat_on and h < MHEAT_OFF:
		_mheat_on = false
	var target := lerpf(MHEAT_MIN_LIN, 1.0, clampf((h - MHEAT_ON) / (1.0 - MHEAT_ON), 0.0, 1.0)) if _mheat_on else 0.0
	if _mheat_g < target:
		_mheat_g = minf(_mheat_g + delta / MHEAT_IN, target)
	elif _mheat_g > target:
		_mheat_g = maxf(_mheat_g - delta / MHEAT_OUT, target)
	if _fight_sync and _fight_sync.stream_count > SfxGen.FIGHT_STEMS.size():
		var i: int = SfxGen.FIGHT_STEMS.size()
		_fight_sync.set_sync_stream_volume(i, STEM_OFF_DB if _mheat_g < 0.001 else maxf(linear_to_db(_mheat_g), STEM_OFF_DB))
	for sy in _endless_syncs.values():
		sy.set_sync_stream_volume(1, STEM_OFF_DB if _mheat_g < 0.001 else maxf(linear_to_db(_mheat_g), STEM_OFF_DB))
	# boss loops have no stems: mild phaser shimmer on the Music bus instead
	var boss := _music_on and _is_boss_key(_cur_key)
	_set_music_phaser(_mheat_g if boss else 0.0)


func _set_music_phaser(x: float) -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	for i in AudioServer.get_bus_effect_count(b):
		var e := AudioServer.get_bus_effect(b, i)
		if e is AudioEffectPhaser:
			var on := x > 0.01
			if AudioServer.is_bus_effect_enabled(b, i) != on:
				AudioServer.set_bus_effect_enabled(b, i, on)
			if on:
				(e as AudioEffectPhaser).depth = maxf(MHEAT_PHASER_DEPTH * x, 0.1)
			_mheat_comp_db = MHEAT_PHASER_COMP_DB * minf(x * 1.5, 1.0) if on else 0.0
			return


func _scan_rhythm() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cn := 0
	var seen := {}
	for pid in _heat:
		var h := float(_heat[pid])
		var on: bool = bool(_chili_on_pid.get(pid, false))
		if on and h < CHILI_OFF:
			on = false
		elif (not on) and h >= CHILI_ON:
			on = true
		_chili_on_pid[pid] = on
		if on:
			cn += 1
			seen[pid] = true
	for pid in _chili_on_pid:
		if bool(_chili_on_pid[pid]) and not seen.has(pid):
			cn += 1
	var wn := 0
	var wseen := {}
	var expired: Array = []
	for pid in _water_until:
		if now >= float(_water_until[pid]):
			expired.append(pid)
			continue
		wn += 1
		wseen[pid] = true
	for pid in expired:
		_water_until.erase(pid)
	for pid in _hicks_mode.keys():
		if hicks_mode(pid) == "pickle" and not wseen.has(pid):
			wn += 1
	_rhy_chili_want = clampi(cn, 0, 4)
	_rhy_water_want = clampi(wn, 0, 4)


func _rhythm_on_bar() -> void:
	_scan_rhythm()
	_rhy_chili_n = _rhy_chili_want
	_rhy_water_n = _rhy_water_want


func _update_music_rhythm(delta: float) -> void:
	_scan_rhythm()
	var ct: float = float(RHYTHM_LIN[clampi(_rhy_chili_n, 0, 4)])
	var wt: float = float(RHYTHM_LIN[clampi(_rhy_water_n, 0, 4)])
	if _rhy_chili_g < ct:
		_rhy_chili_g = minf(_rhy_chili_g + delta / RHYTHM_FADE, ct)
	elif _rhy_chili_g > ct:
		_rhy_chili_g = maxf(_rhy_chili_g - delta / RHYTHM_FADE, ct)
	if _rhy_water_g < wt:
		_rhy_water_g = minf(_rhy_water_g + delta / RHYTHM_FADE, wt)
	elif _rhy_water_g > wt:
		_rhy_water_g = maxf(_rhy_water_g - delta / RHYTHM_FADE, wt)
	_apply_rhythm_vols()


func _rhythm_stem_for(key: String, kind: String) -> String:
	if key == "fight" or key.begins_with("fight"):
		return "fight_%s" % kind
	if key.begins_with("endless_s") or key.begins_with("night_s") or _is_ice_key(key):
		var st := key.substr(key.length() - 1).to_int()
		return "endless_s%d_%s" % [st, kind] if st > 0 else "fight_%s" % kind
	if key.begins_with("versus_s"):
		return "versus_%s" % kind
	if key.begins_with("boss_p") or key.begins_with("whale_p"):
		return "%s_%s" % [key, kind]
	return ""


func _apply_rhythm_vols() -> void:
	var cd := STEM_OFF_DB if _rhy_chili_g < 0.001 else maxf(linear_to_db(_rhy_chili_g), STEM_OFF_DB)
	var wd := STEM_OFF_DB if _rhy_water_g < 0.001 else maxf(linear_to_db(_rhy_water_g), STEM_OFF_DB)
	var arr: Array = [_fight_sync]
	arr.append_array(_endless_syncs.values())
	arr.append_array(_versus_syncs.values())
	arr.append_array(_boss_syncs.values())
	for sy in arr:
		if sy == null:
			continue
		if sy.has_meta("chili"):
			sy.set_sync_stream_volume(int(sy.get_meta("chili")), cd)
		if sy.has_meta("water"):
			sy.set_sync_stream_volume(int(sy.get_meta("water")), wd)


func _add_rhythm_slots(sync: AudioStreamSynchronized, key: String, first: int) -> int:
	var i := first
	for kind in ["chili", "water"]:
		var sk := _rhythm_stem_for(key, kind)
		if sk == "" or not _music.has(sk):
			if sk != "" and _render_queue.has(sk):
				_render_queue.erase(sk)
				_render_queue.push_front(sk)
			continue
		if i >= sync.stream_count:
			sync.stream_count = i + 1
		sync.set_sync_stream(i, _music[sk])
		var g: float = _rhy_water_g if kind == "water" else _rhy_chili_g
		sync.set_sync_stream_volume(i, STEM_OFF_DB if g < 0.001 else maxf(linear_to_db(g), STEM_OFF_DB))
		sync.set_meta(kind, i)
		i += 1
	return i


func _layered_sync(key: String, cache: Dictionary) -> AudioStream:
	if cache.has(key):
		return cache[key]
	if not _music.has(key):
		return _music.get(key)
	var chili := _rhythm_stem_for(key, "chili")
	var water := _rhythm_stem_for(key, "water")
	var extra := (1 if _music.has(chili) else 0) + (1 if _music.has(water) else 0)
	if extra == 0:
		return _music[key]
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = 1 + extra
	sync.set_sync_stream(0, _music[key])
	_add_rhythm_slots(sync, key, 1)
	cache[key] = sync
	return sync


## Fade the music out and play the sad game-over jingle on the Music bus (no loop).
func music_game_over() -> void:
	_go_pending_t = -1.0
	if _stats_state != 0 and _jingle_player and _jingle_player.playing and _jingle_player.get_meta("key", "") == "game_over":
		return   # already running (run_stats_ready fallback or double call)
	_play_jingle("game_over")
	_stats_state = 1
	_stats_t = 0.0
	_stats_g = 0.0
	var g := get_tree().get_first_node_in_group("game") if is_inside_tree() else null
	_stats_game = weakref(g) if g else null


## Fade the music out and play the victory jingle on the Music bus (no loop).
func music_victory() -> void:
	_play_jingle("victory")


func _play_jingle(key: String, vi: int = 0) -> void:
	music(false)
	_boss_phase = 0
	_boss_variant = ""
	if not _bank.has(key) or _jingle_player == null:
		return
	_jingle_player.stream = _bank[key][clampi(vi, 0, _bank[key].size() - 1)]
	_jingle_player.set_meta("key", key)
	_jingle_player.volume_db = music_volume_db + 4.0 + GAIN_DB.get(key, 0.0) + linear_to_db(maxf(get_category_volume("jingle"), 0.0001))
	_jingle_player.play()


func current_track() -> String:
	return _last_track if _music_on else ""


func set_bus_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		push_warning("Sfx: unknown bus '%s'" % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(i, linear <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	_queue_save()


func set_category_volume(cat: String, linear: float) -> void:
	if not cat in CATEGORIES:
		push_warning("Sfx: unknown category '%s'" % cat)
		return
	_cat_vol[cat] = clampf(linear, 0.0, 1.0)
	_queue_save()


func get_category_volume(cat: String) -> float:
	return _cat_vol.get(cat, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for b in SETTINGS_BUSES:
		if AudioServer.get_bus_index(b) != -1:
			cfg.set_value("bus", b, get_bus_volume(b))
	for c in CATEGORIES:
		cfg.set_value("category", c, get_category_volume(c))
	cfg.set_value("ambient", "intensity", _amb_intensity)
	cfg.save(SETTINGS_PATH)
	_save_due = -1.0


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var was := autosave_settings
	autosave_settings = false
	for b in SETTINGS_BUSES:
		if cfg.has_section_key("bus", b) and AudioServer.get_bus_index(b) != -1:
			set_bus_volume(b, float(cfg.get_value("bus", b, 1.0)))
	for c in CATEGORIES:
		if cfg.has_section_key("category", c):
			_cat_vol[c] = clampf(float(cfg.get_value("category", c, 1.0)), 0.0, 1.0)
	_amb_intensity = clampf(float(cfg.get_value("ambient", "intensity", 0.5)), 0.0, 1.0)
	autosave_settings = was


func _queue_save() -> void:
	if autosave_settings:
		_save_due = Time.get_ticks_msec() / 1000.0 + 0.5


func ambient(on: bool) -> void:
	if _ambient_player == null:
		return
	if on:
		if _render_queue.has("ambient"):   # fallback: render it next
			_render_queue.erase("ambient")
			_render_queue.push_front("ambient")
		if _ambient_player.stream == null and _music.has("ambient"):
			_ambient_player.stream = _music["ambient"]
		if not _ambient_player.playing and _ambient_player.stream:
			_ambient_player.play()
		_amb_dir = 1.0
	else:
		_amb_dir = -1.0


func ambient_intensity(x: float) -> void:
	_amb_intensity = clampf(x, 0.0, 1.0)


func _update_ambient(delta: float) -> void:
	if _ambient_player == null:
		return
	if _amb_dir != 0.0:
		_amb_x = clampf(_amb_x + _amb_dir * delta / AMBIENT_FADE, 0.0, 1.0)
		if _amb_x <= 0.0 and _amb_dir < 0.0:
			_amb_dir = 0.0
			_ambient_player.stop()
		elif _amb_x >= 1.0 and _amb_dir > 0.0:
			_amb_dir = 0.0
	# fallback-rendered stream may arrive later
	if _amb_x > 0.0 and not _ambient_player.playing and _music.has("ambient"):
		_ambient_player.stream = _music["ambient"]
		_ambient_player.play()
	var g := sin(_amb_x * PI * 0.5) * maxf(get_category_volume("ambience"), 0.0)
	# arena crossfade kitchen <-> night market <-> eisdiele (equal power: gains = sqrt of weights)
	_amb_night = move_toward(_amb_night, 1.0 if _night else 0.0, delta / AMBIENT_FADE)
	_amb_ice = move_toward(_amb_ice, 1.0 if _ice else 0.0, delta / AMBIENT_FADE)
	var gk := sqrt(clampf(1.0 - _amb_night - _amb_ice, 0.0, 1.0))
	var gn := sqrt(_amb_night)
	var gi := sqrt(_amb_ice)
	# ducked with the music (stingers) + SFX-density sidechain; SFX itself is never ducked
	var amb_target := minf(_duck_db, _dyn_duck_db * (1.0 + AMB_SIDECHAIN_DB / DYN_DUCK_MAX_DB))
	_amb_duck_db = maxf(amb_target, -12.0)
	var base := ambient_volume_db + lerpf(-9.0, 3.0, _amb_intensity) + _amb_duck_db
	_ambient_player.volume_db = base + linear_to_db(maxf(g * gk, 0.0001))
	if _ambient_night_player:
		var want := _amb_x > 0.0 and gn > 0.001 and _music.has("ambient_night")
		if want and not _ambient_night_player.playing:
			_ambient_night_player.stream = _music["ambient_night"]
			_ambient_night_player.play()
		elif not want and _ambient_night_player.playing:
			_ambient_night_player.stop()
		_ambient_night_player.volume_db = base + NIGHT_AMB_DB + linear_to_db(maxf(g * gn, 0.0001))
	if _ambient_ice_player:
		var want_i := _amb_x > 0.0 and gi > 0.001 and _music.has("ambient_ice")
		if want_i and not _ambient_ice_player.playing:
			_ambient_ice_player.stream = _music["ambient_ice"]
			_ambient_ice_player.play()
		elif not want_i and _ambient_ice_player.playing:
			_ambient_ice_player.stop()
		_ambient_ice_player.volume_db = base + ICE_AMB_DB + linear_to_db(maxf(g * gi, 0.0001))


func get_bus_volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i == -1 or AudioServer.is_bus_mute(i):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(i)), 0.0, 1.0)


func stop_all() -> void:
	_jitter_q.clear()
	_hb.clear()
	_edge.clear()
	_water_until.clear()
	_chili_on_pid.clear()
	_rhy_chili_n = 0
	_rhy_water_n = 0
	_rhy_chili_want = 0
	_rhy_water_want = 0
	_rhy_chili_g = 0.0
	_rhy_water_g = 0.0
	_ann_queue.clear()
	_ann_busy_until = 0.0
	_hicks_mode.clear()
	for pid in _frost:
		_frost[pid].lvl = 0.0
	for p in _pool:
		p.stop()
	for p in _pool3d:
		p.stop()
	for pid in _heat:
		_heat[pid] = 0.0
	for st in _oh.values():
		st.on = false
		st.kon = false
		st.sv = 0.0
		st.kv = 0.0
		for k in ["steam3", "steam2", "kettle3", "kettle2"]:
			st[k].stop()
	for L in _loops.duplicate():
		_loop_release(L, true)


# ---------------------------------------------------------------- loading

func _get_gen() -> SfxGen:
	if _gen == null:
		_gen = SfxGen.new()
	return _gen


## Ohne Import-Cache (frischer Clone, nie im Editor geoeffnet) schlaegt load() fuer jede WAV fehl und alles
## wuerde zur Laufzeit synthetisiert (Start haengt, Musik fehlt). Dann die gebackenen WAVs roh einlesen.
static var _raw_mode := -1
static func _use_raw(path: String) -> bool:
	if _raw_mode < 0:
		_raw_mode = 0 if DirAccess.dir_exists_absolute("res://.godot/imported") else 1
	return _raw_mode == 1 and FileAccess.file_exists(path)

## Minimaler RIFF/WAVE-PCM-Leser (8/16 Bit, mono/stereo) -> AudioStreamWAV
static func load_wav_raw(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 44 or f.get_buffer(4).get_string_from_ascii() != "RIFF":
		return null
	f.get_32()
	if f.get_buffer(4).get_string_from_ascii() != "WAVE":
		return null
	var ch := 1
	var rate := 22050
	var bits := 16
	var data := PackedByteArray()
	while f.get_position() + 8 <= f.get_length():
		var id := f.get_buffer(4).get_string_from_ascii()
		var sz := f.get_32()
		var next := f.get_position() + sz + (sz & 1)
		if id == "fmt ":
			if f.get_16() != 1: return null   # nur PCM
			ch = f.get_16()
			rate = f.get_32()
			f.get_32()
			f.get_16()
			bits = f.get_16()
		elif id == "data":
			data = f.get_buffer(sz)
		f.seek(next)
	if data.is_empty() or (bits != 8 and bits != 16):
		return null
	var w := AudioStreamWAV.new()
	if bits == 8:
		for i in data.size(): data[i] = (data[i] + 128) & 0xFF   # WAV 8 Bit ist unsigned, Godot signed
		w.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		w.format = AudioStreamWAV.FORMAT_16_BITS
	w.stereo = ch == 2
	w.mix_rate = rate
	w.data = data
	return w

func _load_one(path: String, key: String) -> AudioStream:
	if _use_raw(path):
		var r := load_wav_raw(path)
		if r:
			_baked_count += 1
			return r
	if ResourceLoader.exists(path):
		var s = load(path)
		if s is AudioStream:
			_baked_count += 1
			# path-less copy: a sound still playing at quit must not pin the resource cache
			return s.duplicate()
	# import cache incomplete/broken (.import present, .sample missing): read the baked WAV itself
	if _raw_mode == 0 and FileAccess.file_exists(path):
		var r2 := load_wav_raw(path)
		if r2:
			_raw_count += 1
			return r2
	_synth_count += 1
	return _get_gen().make_wav(key)


func _load_bank() -> void:
	_hicks_bank.clear()
	for p_keys in SfxGen.hicks_keys():
		var arr := []
		for key in p_keys:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_hicks_bank.append(arr)
	_pickle_bank.clear()
	for p_keys in SfxGen.hicks_pickle_keys():
		var arr := []
		for key in p_keys:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_pickle_bank.append(arr)
	_bank.clear()
	var groups := SfxGen.sfx_keys()
	for n in groups:
		var arr := []
		for key in groups[n]:
			arr.append(_load_one(Manifest.DIR_SFX + key + ".wav", key))
		_bank[n] = arr


## One status line when the game had to fall back (no/incomplete import cache, missing WAVs),
## so a player's console log shows why audio is missing or the start was slow.
func _report_load() -> void:
	if _synth_count > 0 or _raw_count > 0 or _raw_mode == 1 or not _render_queue.is_empty():
		print("Sfx: %d sounds baked, %d read raw (import cache missing/incomplete), %d synthesized, %d music tracks queued for synthesis" % [_baked_count, _raw_count, _synth_count, _render_queue.size()])
	if _bank.is_empty():
		push_error("Sfx: no sounds loaded - res://audio/ missing?")


func _load_music() -> void:
	for key in SfxGen.MUSIC_TRACKS:
		var path: String = Manifest.DIR_MUSIC + key + ".wav"
		var raw: AudioStreamWAV = load_wav_raw(path) if _use_raw(path) else null
		if raw or ResourceLoader.exists(path) or FileAccess.file_exists(path):
			var loaded = raw if raw else (load(path) if ResourceLoader.exists(path) else null)
			if not loaded is AudioStreamWAV and FileAccess.file_exists(path):
				loaded = load_wav_raw(path)   # import cache incomplete: baked WAV directly
				if loaded: _raw_count += 1
			if loaded is AudioStreamWAV:
				# own copy: a loop still playing at quit then doesn't pin the cached resource
				var s: AudioStreamWAV = loaded.duplicate()
				# enforce seamless loop regardless of import settings
				s.loop_mode = AudioStreamWAV.LOOP_FORWARD
				s.loop_begin = 0
				s.loop_end = SfxGen.MUSIC_TRACKS[key] * SfxGen.MUSIC_STEPS
				_music[key] = s
				continue
		_render_queue.append(key)   # fallback: rendered lazily on a worker thread
	_try_build_fight_sync()
	if not _render_queue.is_empty():
		print_verbose("Sfx: %d music tracks will be synthesized at runtime" % _render_queue.size())
	set_process(true)


func _track_key(track: String) -> String:
	if track == "fight" and _versus_now() and SfxGen.MUSIC_TRACKS.has("versus_s%d" % _vs_stage):
		return "versus_s%d" % _vs_stage
	if track == "fight" and _night and SfxGen.MUSIC_TRACKS.has("night_s%d" % _endless_stage):
		return "night_s%d" % _endless_stage
	if track == "fight" and _ice and SfxGen.MUSIC_TRACKS.has("ice_s%d" % _endless_stage):
		return "ice_s%d" % _endless_stage
	if track == "fight" and _endless_stage > 0:
		return "endless_s%d" % _endless_stage
	if track == "boss":
		if _boss_variant == "whale" and SfxGen.MUSIC_TRACKS.has("whale_p1"):
			return "whale_p%d" % maxi(_boss_phase, 1)
		return "boss_p%d" % maxi(_boss_phase, 1)
	return track


## ---- beat clock ----------------------------------------------------------------
func _beat_len(key: String) -> float:
	return float(SfxGen.STEPS_PER_BEAT.get(key, 4)) * SfxGen.MUSIC_TRACKS[key] / SfxGen.Synth.RATE


func _beat_ok() -> bool:
	return _music_on and _music_player != null and _music_player.playing and SfxGen.MUSIC_TRACKS.has(_cur_key)


## Playback position of the active music player as heard (latency-compensated), wrapped to the loop.
func _music_heard_pos() -> float:
	var loop_len := float(SfxGen.MUSIC_TRACKS[_cur_key] * SfxGen.MUSIC_STEPS) / SfxGen.Synth.RATE
	var p := _music_player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return fposmod(p * _music_player.pitch_scale, loop_len)


func get_bpm() -> float:
	if not _beat_ok():
		return 0.0
	return 60.0 / _beat_len(_cur_key) * _music_player.pitch_scale


func get_beat_phase() -> float:
	if not _beat_ok():
		return 0.0
	return fposmod(_music_heard_pos() / _beat_len(_cur_key), 1.0)


func _song_family(k: String) -> String:
	if _is_boss_key(k):
		return "boss"
	if k.begins_with("fight") or k.begins_with("endless") or k.begins_with("night_s") or _is_ice_key(k) or k.begins_with("versus_s"):
		return "fight"
	return k


func _update_beat() -> void:
	if not _beat_ok():
		_beat_idx = -1
		_beat_player = null
		if not _music_on:
			_beat_song = ""
		return
	if _bk_key != _cur_key:   # per-track constants, cached (this runs every frame)
		_bk_key = _cur_key
		_bk_fam = _song_family(_cur_key)
		_bk_bl = _beat_len(_cur_key)
		_bk_per_loop = SfxGen.MUSIC_STEPS / int(SfxGen.STEPS_PER_BEAT.get(_cur_key, 4))
	var fam := _bk_fam
	if fam != _beat_song:
		_beat_song = fam
		_beat_n = -1
		_bar_n = -1
		_beat_player = null
	var bl := _bk_bl
	var per_loop: int = _bk_per_loop
	var p := _music_heard_pos()
	var idx := int(p / bl) % per_loop
	if _beat_player != _music_player or _beat_key != _cur_key:
		# new player (switch/crossfade/tempo change): wait until it has really been mixed
		# (position starts moving), then fire only if we are right on a fresh beat
		var raw := _music_player.get_playback_position()
		if _beat_wait_player != _music_player:
			_beat_wait_player = _music_player
			_beat_wait_pos = raw
			return
		if raw == _beat_wait_pos:
			return
		_beat_wait_player = null
		var fresh := fposmod(p / bl, 1.0) < 0.25 and idx != _beat_idx
		_beat_player = _music_player
		_beat_key = _cur_key
		_beat_idx = idx
		if fresh:
			_emit_beat(idx)
		return
	if idx == _beat_idx:
		return
	var d := posmod(idx - _beat_idx, per_loop)
	if d > per_loop / 2:
		return   # position jittered backwards (mix chunk boundary): keep the last beat, no double
	if d > 2:
		d = 1   # seek / hitch: don't burst
	for i in d:
		_emit_beat(posmod(idx - d + 1 + i, per_loop))
	_beat_idx = idx


func _emit_beat(idx_in_loop: int) -> void:
	_beat_n += 1
	if idx_in_loop % 4 == 0:
		_bar_n += 1
		_mb_on_bar()
		_rhythm_on_bar()
		bar.emit(_bar_n)
	_mod_on_beat()
	beat.emit(_beat_n)
	if _perk_offer_pending >= 0.0:
		_on_beat_perk()


func _is_boss_key(k: String) -> bool:
	return k.begins_with("boss") or k.begins_with("whale_p")


## Intensity stage s0..s6 by wave: kitchen W1-5 builds with its stems (_wave_layers), from W6 the
## arena tracks climb every ~2.5 waves (W6-7 s0, W8-9 s1, W11-12 s2, W13-14 s3, W16-17 s4, W18-19 s5,
## W21+ s6). Boss waves keep the stage; the switch happens on the next bar (_request).
func _endless_stage_for(wave: int) -> int:
	if wave < 6:
		return 0
	if wave % 5 == 0:
		return _endless_stage   # boss wave: keep
	return clampi(int(0.4 * float(wave - 6) + 0.5), 0, SfxGen.ENDLESS_STAGES)


## Ask for a music key; starts now if nothing plays, else switches on the next bar line.
func _request(key: String) -> void:
	_want_key = key
	if _render_queue.has(key):   # prioritise the wanted track
		_render_queue.erase(key)
		_render_queue.push_front(key)
	if _cur_key == key and _music_player.playing and _music_player.stream == _stream_for(key):
		_switch_bar = -1
		return
	if _cur_key != "" and _music_player.playing:
		var bar := _bar_len(_cur_key)
		var pos := _music_player.get_playback_position()
		_switch_bar = (int(pos / bar) + 1) % 8
		_last_pos = pos
		_switch_deadline = Time.get_ticks_msec() / 1000.0 + bar * 1.5
	else:
		_switch_bar = -1


func _bar_len(key: String) -> float:
	return 16.0 * SfxGen.MUSIC_TRACKS[key] / SfxGen.Synth.RATE


func _has_stream(key: String) -> bool:
	return _music.has(key) or (key == "fight" and _fight_sync != null)


## endless stage: full mix + its heat stem, sample-locked (heat volume driven by _update_music_heat)
## Heat stem for a full-mix key: endless_sN -> endless_sN_heat; night_sN shares the same-tempo stem.
func _is_ice_key(k: String) -> bool:
	return k.length() == 6 and k.begins_with("ice_s")


func _heat_key_for(key: String) -> String:
	if key.begins_with("night_s") or _is_ice_key(key):
		var st := key.substr(key.length() - 1).to_int()
		return "endless_s%d_heat" % st if st > 0 else "fight_" + SfxGen.HEAT_STEM
	return key + "_heat"


func _endless_sync(key: String) -> AudioStream:
	if _endless_syncs.has(key):
		return _endless_syncs[key]
	var hk := _heat_key_for(key)
	if not _music.has(hk):
		if _render_queue.has(hk):
			_render_queue.erase(hk)
			_render_queue.push_front(hk)
		return _music.get(key)
	var sync := AudioStreamSynchronized.new()
	var fam := "night" if key.begins_with("night_s") else ("ice" if _is_ice_key(key) else "kueche")
	var slots := _mb_slot_keys(fam, key.substr(key.length() - 1).to_int())
	sync.stream_count = 2 + 2 + slots.size()   # mix + heat + chili + water + mb (unused rhythm slots dropped below)
	sync.set_sync_stream(0, _music[key])
	sync.set_sync_stream(1, _music[hk])
	sync.set_sync_stream_volume(1, STEM_OFF_DB if _mheat_g < 0.001 else linear_to_db(_mheat_g))
	var nx := _add_rhythm_slots(sync, key, 2)
	_mb_add_slots(sync, slots, nx)
	if sync.stream_count > nx + slots.size():
		sync.stream_count = nx + slots.size()
	_endless_syncs[key] = sync
	return sync


## Baked/rendered mini-boss layers for an arena family + stage: [[kind, track], ...] (missing -> rendered next).
func _mb_slot_keys(fam: String, st: int) -> Array:
	var out := []
	for kind in MB_SLOTS.get(fam, []):
		var k := "mb_%s_s%d" % [kind, st]
		if _music.has(k):
			out.append([kind, k])
		elif _render_queue.has(k):
			_render_queue.erase(k)
			_render_queue.push_front(k)
	return out


func _mb_add_slots(sync: AudioStreamSynchronized, slots: Array, first: int) -> void:
	var m := {}
	for i in slots.size():
		sync.set_sync_stream(first + i, _music[slots[i][1]])
		sync.set_sync_stream_volume(first + i, _mb_db_for(slots[i][0]))
		m[slots[i][0]] = first + i
	sync.set_meta("mb", m)


func _stream_for(key: String) -> AudioStream:
	if key == "fight" and _fight_sync != null:
		return _fight_sync
	if (key.begins_with("endless_s") or key.begins_with("night_s") or _is_ice_key(key)) and _music.has(key):
		return _endless_sync(key)
	if key.begins_with("versus_s") and _music.has(key):
		return _layered_sync(key, _versus_syncs)
	if _is_boss_key(key) and _music.has(key):
		return _layered_sync(key, _boss_syncs)
	return _music.get(key)


## Fight stems -> one AudioStreamSynchronized (sample-locked, shared start/seek).
func _try_build_fight_sync() -> void:
	if _fight_sync != null:
		if _fight_sync.has_meta("chili") or not _music.has("fight_chili"):
			return
		_fight_sync = null
		_stem_tweens.clear()
		_endless_syncs.clear()
		_versus_syncs.clear()
		_boss_syncs.clear()
	for st in SfxGen.FIGHT_STEMS:
		if not _music.has("fight_" + st):
			return
	var heat_key := "fight_" + SfxGen.HEAT_STEM
	if not _music.has(heat_key) and SfxGen.MUSIC_TRACKS.has(heat_key):
		return   # fallback: wait for the heat stem too (full fight mix plays meanwhile)
	var sync := AudioStreamSynchronized.new()
	var n_st: int = SfxGen.FIGHT_STEMS.size()
	var slots := _mb_slot_keys("kueche", 0)
	if not slots.is_empty() and not _music.has(heat_key):
		slots = []   # keep the heat stem at index n_st
	var has_heat := _music.has(heat_key)
	sync.stream_count = n_st + (1 if has_heat else 0) + 2 + slots.size()
	for i in n_st:
		sync.set_sync_stream(i, _music["fight_" + SfxGen.FIGHT_STEMS[i]])
	var nx := n_st
	if has_heat:
		sync.set_sync_stream(n_st, _music[heat_key])
		sync.set_sync_stream_volume(n_st, STEM_OFF_DB if _mheat_g < 0.001 else linear_to_db(_mheat_g))
		nx = n_st + 1
	nx = _add_rhythm_slots(sync, "fight", nx)
	_mb_add_slots(sync, slots, nx)
	if sync.stream_count > nx + slots.size():
		sync.stream_count = nx + slots.size()
	_fight_sync = sync
	_apply_wave(true)
	# if the full fight mix is playing, hand over on the next bar
	if _cur_key == "fight" and _music_player.playing:
		_request("fight")


func _wave_layers(wave: int) -> int:
	return clampi(wave, 1, SfxGen.FIGHT_STEMS.size())


func _apply_wave(instant: bool) -> void:
	_wave_boost_db = 1.5 if _wave >= 6 else 0.0
	if _fight_sync == null:
		return
	var layers := _wave_layers(_wave)
	if _break_on:
		layers = mini(layers, 2)   # breather: base + lead
	for i in mini(_fight_sync.stream_count, SfxGen.FIGHT_STEMS.size()):   # heat stem: _update_music_heat
		var target := 0.0 if i < layers else STEM_OFF_DB
		var cur := _fight_sync.get_sync_stream_volume(i)
		if _stem_tweens.has(i) and _stem_tweens[i].is_valid():
			_stem_tweens[i].kill()
		if instant or is_equal_approx(cur, target):
			_fight_sync.set_sync_stream_volume(i, target)
			continue
		var tw := create_tween()
		# fade in fast-ish in the dB domain from -30 so it doesn't sit silent for a second
		var from := maxf(cur, -30.0) if target > cur else cur
		tw.tween_method(_set_stem_db.bind(i), from, target, WAVE_FADE)
		_stem_tweens[i] = tw


func _set_stem_db(db: float, i: int) -> void:
	if _fight_sync:
		_fight_sync.set_sync_stream_volume(i, db)


func _duck(stream: AudioStream, amount_db: float = DUCK_DB) -> void:
	var length := 1.5
	if stream:
		length = stream.get_length()
	var until := Time.get_ticks_msec() / 1000.0 + maxf(length - 0.5, 0.2)
	for r in _duck_reqs:   # same depth already held: just extend (no re-attack)
		if is_equal_approx(float(r[0]), amount_db):
			r[1] = maxf(float(r[1]), until)
			return
	_duck_reqs.append([amount_db, until])


## Duck request with an explicit hold (s) instead of the stream length.
func _duck_for(amount_db: float, hold: float) -> void:
	var until := Time.get_ticks_msec() / 1000.0 + hold
	for r in _duck_reqs:
		if is_equal_approx(float(r[0]), amount_db):
			r[1] = maxf(float(r[1]), until)
			return
	_duck_reqs.append([amount_db, until])


func _tell_duck(hold: float = TELL_HOLD) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	while not _tell_times.is_empty() and now - float(_tell_times[0]) > TELL_SPAM_WIN:
		_tell_times.pop_front()
	_tell_times.append(now)
	var k := 0.5 if _tell_times.size() >= TELL_SPAM_N else 1.0
	_tell_until = maxf(_tell_until, now + hold)
	_duck_for(TELL_MUSIC_DB * k, hold)


## Carpet = repeated background voices: shots, hits, steps (never tier-3 feedback/tells).
func _is_carpet(key: String) -> bool:
	if _tier(key) >= 3:
		return false
	return key == "shot" or key.ends_with("_shot") or key == "hit" or key.ends_with("_hit") or key.ends_with("_step") or _tier(key) == 1


## Stinger duck envelope (music + ambience): deepest live request, one-pole attack/release.
func _update_duck(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var target := 0.0
	for i in range(_duck_reqs.size() - 1, -1, -1):
		var r: Array = _duck_reqs[i]
		if now >= float(r[1]):
			_duck_reqs.remove_at(i)
		else:
			target = minf(target, float(r[0]))
	# stingers duck relative to the density duck: with the music already down, a smaller extra dip is enough
	target *= 1.0 - STINGER_DENSITY_SCALE * clampf(-_dyn_duck_db / DYN_DUCK_MAX_DB, 0.0, 1.0)
	var tc := DUCK_ATTACK if target < _duck_db else DUCK_RELEASE
	_duck_db += (target - _duck_db) * clampf(delta / tc, 0.0, 1.0)
	var tt := 1.0 if now < _tell_until else 0.0
	if _tell_times.size() >= TELL_SPAM_N:
		tt *= 0.5
	_tell_x += (tt - _tell_x) * clampf(delta / (TELL_ATTACK if tt > _tell_x else TELL_RELEASE), 0.0, 1.0)
	if absf(_duck_db) < 0.01 and target == 0.0:
		_duck_db = 0.0


func _update_music() -> void:
	if not _music_on or _want_key == "" or not _has_stream(_want_key):
		return
	if _cur_key == _want_key and _music_player.playing and _music_player.stream == _stream_for(_cur_key):
		return
	if _jingle_player and _jingle_player.playing and not _music_player.playing and String(_jingle_player.get_meta("key", "")) == "victory":
		return   # let the victory jingle finish; the next wave's music (+ arena stinger) starts right after it
	var start_bar := 0
	if _cur_key != "" and _music_player.playing and _switch_bar >= 0:
		var pos := _music_player.get_playback_position() + AudioServer.get_time_since_last_mix()
		var target := _switch_bar * _bar_len(_cur_key)
		var wrapped := pos < _last_pos - 0.5
		_last_pos = pos
		var due := (pos >= target and (_switch_bar > 0 or wrapped)) or (_switch_bar == 0 and wrapped)
		if not due and Time.get_ticks_msec() / 1000.0 < _switch_deadline:
			return
		# boss phase change keeps the bar position, other songs start from the top
		if (_cur_key.begins_with("boss") and _want_key.begins_with("boss")) or (_cur_key.begins_with("whale_p") and _want_key.begins_with("whale_p")) or _cur_key == _want_key:
			start_bar = _switch_bar
	var had_music := _music_player.playing
	_cur_key = _want_key
	_switch_bar = -1
	var np := _free_music_player()
	np.stream = _stream_for(_cur_key)
	np.play(start_bar * _bar_len(_cur_key))
	if had_music:
		_music_player.set_meta("dir", -1.0)      # equal-power crossfade
		np.set_meta("x", 0.0)
	else:
		np.set_meta("x", 0.15)                   # short click-free fade-in
	np.set_meta("dir", 1.0)
	_music_player = np
	if _stinger_pending != "":
		if Time.get_ticks_msec() / 1000.0 > _stinger_until:
			_stinger_pending = ""   # stale (arena changed long ago) -> no late stinger
		elif _stinger_pending == _arena_stinger_for(_cur_key):
			play(_stinger_pending, null, _key_stage(_cur_key))
			_stinger_pending = ""


## ---- mini-boss music layer --------------------------------------------------------------------
func _mb_db_for(kind: String) -> float:
	if kind in ACCENT_KINDS:
		return linear_to_db(_acc_g * _acc_mul) if kind == _acc_cur and _acc_g > 0.001 else STEM_OFF_DB
	return linear_to_db(_mb_g * _mb_lift) if kind == _mb_cur and _mb_g > 0.001 else STEM_OFF_DB


func _mb_kick() -> void:   # intro/die sound played -> rescan right away
	_mb_scan_acc = MB_SCAN


func _mb_scan() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var best := ""
	var best_t := -1.0
	var best_rage := false
	var live := {}
	for e in _grp("minibosses"):
		if not is_instance_valid(e) or not e.is_in_group("minibosses") or e.is_queued_for_deletion() or e.get("dead") == true:
			continue
		var id: int = e.get_instance_id()
		if not _mb_seen.has(id):
			var sc = e.get_script()
			var kind: String = MB_KINDS.get(String(sc.resource_path).get_file() if sc is Script else "", "")
			_mb_seen[id] = [now, kind]
		live[id] = true
		var info: Array = _mb_seen[id]
		if info[1] != "" and float(info[0]) > best_t:
			best_t = float(info[0])
			best = info[1]
			best_rage = e.get("is_raging") == true
	if best == "" and _theme_layer != "":
		best = _theme_layer
		best_t = _theme_t - MB_INTRO_S + THEME_LAYER_DELAY
	var acc := _accent_kind(live.is_empty())
	if acc != _accent:
		_accent = acc
		_acc_req = acc
	_mb_rage_on = best_rage and best == _mb_cur
	for id in _mb_seen.keys():   # forget freed/dead ones
		if not live.has(id):
			_mb_seen.erase(id)
			_wave_mb_gone = true
	var want_on := _mb_cur if _mb_up else ""
	var pending: String = _mb_req if _mb_req != "-" else want_on
	if best != pending:
		_mb_req = best
		_mb_req_after = best_t + MB_INTRO_S if best != "" else now


## Bar line: apply a due layer request (fade starts exactly on the downbeat).
func _mb_on_bar() -> void:
	_acc_apply_req()
	if _mb_req == "-" or Time.get_ticks_msec() / 1000.0 < _mb_req_after:
		return
	_mb_apply_req()


func _accent_kind(no_mb: bool) -> String:
	if not _music_on or _versus_now() or not _is_ice_key(_cur_key) or not no_mb:
		return ""
	var k: String = WAVE_ACCENT.get((_wave - 1) % 15 + 1, "")
	if k == "wv":
		return k if (_wave_mb_gone or _break_on) else ""
	return "" if _break_on else k


func _acc_apply_req() -> void:
	if _acc_req == "-":
		return
	if _acc_req == "":
		_acc_up = false
	else:
		if _acc_req != _acc_cur:
			_acc_g = 0.0
		_acc_cur = _acc_req
		_acc_up = true
	_acc_req = "-"


func _mb_apply_req() -> void:
	if _mb_req == "":
		_mb_up = false
	else:
		if _mb_req != _mb_cur:
			_mb_g = 0.0   # different boss: new layer from silence (old slot drops to off)
		_mb_cur = _mb_req
		_mb_up = true
		_mb_rage_on = false
	_mb_req = "-"


func _update_mb(delta: float) -> void:
	_mb_scan_acc += delta
	if _mb_scan_acc >= MB_SCAN and is_inside_tree():
		_mb_scan_acc = 0.0
		_mb_scan()
	if _mb_req != "-" and not (_music_on and _beat_ok()) and Time.get_ticks_msec() / 1000.0 >= _mb_req_after:
		_mb_apply_req()   # no music / no beat clock: don't wait for a bar
	if _acc_req != "-" and not (_music_on and _beat_ok()):
		_acc_apply_req()
	var atgt := 1.0 if _acc_up else 0.0
	if _acc_g != atgt:
		_acc_g = minf(_acc_g + delta / ACC_FADE_IN, 1.0) if _acc_up else maxf(_acc_g - delta / ACC_FADE_OUT, 0.0)
	if _acc_g <= 0.0 and not _acc_up:
		_acc_cur = ""
	_acc_mul = move_toward(_acc_mul, db_to_linear(ACC_UNDER_THEME_DB) if (_mb_cur != "" and _mb_g > 0.0) else 1.0, delta)
	var tgt := 1.0 if _mb_up else 0.0
	if _mb_g != tgt:
		_mb_g = minf(_mb_g + delta / MB_FADE_IN, 1.0) if _mb_up else maxf(_mb_g - delta / MB_FADE_OUT, 0.0)
	_mb_lift = move_toward(_mb_lift, db_to_linear(MB_RAGE_DB) if _mb_rage_on else 1.0, delta)
	if is_equal_approx(_mb_g * _mb_lift, _mb_applied) and is_equal_approx(_acc_g * _acc_mul, _acc_applied):
		return
	_mb_applied = _mb_g * _mb_lift
	_acc_applied = _acc_g * _acc_mul
	var syncs: Array = _endless_syncs.values()
	if _fight_sync:
		syncs.append(_fight_sync)
	for sy in syncs:
		var m: Dictionary = sy.get_meta("mb", {})
		for kind in m:
			sy.set_sync_stream_volume(int(m[kind]), _mb_db_for(kind))
	if _mb_g <= 0.0 and not _mb_up:
		_mb_cur = ""


## ---- Versus ----------------------------------------------------------------------------------
func _vs_const(g, cname: String, def: float) -> float:
	var sc = g.get_script() if (g is Object and is_instance_valid(g)) else null
	if sc is Script:
		var m: Dictionary = (sc as Script).get_script_constant_map()
		if m.has(cname) and (m[cname] is float or m[cname] is int):
			return float(m[cname])
	return def


func _vs_arm(after: float) -> void:
	var bl := _beat_len(_cur_key) * 2.0 if _beat_ok() else 0.7
	_vs_cd_step = clampf(bl, 0.3, maxf((after - 0.2) / 3.0, 0.3))
	_vs_cd_at = _vs_t + after
	_vs_cd_next = 0
	while _vs_cd_next < 3 and _vs_cd_at - float(3 - _vs_cd_next) * _vs_cd_step < _vs_t:
		_vs_cd_next += 1   # too late for "3" (short gap): start at "2"


func _update_versus(delta: float) -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	if g == null or g.get("versus") != true:
		_vs_cd_at = -1.0
		_vs_seen_pending = false
		if _vs_stage != 0 or _want_key.begins_with("versus_s"):
			_vs_stage = 0
			if _music_on and _last_track == "fight" and _want_key.begins_with("versus_s"):
				_request(_track_key("fight"))   # back to coop music
		return
	if _music_on and _last_track == "fight" and not _want_key.begins_with("versus_s"):
		_vs_stage = 0
		_request(_track_key("fight"))   # versus detected after the music started (bar-synced)
	if not get_tree().paused:
		_vs_t += delta
	# first round: game waits VS_START_DELAY after the 2nd player (no signal) -> arm on _vs_pending
	var vr = g.get("vs_round")
	var pend: bool = g.get("_vs_pending") == true and (vr is int and vr == 0)
	if pend and not _vs_seen_pending:
		_vs_arm(_vs_const(g, "VS_START_DELAY", 2.0) - 0.3)   # its timer started a bit before we see it
	_vs_seen_pending = pend
	if _vs_cd_at >= 0.0 and _vs_cd_next < 3 and _vs_t >= _vs_cd_at - float(3 - _vs_cd_next) * _vs_cd_step:
		play("versus_round_start", null, _vs_cd_next)
		_vs_cd_next += 1


func _vs_music(wins) -> void:
	var lead := 0
	if wins is Dictionary:
		for k in wins:
			lead = maxi(lead, int(wins[k]))
	var g = _game_ref.get_ref() if _game_ref else null
	var need := int(_vs_const(g, "VS_WIN", 3.0))
	var st := 2 if lead >= need - 1 else (1 if lead >= 1 else 0)
	music_wave(8 if st == 2 else (4 if st == 1 else 2))
	_vs_set_stage(st)


## Versus music stage (versus_s0 neutral / s1 lead / s2 match point), bar-synced switch.
func _vs_set_stage(st: int) -> void:
	_vs_stage = st
	if _music_on and _last_track == "fight" and _want_key != _track_key("fight"):
		_request(_track_key("fight"))


## Is the running game a versus match? (game ref, else first node in group "game")
func _versus_now() -> bool:
	var g = _game_node()
	return g != null and is_instance_valid(g) and g.get("versus") == true


func _on_vs_round_started(_round = 0) -> void:
	_vs_cd_at = -1.0
	play("versus_round_start", null, 3)
	var g = _game_ref.get_ref() if _game_ref else null
	_vs_music(g.get("vs_wins") if g else {})


func _on_vs_round_won(pid = -1, wins = {}) -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var p: int = pid if pid is int else -1
	var need := int(_vs_const(g, "VS_WIN", 3.0))
	if p >= 0 and wins is Dictionary and int(wins.get(p, 0)) >= need:
		return   # match won: vs_match_won follows with the fanfare
	play("versus_round_win", null, p)
	_vs_arm(_vs_const(g, "VS_ROUND_GAP", 3.0))


func _on_vs_match_won(pid = -1, wins = {}) -> void:
	_vs_cd_at = -1.0
	var p: int = int(pid) if (pid is int or pid is float) else -1
	if p < 0 and _jingle_player and _jingle_player.playing and _jingle_player.get_meta("key", "") == "versus_match_win":
		_jingle_player.stop()   # a stray fanfare (e.g. play("versus_match_win") before the signal) never stays
	music_versus_match_win(p)
	if p < 0:
		_stop_key_voices("versus_round_draw")   # versus.gd may have played the round "hm?" first: jingle only
	_vs_end_t = Time.get_ticks_msec() / 1000.0
	_vs_end_winner = p
	_vs_end_n = (wins as Dictionary).size() if wins is Dictionary else 0


## Stop pool voices currently playing one of `key`'s streams.
func _stop_key_voices(key: String) -> void:
	if not _bank.has(key):
		return
	var arr: Array = _bank[key]
	for pl in _pool:
		if pl.playing and pl.stream in arr:
			pl.stop()


## Versus end screen: versus.gd (Build) times the podium entries itself (last places first) and calls
## stats_tick(i) per entry / stats_done(1) for the winner. Within VS_END_WINDOW after vs_match_won those
## are played as vs_podium thumps (v0 low places, v1 2nd, v2 winner) + go_mvp crown in the winner's voice.
const VS_END_WINDOW := 4.0
var _vs_end_t := -100.0
var _vs_end_winner := -1
var _vs_end_n := 0
func _vs_end_remap(key: String, v: int) -> Array:
	if Time.get_ticks_msec() / 1000.0 - _vs_end_t > VS_END_WINDOW or not _versus_now():
		return [key, v]
	if key == "stats_tick":
		if _vs_end_winner < 0:   # draw: the tied top blocks (last two entries) share the neutral 2nd-place thump
			return ["vs_podium", 1 if (v >= 0 and v >= _vs_end_n - 2) else 0]
		return ["vs_podium", 1 if (v >= 0 and v == _vs_end_n - 2) else 0]
	if _vs_end_winner >= 0:
		_sched_add(0.15, "go_mvp", _vs_end_winner)
	return ["vs_podium", 2]


## Grabscher release at `pos`: still HOLDing with grab time left -> freed early (Input escape calls
## _release() directly; struggle() plays gr_break itself, the following release is throttled away).
func _gr_early_release(pos: Vector3) -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node3D):
			continue
		var sc = e.get_script()
		if sc == null or not String(sc.resource_path).ends_with("grabscher.gd"):
			continue
		if e.global_position.distance_to(pos) > 0.3:
			continue
		var sm = sc.get_script_constant_map().get("S")
		var hold := int(sm.get("HOLD", -99)) if sm is Dictionary else -99
		var tm = e.get("timer")
		return e.get("state") == hold and (tm is float) and tm > 0.05
	return false


## waves.theme_wave(n, theme) (emitted right before music_wave(n) of the same wave).
func _on_theme_wave(_n = 0, theme = "") -> void:
	_theme_set(String(theme) if (theme is String or theme is StringName) else "")


## Re-read waves.wave_theme (music_wave(n) runs for every wave; "" -> layer leaves on the next bar).
func _theme_eval() -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var wv = g.get("waves") if (g is Node and is_instance_valid(g)) else null
	var th = wv.get("wave_theme") if (wv is Node and is_instance_valid(wv)) else null
	if th is String or th is StringName:
		_theme_set(String(th))


func _theme_set(theme: String) -> void:
	var k: String = THEME_LAYER.get(theme, "")
	if k == _theme_layer:
		return
	_theme_layer = k
	_theme_t = Time.get_ticks_msec() / 1000.0
	_mb_kick()


## ---- delayed one-shots (real time, keeps running while paused) ------------------------------
var _sched: Array = []   # [due (s), name, v]
func _sched_add(delay: float, sname: String, v: int = -1) -> void:
	_sched.append([Time.get_ticks_msec() / 1000.0 + delay, sname, v])


func _update_sched() -> void:
	if _sched.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var keep: Array = []
	for e in _sched:
		if now >= float(e[0]):
			play(String(e[1]), null, int(e[2]))
		else:
			keep.append(e)
	_sched = keep


## ---- boss telegraph (diaphragm_boss / wasabi_whale, group "bosses", polled – no hook needed) ------
## phase -> TELL (TELL_TIME 0.85 s): boss_tell at the boss, v by tell_next (SLAM 1, INHALE/SUCK 2, else 0);
## diaphragm SLAM start (target disc locked, boss jumps): boss_lock v0 at slam_to; whale DIVE last
## 0.55 s (target fixed): boss_lock v1 at dive_to. Untyped + is_instance_valid (bosses get freed).
var _boss_tell_state := {}   # instance id -> [last phase, dive locked]
func _update_boss_tell() -> void:
	if not is_inside_tree():
		return
	var bosses := _grp("bosses")
	if bosses.is_empty():
		if not _boss_tell_state.is_empty():
			_boss_tell_state.clear()
		return
	for b in bosses:
		if not is_instance_valid(b) or not (b is Node3D) or not b.is_in_group("bosses") or b.is_queued_for_deletion():
			continue
		var ph = b.get("phase")
		if not ph is int:
			continue
		var pm = _boss_phase_enum(b)
		if pm.is_empty():
			continue
		var id: int = b.get_instance_id()
		var st: Array = _boss_tell_state.get(id, [-1, false])
		var tell_i := int(pm.get("TELL", -99))
		if ph != st[0]:
			if ph == tell_i:
				var nx = b.get("tell_next")
				var v := 0
				if nx is int and nx == int(pm.get("SLAM", -99)): v = 1
				elif nx is int and (nx == int(pm.get("INHALE", -99)) or nx == int(pm.get("SUCK", -99))): v = 2
				play("boss_tell", b, v)
			elif ph == int(pm.get("SLAM", -99)):
				var to = b.get("slam_to")
				play("boss_lock", to if to is Vector3 else b, 0)
			st[1] = false
			st[0] = ph
		if ph == int(pm.get("DIVE", -99)) and not st[1]:
			var pt = b.get("ptimer")
			if pt is float and pt <= 0.55:
				st[1] = true
				var dt = b.get("dive_to")
				play("boss_lock", dt if dt is Vector3 else b, 1)
		_boss_tell_state[id] = st


var _boss_enum_cache := {}   # script path -> phase enum dict
func _boss_phase_enum(b) -> Dictionary:
	var sc = b.get_script()
	if sc == null:
		return {}
	var k: String = sc.resource_path
	if not _boss_enum_cache.has(k):
		var m: Dictionary = sc.get_script_constant_map()
		_boss_enum_cache[k] = m.get("P", {}) if m.get("P") is Dictionary else {}
	return _boss_enum_cache[k]


## Game over screen (game_over.gd: stats_done when the numbers finish): "NEUER REKORD!" stamp on a
## record, MVP crown pling (coop, highest score, same pick as the screen) in the MVP's voice.
func _go_extras(rec: bool) -> void:
	if _versus_now():
		return
	if rec:
		_sched_add(0.12, "go_record")
	if _run_stats.size() > 1:
		var best := -1
		var mvp := -1
		for e in _run_stats:
			if e is Dictionary and int(e.get("score", 0)) > best:
				best = int(e.get("score", 0))
				mvp = int(e.get("pid", 0))
		if mvp >= 0:
			_sched_add(0.55 if rec else 0.3, "go_mvp", mvp)


## Versus match fanfare (Music bus jingle, music off); v = winner pid.
func music_versus_match_win(pid: int = 0) -> void:
	if _jingle_player and _jingle_player.playing and String(_jingle_player.get_meta("key", "")).begins_with("versus_match_"):
		return   # no double (signal + direct call), never a fanfare over the draw jingle
	if pid < 0:
		_play_jingle("versus_match_draw")   # draw: no winner fanfare, no P1 voice
		return
	_play_jingle("versus_match_win", pid % 4)


## ---- Daily challenge modifier ------------------------------------------------------------------
## game.daily_mod_set(id) (emitted deferred at setup, so game.daily_mod is also read when the game node is
## found): stinger mod_<id> (unknown id -> mod_generic) on the next beat, transposed to the music key,
## + cheap Music-bus colour (no new stems): eiszeit reverb + high shelf up, nachtschicht high shelf down
## (dark/muffled), glaskanone mild overdrive; dauerhicks/gurkenregen/turbo: none (turbo pitch would detune
## the key-matched stingers). Cleared when the game node changes/is freed or a new mod is set.
const MOD_KNOWN := ["eiszeit", "nachtschicht", "glaskanone", "dauerhicks", "turbo", "gurkenregen"]
var _mod_id := ""
var _mod_game_id := 0
var _mod_pending := ""
var _mod_pending_t := 0.0
var _mod_fx: Array = []


func _on_daily_mod_set(id = "") -> void:
	var m: String = String(id) if (id is String or id is StringName) else ""
	if m == "" or m == _mod_id:
		return
	_mod_clear_fx()
	_mod_id = m
	_mod_pending = "mod_" + m if MOD_KNOWN.has(m) else "mod_generic"
	_mod_pending_t = Time.get_ticks_msec() / 1000.0
	_mod_apply_fx(m)


func _mod_fire() -> void:
	if _mod_pending == "":
		return
	var k := _mod_pending
	_mod_pending = ""
	if not _bank.has(k):
		k = "mod_generic"
	play(k)


## Beat line: play a pending mod stinger on the beat.
func _mod_on_beat() -> void:
	if _mod_pending != "":
		_mod_fire()


func _update_mod() -> void:
	var g = _game_ref.get_ref() if _game_ref else null
	var gid: int = g.get_instance_id() if g else 0
	if gid != _mod_game_id:   # new run / scene reload / back to title
		_mod_game_id = gid
		if _mod_id != "":
			_mod_clear_fx()
			_mod_id = ""
			_mod_pending = ""
		if g:
			var dm = g.get("daily_mod")
			if (dm is String or dm is StringName) and String(dm) != "":
				_on_daily_mod_set(String(dm))
	if _mod_pending != "" and Time.get_ticks_msec() / 1000.0 - _mod_pending_t > 2.0:
		_mod_fire()   # no beat clock (music not running yet): don't wait forever


func _mod_apply_fx(m: String) -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b == -1:
		return
	var fx: Array = []
	match m:
		"eiszeit":
			var rv := AudioEffectReverb.new()
			rv.room_size = 0.55
			rv.damping = 0.3
			rv.wet = 0.12
			rv.dry = 1.0
			var hs := AudioEffectHighShelfFilter.new()
			hs.cutoff_hz = 6000.0
			hs.gain = 1.4
			fx = [rv, hs]
		"nachtschicht":
			var hs := AudioEffectHighShelfFilter.new()
			hs.cutoff_hz = 2500.0
			hs.gain = 0.45
			fx = [hs]
		"glaskanone":
			var d := AudioEffectDistortion.new()
			d.mode = AudioEffectDistortion.MODE_OVERDRIVE
			d.drive = 0.12
			d.pre_gain = 0.0
			d.post_gain = -2.0
			d.keep_hf_hz = 16000.0
			fx = [d]
	for e in fx:
		AudioServer.add_bus_effect(b, e)
		_mod_fx.append(e)


func _mod_clear_fx() -> void:
	var b := AudioServer.get_bus_index(BusSetup.MUSIC_BUS)
	if b != -1:
		for i in range(AudioServer.get_bus_effect_count(b) - 1, -1, -1):
			if _mod_fx.has(AudioServer.get_bus_effect(b, i)):
				AudioServer.remove_bus_effect(b, i)
	_mod_fx.clear()


## Active daily modifier id ("" if none) as Sfx sees it.
func daily_mod() -> String:
	return _mod_id


## ---- Versus power-ups --------------------------------------------------------------------------
## powerup_turbo/_schild start a quiet loop on the player (duration = Core's 6 s / 8 s, refreshed on re-pickup,
## node-bound = freed-safe); shield_break and powerup_changed(kind, false) stop it early.
var _pu_loops := {}   # "turbo:<instance id>" -> loop handle


func _powerup_loop(key: String, node) -> void:
	if not (node is Node3D) or not is_instance_valid(node):
		return
	var kind := "turbo" if key == "powerup_turbo" else "schild"
	var id := "%s:%d" % [kind, node.get_instance_id()]
	if key == "shield_break":
		if _pu_loops.has("schild:%d" % node.get_instance_id()):
			loop_stop(int(_pu_loops["schild:%d" % node.get_instance_id()]))
			_pu_loops.erase("schild:%d" % node.get_instance_id())
		return
	_pu_loops[id] = loop_start(kind, node, 6.0 if kind == "turbo" else 8.0)
	if node.has_signal("powerup_changed") and not node.has_meta("_sfx_pu_hooked"):
		node.set_meta("_sfx_pu_hooked", true)
		node.connect("powerup_changed", _on_powerup_changed.bind(node))


func _on_powerup_changed(kind, on, node) -> void:
	if on == true or not is_instance_valid(node):
		return
	var id := "%s:%d" % [String(kind), node.get_instance_id()]
	if _pu_loops.has(id):
		loop_stop(int(_pu_loops[id]))
		_pu_loops.erase(id)


## ---- Laternen-Geist ----------------------------------------------------------------------------
## Orb (lantern_ember.gd) gets a positional hum loop bound to the node (freed-safe via loop_start).
func _lg_attach(pos = null) -> void:
	if not is_inside_tree():
		return
	var parents := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e is Node3D and e.get_parent() and (pos == null or not (pos is Vector3) or (e as Node3D).global_position.distance_to(pos) < 1.0):
			parents[e.get_parent()] = true
	if parents.is_empty() and get_tree().current_scene:
		parents[get_tree().current_scene] = true
	for par in parents:
		for c in (par as Node).get_children():
			if c is Node3D and not c.has_meta("_sfx_hum") and not c.is_queued_for_deletion():
				var sc = c.get_script()
				if sc is Script and String(sc.resource_path).ends_with("lantern_ember.gd"):
					c.set_meta("_sfx_hum", true)
					loop_start("laternengeist_irrlicht", c)


## ---- game over / stats screen loop ----------------------------------------------------------
## game.run_stats_ready(stats) (Core, right before game_over): arms the stats screen; if no
## music_game_over() follows within 0.5 s, the game_over jingle (+ highscore on a table rank) is played here.
func _on_run_stats_ready(stats = null) -> void:
	_run_stats = stats if stats is Array else []
	for e in _run_stats:
		if e is Dictionary and (e.get("record") == true or e.get("new_record") == true or e.get("highscore") == true):
			_go_record = true
	if _stats_state == 0 and _go_pending_t < 0.0:
		_go_pending_t = Time.get_ticks_msec() / 1000.0


func _go_fallback() -> void:
	if _go_pending_t < 0.0 or Time.get_ticks_msec() / 1000.0 - _go_pending_t < 0.5:
		return
	_go_pending_t = -1.0
	if _stats_state != 0:
		return
	music_game_over()
	var hs: Script = load(HS_SCRIPT) if ResourceLoader.exists(HS_SCRIPT) else null
	var lr = hs.get("last_rank") if hs else null
	if (lr is int and lr >= 0) or _go_record:
		music_highscore()


func _update_stats(delta: float) -> void:
	_go_fallback()
	if _stats_state == 0 or _stats_player == null:
		return
	var gone := false
	if _stats_game != null:
		var g = _stats_game.get_ref()
		gone = g == null or not is_instance_valid(g) or g.is_queued_for_deletion()
	if _music_on or gone:   # new run / title / scene reload
		_stats_g = maxf(_stats_g - delta / STATS_FADE_OUT, 0.0)
		if _stats_g <= 0.0:
			_stats_player.stop()
			_stats_state = 0
			_go_record = false
	elif _stats_state == 1:
		if _hs_pending or (_jingle_player and _jingle_player.playing):
			_stats_t = 0.0
			return
		_stats_t += delta
		if _stats_t < STATS_GAP:
			return
		if not _music.has("stats_loop"):
			if _render_queue.has("stats_loop"):
				_render_queue.erase("stats_loop")
				_render_queue.push_front("stats_loop")
			return
		_stats_player.stream = _music["stats_loop"]
		_stats_player.play()
		_stats_state = 2
	else:
		_stats_g = minf(_stats_g + delta / STATS_FADE_IN, 1.0)
	if _stats_player.playing:
		_stats_player.volume_db = music_volume_db + linear_to_db(maxf(_stats_g * get_category_volume("music"), 0.0001))


## Is the stats-screen loop playing? (game over screen)
func stats_music_playing() -> bool:
	return _stats_state == 2 and _stats_player != null and _stats_player.playing


## Is the mini-boss layer audible right now? (kind or "")
func miniboss_layer() -> String:
	return _mb_cur if _mb_g > 0.01 else ""


## ---- perks ---------------------------------------------------------------------------------
func _perk_timeout_s() -> float:
	var g = _game_ref.get_ref() if _game_ref else null
	if g and is_instance_valid(g) and g.get_script():
		return float(g.get_script().get_script_constant_map().get("PERK_TIMEOUT", 8.0))
	return 8.0


func _on_perk_offer(a = null, _ids = null) -> void:
	var pid := _as_pid(a)
	if pid < 0:
		return   # freed node / garbage
	var now := Time.get_ticks_msec() / 1000.0
	_perk_deadline[pid] = now + _perk_timeout_s()
	# several players offered in the same frame/round -> one jingle
	if _perk_offer_pending < 0.0 and now - _perk_offer_last > 2.0:
		_perk_offer_pending = now


func _on_perk_chosen(a = null, _id = null, level = 1) -> void:
	var pid := _as_pid(a)
	if pid < 0:
		return   # freed node / garbage
	_perk_deadline.erase(pid)
	var lv := int(level) if (level is int or level is float) else 1
	var nd = _player_node(pid) if pid >= 0 else null
	_perk_pick_pid = pid
	play("perk_pick", nd if nd is Node3D and nd.is_inside_tree() else null, maxi(lv, 1))
	_perk_pick_pid = -1


func _on_beat_perk() -> void:
	if _perk_offer_pending >= 0.0:
		_perk_offer_pending = -1.0
		_perk_offer_last = Time.get_ticks_msec() / 1000.0
		play("perk_offer")


func _update_perks() -> void:
	if _perk_offer_pending < 0.0 and _perk_deadline.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _perk_offer_pending >= 0.0 and (not (_music_on and _beat_ok()) or now - _perk_offer_pending > PERK_BEAT_WAIT):
		_on_beat_perk()   # no music / no beat in time -> now
	if _perk_deadline.is_empty():
		return
	var g = _game_ref.get_ref() if _game_ref else null
	var pend = g.get("perk_pending") if g and is_instance_valid(g) else null
	var first := INF
	for pid in _perk_deadline.keys():
		if pend is Dictionary and not pend.has(pid):
			_perk_deadline.erase(pid)   # chosen/cleared without a signal we saw
			continue
		first = minf(first, float(_perk_deadline[pid]))
	if first == INF:
		_perk_tick_sec = -1
		return
	var left := first - now
	var sec := int(ceil(left))
	if left > 0.0 and sec <= PERK_TICKS and sec != _perk_tick_sec:
		_perk_tick_sec = sec
		play("perk_timeout", null, sec)
	elif left <= 0.0:
		_perk_tick_sec = -1


## Arena stinger key that belongs to a music key ("" for boss/title/...).
func _arena_stinger_for(k: String) -> String:
	if k.begins_with("night_s"):
		return "arena_nachtmarkt"
	if _is_ice_key(k):
		return "arena_eisdiele"
	if k == "fight" or k.begins_with("endless_s"):
		return "arena_kueche"
	return ""


func _key_stage(k: String) -> int:
	var i := k.rfind("_s")
	return clampi(k.substr(i + 2, 1).to_int(), 0, SfxGen.ENDLESS_STAGES) if i >= 0 else 0


## Leftover arena-bound loops (grill_sizzle, ice_slide, scoop_roll) after an arena change -> release.
func _sweep_arena_loops() -> void:
	if _arena_sweep_at < 0.0 or Time.get_ticks_msec() / 1000.0 < _arena_sweep_at:
		return
	_arena_sweep_at = -1.0
	for L in _loops.duplicate():
		if L.out or not ARENA_LOOPS.has(L.key):
			continue
		var need: String = ARENA_LOOPS[L.key]
		if (need == "night" and not _night) or (need == "ice" and not _ice) or (need == "kueche" and (_night or _ice)):
			_loop_release(L, false)


func _free_music_player() -> AudioStreamPlayer:
	var best: AudioStreamPlayer = null
	for mp in _music_players:
		if mp == _music_player and mp.playing:
			continue
		if not mp.playing:
			return mp
		if best == null or float(mp.get_meta("x")) < float(best.get_meta("x")):
			best = mp
	if best == null:
		best = _music_players[0] if _music_players[0] != _music_player else _music_players[1]
	best.stop()
	return best


func _fade_all_out() -> void:
	for mp in _music_players:
		if mp.playing:
			mp.set_meta("dir", -1.0 * XFADE / MUSIC_FADE_OUT)


func _update_fades(delta: float) -> void:
	var base := music_volume_db + _wave_boost_db + _mheat_comp_db + _blift_comp_db + _pause_db + maxf(minf(_duck_db, _dyn_duck_db), MUSIC_DUCK_FLOOR_DB) + linear_to_db(maxf(get_category_volume("music"), 0.0001))
	for mp in _music_players:
		var x: float = mp.get_meta("x")
		var dir: float = mp.get_meta("dir")
		if dir != 0.0:
			x = clampf(x + dir * delta / XFADE, 0.0, 1.0)
			mp.set_meta("x", x)
			if (dir > 0.0 and x >= 1.0) or (dir < 0.0 and x <= 0.0):
				mp.set_meta("dir", 0.0)
				if x <= 0.0:
					mp.stop()
		var g := sin(x * PI * 0.5)
		mp.volume_db = base + linear_to_db(maxf(g, 0.0001))
	if _jingle_player and _jingle_player.playing:
		pass




# ---------------------------------------------------------------- internals

func _oh_state(pid: int) -> Dictionary:
	if _oh.has(pid):
		return _oh[pid]
	var st := {"on": false, "kon": false, "sv": 0.0, "kv": 0.0}
	for k in ["steam", "kettle"]:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = _sfx_bus
		p3.attenuation_model = attenuation_model
		p3.unit_size = unit_size
		p3.max_distance = max_distance
		p3.panning_strength = panning_strength
		p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p3)
		var p2 := AudioStreamPlayer.new()
		p2.bus = _sfx_bus
		add_child(p2)
		st[k + "3"] = p3
		st[k + "2"] = p2
	_oh[pid] = st
	return st


func _oh_pos(pid: int) -> Variant:
	var v = _player_nodes.get(pid)
	if v is Vector3:
		return v
	if v is WeakRef:
		var n = v.get_ref()
		if n is Node3D and is_instance_valid(n) and n.is_inside_tree():
			return n.global_position + Vector3.UP
	return null


## Per-player overheat loops driven by set_heat (hysteresis, smoothing, shared gain).
func _update_overheat(delta: float) -> void:
	if _heat.is_empty():
		return
	_oh_acc += delta
	if _oh_acc < SLOW_TICK:
		return
	delta = _oh_acc
	_oh_acc = 0.0
	var active := 0
	for pid in _heat:
		var h: float = _heat[pid]
		if h >= OH_OFF or (_oh.has(pid) and _oh[pid].sv > 0.01):
			active += 1
	var share := -OH_SHARE_DB_PER_DOUBLING * log(maxf(active, 1)) / log(2.0)
	var cat := linear_to_db(maxf(get_category_volume("ambient"), 0.0001))
	for pid in _heat:
		var h: float = _heat[pid]
		if not _oh.has(pid) and h < OH_ON:
			continue
		var st := _oh_state(pid)
		if not st.on and h >= OH_ON:
			st.on = true
		elif st.on and h < OH_OFF:
			st.on = false
		if not st.kon and h >= OH_KETTLE_ON:
			st.kon = true
		elif st.kon and h < OH_KETTLE_OFF:
			st.kon = false
		var x := clampf((h - OH_ON) / (1.0 - OH_ON), 0.0, 1.0)
		var kx := clampf((h - OH_KETTLE_ON) / (1.0 - OH_KETTLE_ON), 0.0, 1.0)
		var s_t := lerpf(0.35, 1.0, x) if st.on else 0.0
		var k_t := lerpf(0.5, 1.0, kx) if st.kon else 0.0
		var a := clampf(delta / OH_SMOOTH, 0.0, 1.0)
		st.sv += (s_t - st.sv) * a
		st.kv += (k_t - st.kv) * a
		var pos = _oh_pos(pid)
		var wm: float = float(PLAYER_VOICES[int(pid) % PLAYER_VOICES.size()].get("whistle", 1.0))
		var fr: Dictionary = _frost.get(pid, {})
		if fr.get("on", false):
			share += CLASH_DB   # frost loop on the same player -> mix both quieter
		_oh_drive(st, "steam", st.sv, OH_STEAM_DB + share + cat, lerpf(0.9, 1.35, x) * sqrt(wm), pos)
		_oh_drive(st, "kettle", st.kv, OH_KETTLE_DB + share + cat, lerpf(1.0, 1.12, kx) * wm, pos)


func _oh_drive(st: Dictionary, k: String, lin: float, db: float, pitch: float, pos) -> void:
	var p3: AudioStreamPlayer3D = st[k + "3"]
	var p2: AudioStreamPlayer = st[k + "2"]
	if lin < 0.001:
		if p3.playing:
			p3.stop()
		if p2.playing:
			p2.stop()
		return
	if not _music.has(k):
		if _render_queue.has(k):   # fallback: render it next
			_render_queue.erase(k)
			_render_queue.push_front(k)
		return
	var use: Node = p3 if pos != null else p2
	var other: Node = p2 if pos != null else p3
	if other.playing:
		other.stop()
	if use.stream != _music[k]:
		use.stream = _music[k]
	if pos != null:
		p3.global_position = pos
	use.volume_db = db + linear_to_db(lin)
	use.pitch_scale = pitch
	if not use.playing:
		use.play(_rng.randf_range(0.0, 5.0))


# ---------------------------------------------------------------- generic loops

func loop_start(loop_name: String, node_or_pos = null, duration: float = 0.0) -> int:
	var key: String = ALIASES.get(loop_name.to_lower(), loop_name.to_lower())
	if not LOOPS.has(key):
		push_warning("Sfx: unknown loop '%s'" % loop_name)
		return -1
	var node: Node3D = null
	var pos = null
	if node_or_pos is Node3D and is_instance_valid(node_or_pos):
		node = node_or_pos
		if not node.is_inside_tree():
			return -1
	elif node_or_pos is Vector3:
		pos = node_or_pos
	var now := Time.get_ticks_msec() / 1000.0
	if node:
		for L in _loops:
			if L.key == key and not L.out and L.node != null and L.node.get_ref() == node:
				L.until = now + duration if duration > 0.0 else -1.0
				return L.h
	var cfg: Dictionary = LOOPS[key]
	var same := _loops.filter(func(L): return L.key == key and not L.out)
	if same.size() >= int(cfg.get("limit", 3)):
		same.sort_custom(func(a, b): return a.t < b.t)
		_loop_release(same[0], true)
	var L := {"h": _loop_next, "key": key, "node": weakref(node) if node else null, "pos": pos,
		"p3": null, "p2": null, "t": now, "until": now + duration if duration > 0.0 else -1.0,
		"g": 0.0, "out": false, "pitch": _rng.randf_range(0.95, 1.05), "vol": 1.0}
	if node and (key == "frost" or key == "turbo" or key == "schild") and _as_pid(node) >= 0:
		var hp: float = HICKS_PITCH[_as_pid(node) % HICKS_PITCH.size()]
		L.pitch = sqrt(hp) * _rng.randf_range(0.98, 1.02)   # teeth chatter in the player's colour
	_loop_next += 1
	if node or pos != null:
		L.p3 = _loop_free3.pop_back() if not _loop_free3.is_empty() else _new_loop3()
	else:
		L.p2 = _loop_free2.pop_back() if not _loop_free2.is_empty() else _new_loop2()
	if node:
		# one connection per node (several loops may share it; bound callables of the same method
		# count as "already connected" in Godot 4.3)
		var cb := _on_loop_node_gone.bind(node.get_instance_id())
		if not node.tree_exiting.is_connected(cb):
			node.tree_exiting.connect(cb, CONNECT_ONE_SHOT)
	_loops.append(L)
	_loops_dirty = true
	var sk: String = cfg.get("stream", key)
	if cfg.has("stream_pid"):
		var lp := 0
		if node and _as_pid(node) >= 0:
			lp = _as_pid(node) % 4
		sk = String(cfg.stream_pid) % lp
		L.pitch = _rng.randf_range(0.98, 1.02)
	L.sk = sk
	if cfg.has("rise"):
		L.pitch = _rng.randf_range(0.97, 1.03)
	if not _music.has(sk) and _render_queue.has(sk):   # fallback: render it next
		_render_queue.erase(sk)
		_render_queue.push_front(sk)
	return L.h


## ---- sprint -------------------------------------------------------------------
## Manual sprint state (optional; the "players" group is polled automatically).
func set_sprint(pid: int, on: bool, node = null) -> void:
	_sprint_manual[pid] = {"on": on, "node": weakref(node) if node is Node3D else null}


func _update_sprint(delta: float) -> void:
	if not is_inside_tree():
		return
	_sprint_acc += delta
	if _sprint_acc < SPRINT_TICK:
		return
	_sprint_acc = 0.0
	var now := Time.get_ticks_msec() / 1000.0
	var seen := {}
	for n in _grp("players"):
		if not is_instance_valid(n) or not (n is Node3D) or not n.is_in_group("players") or not ("pid" in n):
			continue
		var pid := _as_pid(n.get("pid"))
		if pid < 0:
			continue
		var on: bool = n.get("sprinting") == true and n.get("alive") != false and not n.is_in_group("downed")
		if _sprint_manual.has(pid):
			on = on or bool(_sprint_manual[pid].on)
		seen[pid] = true
		_sprint_step(pid, on, n, now)
		if _ice:
			_slide_step(pid, n)
	for pid in _sprint_manual:   # manual-only players (no node in the group)
		if not seen.has(pid):
			var wr = _sprint_manual[pid].node
			var node = wr.get_ref() if wr is WeakRef else null
			_sprint_step(pid, bool(_sprint_manual[pid].on) and node != null, node, now)
	for pid in _sprint.keys():
		if not seen.has(pid) and not _sprint_manual.has(pid) and _sprint[pid].h >= 0:
			loop_stop(int(_sprint[pid].h))
			_sprint.erase(pid)


## Eisdiele: per-player ice slide loop from drift (velocity not where the stick points / gliding).
func _slide_step(pid: int, n) -> void:
	if not (is_instance_valid(n) and n is Node3D):
		return
	var v = n.get("vel")
	if not (v is Vector3):
		v = n.get("velocity")
	var amt := 0.0
	if v is Vector3 and n.get("alive") != false:
		var vx := Vector2(v.x, v.z)
		var spd := vx.length()
		if spd > 3.0:
			var m := Vector2.ZERO
			var inp := get_node_or_null("/root/Inputs")
			if inp and inp.has_method("get_move3"):
				var m3: Vector3 = inp.get_move3(pid)
				m = Vector2(m3.x, m3.z)
			var d := m.normalized() if m.length() > 0.2 else Vector2.ZERO
			var mis := (vx - d * spd).length() / spd   # 0 = going where steered, 1 = gliding, 2 = reverse
			var tr: float = float(n.call("traction")) if n.has_method("traction") else 0.3
			amt = clampf(mis * 0.7, 0.0, 1.0) * clampf(spd / 6.0, 0.0, 1.0) * clampf((1.0 - tr) * 1.3, 0.0, 1.0)
	var h: int = int(_slide.get(pid, -1))
	if h >= 0 and not _loops.any(func(L): return L.h == h and not L.out):
		h = -1   # stolen by the limit / node gone
		_slide.erase(pid)
	if h < 0 and amt >= SLIDE_ON:
		h = loop_start("ice_slide", n)
		if h >= 0:
			_slide[pid] = h
	elif h >= 0 and amt < SLIDE_OFF:
		loop_stop(h)
		_slide.erase(pid)
	if h >= 0 and _slide.has(pid):
		loop_set(h, lerpf(0.45, 1.0, amt), lerpf(0.92, 1.12, amt))


func _sprint_step(pid: int, on: bool, node, now: float) -> void:
	var S: Dictionary = _sprint.get(pid, {"on": false, "t_on": -1.0, "t_off": -1.0, "h": -1})
	if on:
		S.t_off = -1.0
		if S.t_on < 0.0:
			S.t_on = now
		if not S.on and now - float(S.t_on) >= SPRINT_ON_DELAY and node is Node3D:
			S.on = true
			play("sprint_start", node, pid)
			S.h = loop_start("sprint", node)
	else:
		S.t_on = -1.0
		if S.on:
			if S.t_off < 0.0:
				S.t_off = now
			if now - float(S.t_off) >= SPRINT_OFF_DELAY:
				S.on = false
				if int(S.h) >= 0:
					loop_stop(int(S.h))
				S.h = -1
	_sprint[pid] = S


## ---- pickups / hiccup modes ---------------------------------------------------
## Hiccup mode for a player: "pickle" (sour, fast, high) or "" (normal); dur <= 0 = until reset.
func set_hicks_mode(pid: int, mode: String, dur: float = PICKLE_TIME) -> void:
	if mode == "":
		_hicks_mode.erase(pid)
		return
	var now := Time.get_ticks_msec() / 1000.0
	_hicks_mode[pid] = {"mode": mode, "until": now + dur if dur > 0.0 else -1.0}


func hicks_mode(pid: int) -> String:
	if not _hicks_mode.has(pid):
		return ""
	var m: Dictionary = _hicks_mode[pid]
	if m.until > 0.0 and Time.get_ticks_msec() / 1000.0 >= float(m.until):
		_hicks_mode.erase(pid)
		return ""
	return m.mode


## Connect game.pickup / game.sour_changed whenever a (new) game node appears (group "game").
func _update_game_hooks(delta: float) -> void:
	_game_scan_t -= delta
	if _game_scan_t > 0.0 or not is_inside_tree():
		return
	_game_scan_t = 0.5
	var g = _game_node()
	if g and (_tut_ref == null or _tut_ref.get_ref() == null):
		var tut = g.get_node_or_null("Tutorial")
		if tut and "step" in tut:
			_tut_ref = weakref(tut)
			_tut_step = -1
			_tut_done = false
	if g:
		var wv = g.get("waves")
		if wv is Node and is_instance_valid(wv) and wv.has_signal("theme_wave") and not wv.is_connected("theme_wave", _on_theme_wave):
			wv.connect("theme_wave", _on_theme_wave)
		if wv is Node and is_instance_valid(wv) and wv.has_signal("wave_cleared") and not wv.is_connected("wave_cleared", _on_wave_cleared):
			wv.connect("wave_cleared", _on_wave_cleared)
	if g == null or (_game_ref != null and _game_ref.get_ref() == g):
		return
	_game_ref = weakref(g)
	_air.clear()
	_pst.clear()
	_theme_layer = ""
	_stinger_ok_after = Time.get_ticks_msec() / 1000.0 + ARENA_STINGER_QUIET
	_stinger_pending = ""
	for sn in CHAIN_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_chain):
			g.connect(sn, _on_chain)
	for sn in CHAIN_MULTI_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_chain_multi):
			g.connect(sn, _on_chain_multi)
	for sn in REVIVE_SIGNALS:
		if g.has_signal(sn) and not g.is_connected(sn, _on_revived):
			g.connect(sn, _on_revived)
	for sn in PERK_SIGNALS:
		var cb := Callable(self, PERK_SIGNALS[sn])
		if g.has_signal(sn) and not g.is_connected(sn, cb):
			g.connect(sn, cb)
	if g.has_signal("arena_changed") and not g.is_connected("arena_changed", _on_arena):
		g.connect("arena_changed", _on_arena)
	var an = g.get("arena_name")
	if an is String or an is StringName:
		set_arena(String(an))
	if g.has_signal("pickup") and not g.is_connected("pickup", _on_pickup):
		g.connect("pickup", _on_pickup)
	if g.has_signal("sour_changed") and not g.is_connected("sour_changed", _on_sour):
		g.connect("sour_changed", _on_sour)
	if g.has_signal("daily_mod_set") and not g.is_connected("daily_mod_set", _on_daily_mod_set):
		g.connect("daily_mod_set", _on_daily_mod_set)
	for sn in ["vs_round_started", "vs_round_won", "vs_match_won"]:
		var cb := Callable(self, "_on_" + sn)
		if g.has_signal(sn) and not g.is_connected(sn, cb):
			g.connect(sn, cb)
	if g.has_signal("run_stats_ready") and not g.is_connected("run_stats_ready", _on_run_stats_ready):
		g.connect("run_stats_ready", _on_run_stats_ready)
	if g.has_signal("jump_pad_used") and not g.is_connected("jump_pad_used", _on_jump_pad):
		g.connect("jump_pad_used", _on_jump_pad)
	if g.has_signal("boss_phase_changed") and not g.is_connected("boss_phase_changed", _on_boss_phase_changed):
		g.connect("boss_phase_changed", _on_boss_phase_changed)


## ---- arena (night market) ------------------------------------------------------
func set_arena(arena_name: String) -> void:
	var a := arena_name.to_lower()
	if a == _arena:
		return
	var first := _arena == ""
	_arena = a
	var night := a in NIGHT_ARENAS
	var ice := a in ICE_ARENAS
	if night == _night and ice == _ice:
		return
	_night = night
	_ice = ice
	var now := Time.get_ticks_msec() / 1000.0
	_arena_sweep_at = now + ARENA_SWEEP_S
	if not first and now >= _stinger_ok_after:
		_stinger_pending = "arena_nachtmarkt" if night else ("arena_eisdiele" if ice else "arena_kueche")
		_stinger_until = now + ARENA_STINGER_WAIT
	else:
		_stinger_pending = ""
	var need := []
	if night:
		need = ["ambient_night", "night_s%d" % _endless_stage]
	elif ice:
		need = ["ambient_ice", "ice_s%d" % _endless_stage]
	for k in need:
		if not _music.has(k) and _render_queue.has(k):   # fallback: render next
			_render_queue.erase(k)
			_render_queue.push_front(k)
	if not ice:
		for pid in _slide.keys():
			loop_stop(int(_slide[pid]))
		_slide.clear()
	if _music_on and _last_track == "fight":
		_request(_track_key("fight"))   # bar-synced crossfade


func _on_arena(arena_name = "") -> void:
	set_arena(str(arena_name) if arena_name != null else "")


## ---- hiccup chain ---------------------------------------------------------------
func play_chain(length: int, pids: Array = [], pos = null) -> void:
	length = clampi(length, 2, 4)
	var zapped := 0
	for pid in pids:
		var n = pid if pid is Node3D and is_instance_valid(pid) and pid.is_inside_tree() else _player_node(_as_pid(pid))
		if n:
			play("chain_zap", n)
			zapped += 1
	if zapped == 0:
		play("chain_zap", pos)
	play("chain_chord", null, length)


## Semitones from C to the running music's key (folded to -6..+6).
func _chain_semis() -> int:
	var k := _cur_key if _music_on else ""
	var st := 0
	if k.begins_with("endless_s"):
		st = k.substr(9, 1).to_int()
	elif k.begins_with("night_s"):
		st = k.substr(7, 1).to_int()
	elif _is_ice_key(k):
		st = k.substr(5, 1).to_int()
	elif k.begins_with("boss_p"):
		st = 4 + int(SfxGen.BOSS_TRANSPOSE[clampi(k.substr(6).to_int(), 1, 4) - 1])
	elif k.begins_with("whale_p"):
		st = 3 + int(SfxGen.WHALE_TRANSPOSE[clampi(k.substr(7).to_int(), 1, 4) - 1])
	if st > 6:
		st -= 12
	return st


## Number -> int, player node with numeric pid -> pid, anything else -> -1 (never crashes).
func _as_pid(x) -> int:
	if x is int:
		return x
	if x is float:
		return int(x)
	if typeof(x) == TYPE_OBJECT and is_instance_valid(x) and "pid" in x:
		var v = x.get("pid")
		if v is int or v is float:
			return int(v)
	return -1


## Flexible signal handler: (length, pids[, pos]) or (pids[, pos]) or (length).
func _on_chain(a = 2, b = null, c = null) -> void:
	if typeof(a) == TYPE_OBJECT or typeof(b) == TYPE_OBJECT:
		# Core: hicks_chain(a: Node, b: Node, hits) – nodes may already be freed
		var pids: Array = []
		var sum := Vector3.ZERO
		var cnt := 0
		for x in [a, b]:
			var nd := _live_node(x)
			if nd == null:
				continue
			var pid := _as_pid(nd)
			if pid >= 0:
				pids.append(pid)
			if nd is Node3D and nd.is_inside_tree():
				sum += nd.global_position
				cnt += 1
		var n := 2
		if c is int or c is float:
			n = clampi(int(c), 2, 4)
		elif c is Array:
			n = clampi(c.size(), 2, 4)
		if Time.get_ticks_msec() - _chain_multi_ms < CHAIN_DEDUPE_MS:
			return
		# deferred to end of frame so a same-frame hicks_chain_multi can replace it
		if _chain_pending.is_empty():
			call_deferred("_flush_chain")
		_chain_pending.append([n, pids, sum / cnt if cnt > 0 else null])
		return
	if a is Array:
		play_chain(a.size(), a, b if b is Vector3 else null)
	else:
		play_chain(int(a) if (a is int or a is float) else 2, b if b is Array else [], c if c is Vector3 else (b if b is Vector3 else null))


## Revive: (player Node | pid [, ...]) – freed-safe, pid-aware, positional; once per pid per REVIVE_DEDUPE.
func _on_revived(a = null, b = null) -> void:
	var nd := _live_node(a)
	var pid := _as_pid(nd) if nd else _as_pid(a)
	if pid < 0 and _live_node(b):
		nd = _live_node(b)
		pid = _as_pid(nd)
	if nd == null and pid >= 0:
		nd = _player_node(pid)
		if nd == null:
			var v = _player_nodes.get(pid)
			nd = _live_node(v.get_ref()) if v is WeakRef else null
	if pid < 0:
		return   # freed node / garbage: nothing to attach it to
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_revive_last.get(pid, -100.0)) < REVIVE_DEDUPE:
		return
	_revive_last[pid] = now
	var pos = nd if nd is Node3D and nd.is_inside_tree() else null
	play("revive", pos, pid)


func _flush_chain() -> void:
	if _chain_pending.is_empty():
		return
	var lst := _chain_pending
	_chain_pending = []
	for p in lst:
		play_chain(p[0], p[1], p[2])


## Core: hicks_chain_multi(players: Array, hits) – KETTE x3/x4; freed-safe, beats hicks_chain.
func _on_chain_multi(players = [], _hits = 0) -> void:
	if not (players is Array) or (players as Array).size() < 3:
		return  # 2er chain: hicks_chain handles it
	var pids: Array = []
	var sum := Vector3.ZERO
	var cnt := 0
	for x in players:
		var nd := _live_node(x)
		if nd == null:
			continue
		var pid := _as_pid(nd)
		if pid >= 0:
			pids.append(pid)
		if nd is Node3D and nd.is_inside_tree():
			sum += nd.global_position
			cnt += 1
	if pids.is_empty() and cnt == 0:
		return  # all freed / garbage: nothing to place it on
	# drop the same-frame hicks_chain of this group (its pids are a subset)
	_chain_pending = _chain_pending.filter(func(p): return not (p[1] as Array).all(func(q): return q in pids))
	_chain_multi_ms = Time.get_ticks_msec()
	play_chain(clampi((players as Array).size(), 3, 4), pids, sum / cnt if cnt > 0 else null)


## Valid (not freed) Node or null – safe for previously freed instances.
func _live_node(x) -> Node:
	if typeof(x) != TYPE_OBJECT or not is_instance_valid(x):
		return null
	return x as Node


## ---- tutorial hint blip: automatic for hint banners/overlays ----------------------------------------
## tutorial_hint plays when a hint overlay enters the tree: CanvasLayer/Control named InputHint* (inputs.gd
## _show_hint banners), *TutorialOverlay* / *TutorialHint* / *HintOverlay*, or any node in group
## "tutorial_hint"; overlays with a signal hint_shown / tutorial_hint / hint get it connected. The
## Tutorial step node (tutorial.gd) keeps its own tutorial_prompt. Manual: Sfx.play("tutorial_hint").
const HINT_NAMES := ["InputHint", "TutorialOverlay", "TutorialHint", "HintOverlay"]
const HINT_SIGNALS := ["hint_shown", "tutorial_hint", "hint"]
const HINT_REPEAT_WINDOW := 20.0      # s: hints closer than this count as repeats
const HINT_REPEAT_DB := 1.5           # each repeat this much softer ...
const HINT_REPEAT_MAX_DB := 4.5       # ... down to this
var _hint_last := -100.0
var _hint_rep := 0
var _hint_vi := 0


## ---- group cache (perf): per-frame scans used get_nodes_in_group every frame. Cached per group, refreshed
## when a node of that group enters/leaves the tree (node_added immediately + deferred after _ready, which is
## where add_to_group happens; node_removed) and at the latest every GRP_TTL_FRAMES frames (add/remove_from_group at
## runtime, e.g. players on down/revive). Callers keep is_instance_valid + is_in_group checks while iterating.
const GRP_TTL_FRAMES := 15   # ~0.25 s at 60 fps (frame-based: no clock read per call)
var _grp_c := {}          # group -> Array (do not mutate)
var _grp_dirty := {}      # group -> true
var _grp_fr := {}         # group -> process frame of the last refresh
var _grp_hooked := false


func _grp(g: String) -> Array:
	if not is_inside_tree():
		return []
	if not _grp_hooked:
		_grp_hooked = true
		if not get_tree().node_removed.is_connected(_grp_on_removed):
			get_tree().node_removed.connect(_grp_on_removed)
	var f := Engine.get_process_frames()
	if not _grp_dirty.has(g) and f - int(_grp_fr.get(g, -100000)) < GRP_TTL_FRAMES:
		return _grp_c[g]
	_grp_c[g] = get_tree().get_nodes_in_group(g)
	_grp_fr[g] = f
	_grp_dirty.erase(g)
	return _grp_c[g]


## Live game node: weak ref first, else the cached "game" group.
func _game_node():
	var g = _game_ref.get_ref() if _game_ref else null
	if g != null and is_instance_valid(g) and g.is_inside_tree():
		return g
	for n in _grp("game"):
		if is_instance_valid(n) and n.is_in_group("game"):
			return n
	return null


func _grp_mark(n) -> void:
	if not is_instance_valid(n):
		return
	for g in _grp_c:
		if n.is_in_group(g):
			_grp_dirty[g] = true


func _grp_on_removed(n) -> void:
	_grp_mark(n)


func _on_node_added(n) -> void:
	if not is_instance_valid(n):
		return
	if not _grp_c.is_empty():
		_grp_mark(n)
		if n is CharacterBody3D or n.get_parent() == get_tree().root:
			_grp_mark.call_deferred(n)
	if n is Node3D and not (n is CollisionObject3D) and not (n is VisualInstance3D):
		var sc = n.get_script()
		if sc is Script and (sc as Script).resource_path.ends_with("/pickup.gd"):
			_drop_spawned.call_deferred(n)
		return
	if not (n is CanvasLayer or n is Control):
		return
	if n.get_script() == null and not n.is_in_group("tutorial_hint") and not _hint_named(n) and not _is_hint_banner(n):
		return
	_hint_check.call_deferred(n)


func _drop_spawned(n) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or not n.is_in_group("pickups"):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var cs := get_tree().current_scene
	var sid := cs.get_instance_id() if cs else 0
	if sid != _scene_id:
		_scene_id = sid
		_scene_t0 = now
	if now - _scene_t0 < DROP_GRACE:
		return
	while not _drop_times.is_empty() and now - float(_drop_times[0]) > 1.0:
		_drop_times.pop_front()
	if _drop_times.size() >= DROP_RAIN_N:
		return
	_drop_times.append(now)
	var k := str(n.get("kind")).to_lower()
	_drop_type = 0 if (k == "chili" or k == "chilli") else (1 if (k == "water" or k == "wasser") else 2)
	play("drop_ping", (n as Node3D).global_position + Vector3.UP * 0.3)
	_drop_type = -1


func _update_heart(delta: float) -> void:
	_hb_acc += delta
	var now := Time.get_ticks_msec() / 1000.0
	var scan := _hb_acc >= 0.1
	if scan:
		_hb_acc = 0.0
	if not scan and _hb.is_empty():
		return
	var g = _game_node()
	var stop_all_hb: bool = g == null or g.get("over") == true or get_tree().paused
	var hurt := 0
	var beats := []
	for p in _grp("players"):
		if not is_instance_valid(p) or not (p is Node3D) or not p.is_in_group("players"):
			continue
		var pv = p.get("pid")
		if not pv is int:
			continue
		var hp = p.get("hp")
		var mh = p.get("max_hp")
		var x := 1.0
		if (hp is float or hp is int) and (mh is float or mh is int) and float(mh) > 0.0:
			x = float(hp) / float(mh)
		var st: Dictionary = _hb.get(pv, {})
		var ok: bool = not stop_all_hb and p.get("alive") != false and not p.is_in_group("downed") and x > 0.0
		var on: bool = bool(st.get("on", false))
		if ok and (x < HB_ON or (on and x < HB_OFF)):
			if not on:
				st = {"on": true, "next": now + 0.15, "n": 0}
				_hb[pv] = st
			hurt += 1
			if now >= float(st["next"]):
				var k := clampf(x / HB_ON, 0.0, 1.0)
				st["next"] = now + lerpf(HB_FAST, HB_SLOW, k)
				st["n"] = int(st["n"]) + 1
				beats.append([p, int(st["n"])])
		elif on:
			_hb.erase(pv)   # heal / down / death / game over: no more beats (the running one is 0.3 s)
	for pv in _hb.keys():
		if not _is_pid_present(pv):
			_hb.erase(pv)
	if beats.is_empty():
		return
	var share := -HB_SHARE_DB * log(maxf(hurt, 1)) / log(2.0)
	var danger := HB_DANGER_DB if _mheat_on else 0.0
	for b in beats:
		var fade := -6.0 * (1.0 - clampf(float(b[1] - 1) / HB_FADE_BEATS, 0.0, 1.0))
		_hb_db = share + danger + fade
		play("heartbeat", b[0])
	_hb_db = 0.0


func _is_pid_present(pv) -> bool:
	for p in _grp("players"):
		if is_instance_valid(p) and p.get("pid") == pv:
			return true
	return false


func _hint_named(n) -> bool:
	if not (is_instance_valid(n) and n is Node):
		return false
	var nm := String(n.name)
	for h in HINT_NAMES:
		if nm.begins_with(h) or nm.contains(h):
			return true
	return false


## inputs.gd _show_hint banner: plain CanvasLayer (layer 50) with a Label child; its name falls back to
## "@CanvasLayer@N" when an older "InputHint" is still fading out.
func _is_hint_banner(n) -> bool:
	if not (is_instance_valid(n) and n is Node):
		return false
	return n is CanvasLayer and n.get_script() == null and (n as CanvasLayer).layer == 50 \
		and n.get_child_count() > 0 and n.get_child(0) is Label


func _hint_check(n) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	for sig in HINT_SIGNALS:
		if n.has_signal(sig):
			var cb := Callable(self, "_on_hint_signal")
			if not n.is_connected(sig, cb):
				n.connect(sig, cb)
			return   # signal-driven overlay: blip on the signal, not on creation
	if n.is_in_group("tutorial_hint") or _hint_named(n) or _is_hint_banner(n):
		play("tutorial_hint")


func _on_hint_signal(_a = null, _b = null, _c = null) -> void:
	play("tutorial_hint")


## ---- tutorial (watches scripts/input/tutorial.gd, no hook needed) -----------------
func _update_tutorial() -> void:
	if _tut_ref == null:
		return
	var tut = _tut_ref.get_ref()
	if tut == null or not is_instance_valid(tut):
		_tut_ref = null
		return
	var stp := int(tut.get("step"))
	var n_steps: int = (tut.get("STEPS") as Array).size() if tut.get("STEPS") is Array else 99
	if stp != _tut_step:
		_tut_step = stp
		_tut_done = false
		var inp := get_node_or_null("/root/Inputs")
		if stp < n_steps and (inp == null or inp.get("tutorial_enabled") != false):
			play("tutorial_prompt")
	var da = tut.get("_done_at")
	if not _tut_done and da is float and da > 0.0:
		_tut_done = true
		play("tutorial_done")


func _player_node(pid: int):
	if is_inside_tree():
		for n in _grp("players"):
			if is_instance_valid(n) and n is Node3D and n.is_in_group("players") and "pid" in n and _as_pid(n.get("pid")) == pid:
				return n
	return null


func _on_pickup(pid_in = -1, kind = "") -> void:
	var pid := _as_pid(pid_in)
	var k := str(kind).to_lower()
	var node = _player_node(pid)
	if k in PICKLE_KINDS:
		play("pickle_pickup", node, pid)
		set_hicks_mode(pid, "pickle", PICKLE_TIME)
	elif k == "water" or k == "wasser":
		_water_until[pid] = Time.get_ticks_msec() / 1000.0 + WATER_HOLD
		play("water_pickup", node, pid)   # collecting != drinking: own cool glass bloop (drink_water plays "water")
	elif k == "chili" or k == "chilli":
		play("chili_pickup", node, pid)   # collecting != eating: crunch + fiery pluck run (eat_chili plays "chili")
	elif _bank.has(k + "_pickup"):
		play(k + "_pickup", node, pid)
	else:
		play("pickup", node, pid)


func _on_sour(pid_in = -1, on_in = false) -> void:
	var pid := _as_pid(pid_in)
	if pid < 0:
		return
	var on: bool = bool(on_in) if (on_in is bool or on_in is int or on_in is float) else false
	if on:
		if hicks_mode(pid) != "pickle":
			set_hicks_mode(pid, "pickle", PICKLE_TIME)
	else:
		set_hicks_mode(pid, "")


## Inputs.emote(pid) -> player emote taunt (positional at the player node if found).
func _connect_inputs() -> void:
	var inp := get_node_or_null("/root/Inputs")
	if inp and inp.has_signal("emote") and not inp.is_connected("emote", _on_emote):
		inp.connect("emote", _on_emote)


func _on_emote(pid_in = -1) -> void:
	var pid := _as_pid(pid_in)
	if pid < 0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_emote_t.get(pid, -10.0)) < EMOTE_THROTTLE:
		return
	_emote_t[pid] = now
	var node = null
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("players"):
			if n is Node3D and "pid" in n and _as_pid(n.get("pid")) == pid:
				node = n
				break
	play("emote", node, pid)


## Change a running loop's level (linear 0..1+) and optionally its pitch.
func loop_set(handle: int, volume_linear: float, pitch: float = -1.0) -> void:
	for L in _loops:
		if L.h == handle and not L.out:
			L.vol = maxf(volume_linear, 0.0)
			if pitch > 0.0:
				L.pitch = pitch


## Frost on a player: call while the cold acts (amount 0..1); held FROST_HOLD s, then decays.
func set_frost(pid: int, amount: float, node = null) -> void:
	var f: Dictionary = _frost.get(pid, {"lvl": 0.0, "t": 0.0, "on": false, "h": -1})
	f.lvl = maxf(float(f.lvl), clampf(amount, 0.0, 1.0))
	f.t = Time.get_ticks_msec() / 1000.0
	_frost[pid] = f
	if node is Node3D and is_instance_valid(node):
		_player_nodes[pid] = weakref(node)


func frost_level(pid: int) -> float:
	return float(_frost.get(pid, {}).get("lvl", 0.0))


func _update_frost(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for pid in _frost:
		var f: Dictionary = _frost[pid]
		if now - float(f.t) > FROST_HOLD:
			f.lvl = maxf(float(f.lvl) - FROST_DECAY * delta, 0.0)
		if not f.on and f.lvl >= FROST_ON and now >= float(f.get("retry", 0.0)):
			var target = null
			var v = _player_nodes.get(pid)
			if v is WeakRef:
				target = v.get_ref()
			elif v is Vector3:
				target = v
			f.h = loop_start("frost", target)
			f.on = f.h >= 0
		elif f.on and f.lvl < FROST_OFF:
			loop_stop(int(f.h))
			f.on = false
			f.h = -1
		if f.on:
			if loop_count("frost") == 0 or not _loops.any(func(L): return L.h == f.h and not L.out):
				f.on = false   # stolen (limit) or node gone -> don't fight for the slot every frame
				f.h = -1
				f.retry = now + 0.75
			else:
				loop_set(int(f.h), lerpf(0.5, 1.0, clampf((float(f.lvl) - FROST_ON) / (1.0 - FROST_ON), 0.0, 1.0)))


func loop_stop(what) -> void:
	for L in _loops.duplicate():
		if L.out:
			continue
		var hit := false
		if what is int:
			hit = L.h == what
		elif what is String or what is StringName:
			hit = L.key == ALIASES.get(String(what).to_lower(), String(what).to_lower())
		elif what is Object and L.node != null:
			hit = L.node.get_ref() == what
		if hit:
			_loop_release(L, false)


func loop_count(loop_name: String = "") -> int:
	var key: String = ALIASES.get(loop_name.to_lower(), loop_name.to_lower())
	return _loops.filter(func(L): return not L.out and (key == "" or L.key == key)).size()


func _on_loop_node_exit(h: int) -> void:
	loop_stop(h)


## The node of one or more loops leaves the tree: release all of them (freed-safe, by instance id).
func _on_loop_node_gone(id: int) -> void:
	for L in _loops.duplicate():
		if L.out or L.node == null:
			continue
		var n = L.node.get_ref()
		if n == null or not is_instance_valid(n) or n.get_instance_id() == id:
			_loop_release(L, false)


func _new_loop3() -> AudioStreamPlayer3D:
	var p3 := AudioStreamPlayer3D.new()
	p3.bus = _sfx_bus
	p3.attenuation_model = attenuation_model
	p3.unit_size = unit_size
	p3.max_distance = max_distance
	p3.panning_strength = panning_strength
	p3.max_db = max_db
	p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p3)
	return p3


func _new_loop2() -> AudioStreamPlayer:
	var p2 := AudioStreamPlayer.new()
	p2.bus = _sfx_bus
	add_child(p2)
	return p2


## fade out (or cut when `hard`), then return the player to the free list
func _loop_release(L: Dictionary, hard: bool) -> void:
	L.out = true
	_loops_dirty = true
	if hard:
		L.g = 0.0
		_loop_finish(L)


func _loop_finish(L: Dictionary) -> void:
	if L.p3:
		L.p3.stop()
		L.p3.stream = null
		_loop_free3.append(L.p3)
	if L.p2:
		L.p2.stop()
		L.p2.stream = null
		_loop_free2.append(L.p2)
	_loops.erase(L)


func _update_loops(delta: float) -> void:
	if _loops.is_empty():
		_loop_acc = 0.0
		return
	_loop_acc += delta
	if _loop_acc < SLOW_TICK and not _loops_dirty:
		return
	delta = _loop_acc
	_loop_acc = 0.0
	_loops_dirty = false
	var now := Time.get_ticks_msec() / 1000.0
	var counts := {}
	for L in _loops:
		if not L.out:
			counts[L.key] = int(counts.get(L.key, 0)) + 1
	for L in _loops.duplicate():
		var node: Node3D = null
		if L.node != null:
			var n = L.node.get_ref()
			if n is Node3D and is_instance_valid(n) and n.is_inside_tree():
				node = n
			elif not L.out:
				_loop_release(L, false)
		if not L.out and L.until > 0.0 and now >= L.until:
			_loop_release(L, false)
		if L.out:
			L.g -= delta / LOOP_FADE_OUT
			if L.g <= 0.0:
				_loop_finish(L)
				continue
		else:
			L.g = minf(L.g + delta / LOOP_FADE_IN, 1.0)
		var pl: Node = L.p3 if L.p3 else L.p2
		var sk: String = L.get("sk", LOOPS[L.key].get("stream", L.key))
		if not _music.has(sk):
			continue
		if pl.stream != _music[sk]:
			pl.stream = _music[sk]
		if L.p3:
			if node:
				L.p3.global_position = node.global_position + Vector3.UP * 0.8
			elif L.pos != null:
				L.p3.global_position = L.pos
		var cfg: Dictionary = LOOPS[L.key]
		var cat := get_category_volume(String(cfg.get("cat", "ambient")))
		var dens := LOOP_DENSITY_DB * log(maxf(int(counts.get(L.key, 1)), 1)) / log(2.0)
		var clash := 0.0
		if L.key == "frost" and node and "pid" in node and _oh.has(node.get("pid")) and _oh[node.get("pid")].sv > 0.05:
			clash = CLASH_DB
		pl.volume_db = float(cfg.get("db", 0.0)) + sfx_volume_db - dens + clash + linear_to_db(maxf(cat * L.g * float(L.vol), 0.0001))
		var rise := float(cfg.get("rise", 1.0))
		if rise != 1.0:   # pitch climbs over the loop's duration (or 3 s if open-ended)
			var span := (float(L.until) - float(L.t)) if L.until > 0.0 else 3.0
			L.pitch_now = float(L.pitch) * lerpf(1.0, rise, clampf((now - float(L.t)) / maxf(span, 0.1), 0.0, 1.0))
			pl.pitch_scale = L.pitch_now
		else:
			pl.pitch_scale = L.pitch
		if not pl.playing:
			pl.play(_rng.randf_range(0.0, maxf(pl.stream.get_length() - 0.05, 0.0)))


## Mix tier of a sound name (3 protect, 2 normal, 1 detail), cached.
func _tier(key: String) -> int:
	var c = _tier_cache.get(key)
	if c != null:
		return c
	var t := 2
	var cat: String = SfxGen.CATEGORY.get(key, "impact")
	if key in TIER_DETAIL:
		t = 1
	elif key in TIER_FEEDBACK or _is_priority(key) or cat == "jingle" or cat == "ui":
		t = 3
	else:
		for suf in TIER_TELL_SUFFIX:
			if key.ends_with(suf):
				t = 3
		if t == 2 and cat == "ambient":
			t = 1
	_tier_cache[key] = t
	return t


func _is_priority(key: String) -> bool:
	if _prio_set.is_empty():
		for k in PRIORITY:
			_prio_set[k] = true
	return _prio_set.has(key) or key.begins_with("ui_")


## Music ducking from SFX density: peak follower on the SFX bus + active voice count.
func _update_dyn_duck(delta: float) -> void:
	_dd_acc += delta
	if _dd_acc < SLOW_TICK:
		return
	delta = _dd_acc
	_dd_acc = 0.0
	var target := 0.0
	var sb := AudioServer.get_bus_index(_sfx_bus)
	if sb != -1 and _sfx_bus != &"Master":
		var pk := maxf(AudioServer.get_bus_peak_volume_left_db(sb, 0), AudioServer.get_bus_peak_volume_right_db(sb, 0))
		var lin := db_to_linear(pk) if pk > -150.0 else 0.0
		# envelope follower (attack/release)
		var tc := DYN_DUCK_ATTACK if lin > _sfx_env else DYN_DUCK_RELEASE
		_sfx_env += (lin - _sfx_env) * clampf(delta / tc, 0.0, 1.0)
		var env_db := linear_to_db(maxf(_sfx_env, 0.000001))
		target = -DYN_DUCK_MAX_DB * clampf((env_db - DYN_DUCK_START_DB) / (DYN_DUCK_FULL_DB - DYN_DUCK_START_DB), 0.0, 1.0)
	_active_map()
	var voices := _act_voices
	target = minf(target, -DYN_DUCK_MAX_DB * clampf((voices - 6) / 12.0, 0.0, 1.0))
	var tc2 := DYN_DUCK_ATTACK if target < _dyn_duck_db else DYN_DUCK_RELEASE
	_dyn_duck_db += (target - _dyn_duck_db) * clampf(delta / tc2, 0.0, 1.0)
	var cx := clampf(float(voices - 10) / 8.0, 0.0, 1.0)
	if _sfx_env > 0.0:
		cx = maxf(cx, clampf((linear_to_db(_sfx_env) - CHAOS_ENV_FROM_DB) / (CHAOS_ENV_FULL_DB - CHAOS_ENV_FROM_DB), 0.0, 1.0))
	_chaos_x += (cx - _chaos_x) * clampf(delta / (DYN_DUCK_ATTACK if cx > _chaos_x else DYN_DUCK_RELEASE), 0.0, 1.0)


## would _interval_ok pass? (no side effect)
func _interval_peek(key: String) -> bool:
	if not MIN_INTERVAL.has(key):
		return true
	return Time.get_ticks_msec() - int(_last_play.get(key, -100000)) >= int(MIN_INTERVAL[key] * 1000.0)


func _interval_ok(key: String) -> bool:
	if not MIN_INTERVAL.has(key):
		return true
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(key, -100000)) < int(MIN_INTERVAL[key] * 1000.0):
		return false
	_last_play[key] = now
	return true


func _rate_ok(key: String) -> bool:
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_frame_counts.clear()
	var c: int = _frame_counts.get(key, 0)
	if c >= (4 if key in ["mega_hicks", "emote", "sprint_start", "chain_zap"] else MAX_SAME_PER_FRAME):   # 4 players may MEGA/emote at once
		return false
	_frame_counts[key] = c + 1
	return true


func _count_active(key: String) -> int:
	return int(_active_map().get(key, 0))


## Active voices per sound name, rebuilt once per frame (play()/dyn duck share it; _acquire keeps it current).
func _active_map() -> Dictionary:
	var f := Engine.get_process_frames()
	if f != _act_frame:
		_act_frame = f
		_act.clear()
		_act_voices = 0
		for p in _pool:
			if p.playing:
				var k: String = p.get_meta("key", "")
				_act[k] = int(_act.get(k, 0)) + 1
				if not k.begins_with("ui_"):
					_act_voices += 1
		for p in _pool3d:
			if p.playing:
				var k: String = p.get_meta("key", "")
				_act[k] = int(_act.get(k, 0)) + 1
				_act_voices += 1
	return _act


## Pick a player: steal the oldest same-name voice when over its limit, else a free
## one, else the oldest voice overall.
func _acquire(pool: Array, key: String, active: int) -> Node:
	var limit: int = VOICE_LIMIT.get(key, VOICE_LIMIT_DEFAULT)
	var pick: Node = null
	_active_map()
	var budget_full := _act_voices >= GLOBAL_VOICE_LIMIT and not key.begins_with("ui_")
	if active < limit and not budget_full:   # common case: first free voice, no scan of the busy ones
		for p in pool:
			if not p.playing:
				pick = p
				break
	if pick == null:
		var kprio := _is_priority(key)
		var ktier := _tier(key)
		var victim: Node = null   # lowest tier, then oldest; never above our own tier
		var vt := 0
		var vtier := 99
		var oldest_same: Node = null
		var st := 0
		var free: Node = null
		for p in pool:
			if not p.playing:
				if free == null:
					free = p
				continue
			var t: int = p.get_meta("t", 0)
			if (oldest_same == null or t < st) and p.get_meta("key", "") == key:
				oldest_same = p
				st = t
			if bool(p.get_meta("prio", false)) and not kprio:
				continue
			var ptier: int = p.get_meta("tier", 2)
			if ptier > ktier:
				continue
			if ptier < vtier or (ptier == vtier and t < vt):
				victim = p
				vt = t
				vtier = ptier
		if active >= limit and oldest_same != null:
			pick = oldest_same
		elif budget_full:
			if victim != null and vtier < ktier:
				pick = victim
			elif ktier >= 3 and free != null:
				pick = free   # tier 3 may overrun the budget while the pool has room
			else:
				pick = victim if victim != null else oldest_same
		elif free != null:
			pick = free
		else:
			pick = victim   # pool exhausted: lowest tier / oldest, else drop
		if pick == null:
			return null
	_active_map()
	if pick.playing:
		var ok: String = pick.get_meta("key", "")
		_act[ok] = maxi(int(_act.get(ok, 0)) - 1, 0)
		_act_voices -= 1
		pick.stop()
	_act[key] = int(_act.get(key, 0)) + 1
	_act_voices += 1
	pick.set_meta("key", key)
	pick.set_meta("prio", _is_priority(key))
	pick.set_meta("tier", _tier(key))
	pick.set_meta("t", Time.get_ticks_usec())
	return pick
