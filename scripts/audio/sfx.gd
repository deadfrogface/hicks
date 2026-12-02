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
extends "res://scripts/audio/sfx_teile/sfx_4.gd"
## Aufgeteilt in 4 Teile unter res://scripts/audio/sfx_teile (Vererbungskette, Code nur verschoben).


