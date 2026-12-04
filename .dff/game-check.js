'use strict';
// Spiel-Check nach dem Playbook „Fixing AI Slop in Games“ (Godot 4 & Claude): prüft ein Spiel-Repo automatisch.
// Aufruf: node .dff/game-check.js (im Spiel-Repo) bzw. node server/game-check.js (in DFF Studios) <repo-ordner> [--write]   (--write legt .dff/game-check.json im Repo an)
// Ergebnis: { version, at, engine, auto: [{ id, label, state: ok|warn|bad|na, detail }], score }
// Die Punkte, die nur ein Mensch beurteilen kann (Fremd-Test, Playtest, Juice-Pass …), hakt man in DFF Studios ab (MANUAL).
const fs = require('fs');
const path = require('path');

const VERSION = 1;
const SKIP = new Set(['.git', '.dff', '.claude', '.godot', 'node_modules', 'dist', 'build', 'android', 'ios', '.gradle', 'addons', 'vendor', 'www', 'export']);

// Menschliche Prüfpunkte aus Launch-Checkliste und Guardrails (gleich für alle Spiele)
const MANUAL = [
  ['hook', 'Ein-Satz-Hook: Ein Fremder versteht das Spiel in einem Satz, die Demo macht Lust auf eine zweite Runde'],
  ['playtest', 'Echte Playtests mit anderen Menschen, Werte und Tempo danach von Hand getunt'],
  ['juice', 'Spielgefühl selbst am laufenden Build geprüft (Hitstop, Screen-Shake, Input-Puffer, Coyote Time, Tonhöhen-Variation)'],
  ['art', 'Alle sichtbaren Grafiken menschlich gemacht oder stark nachbearbeitet, ein durchgehender Stil (Menü, UI, Spielwelt)'],
  ['voices', 'Keine KI-Stimmen; Hauptthema der Musik von Hand komponiert oder bewusst nachbearbeitet'],
  ['texts', 'Store-Text, Tooltips und Dialoge selbst geschrieben oder streng redigiert – keine Claude-Prosa'],
  ['label', 'Steam-KI-Angabe stimmt (seit 16.01.2026: nur, was Spieler sehen, hören oder lesen)'],
  ['anchors', 'Mindestens zwei sichtbare eigene Handschriften (eigener Shader, handanimierte Figuren, eigenes UI-Audio) und kurze Devlogs dazu'],
  ['wishlist', 'Wishlists früh sammeln (Itch.io, Clips, Steam-Demo); kein Early Access vor dem Next Fest'],
  ['loc', 'Lokalisierung (7–13 Sprachen) – Haupt-UI von Muttersprachlern geprüft'],
  ['patch', 'Die ersten 14 Tage nach dem Launch für tägliche Patches freigehalten']
].map(([id, label]) => ({ id, label }));

// Godot-3-APIs, die in Godot 4 nicht mehr existieren (typische LLM-Halluzinationen)
const GODOT3 = [
  [/\bKinematicBody(2D)?\b/, 'KinematicBody → CharacterBody'], [/\bSpatial\b(?!\w)/, 'Spatial → Node3D'], [/\byield\s*\(/, 'yield → await'],
  [/^\s*onready\s+var\b/m, 'onready → @onready'], [/^\s*export(\s*\(.*\))?\s+var\b/m, 'export → @export'], [/\bsetget\b/, 'setget → set/get'],
  [/\.connect\(\s*"[^"]+"\s*,\s*self\s*,/, 'connect("x", self, "y") → x.connect(y)'], [/\bPoolStringArray|PoolVector2Array|PoolIntArray\b/, 'Pool*Array → Packed*Array'],
  [/\bfuncref\(/, 'funcref → Callable'], [/\bVisualServer\b/, 'VisualServer → RenderingServer'], [/\bget_tree\(\)\.change_scene\(/, 'change_scene → change_scene_to_file'],
  [/\brand_range\(/, 'rand_range → randf_range'], [/\bOS\.get_ticks_msec\b/, 'OS.get_ticks_msec → Time.get_ticks_msec'], [/\bTween\.new\(\)/, 'Tween.new() → create_tween()']
];
// Typische LLM-Floskeln in Spielertexten (deutsch und englisch)
const SLOP = [
  /\bit'?s not just an? \w+/i, /\bnot just \w+[^.]{0,40}\bbut\b/i, /\bnicht nur [^.]{1,40},? sondern\b/i, /\bembark on\b/i, /\bunleash\b/i, /\bdelve\b/i, /\btapestry\b/i,
  /\btestament to\b/i, /\ba world where\b/i, /\bimmersive\b/i, /\bin a world\b/i, /\bjourney of a lifetime\b/i, /\badventure awaits\b/i,
  /\btauche ein\b/i, /\bein Abenteuer,? das\b/i, /\berwartet dich\b/i, /\bunvergesslich\w*\b/i, /\bepisch\w* Reise\b/i
];
const TEXT_EXT = /\.(gd|tscn|tres|json|csv|po|pot|md|txt|js|ts|html|cfg|yml|yaml)$/i;
const BIN_EXT = /\.(png|jpe?g|webp|psd|aseprite|wav|ogg|mp3|flac|glb|gltf|fbx|blend|ttf|otf|mp4|webm|zip)$/i;

function walk(dir, base = dir, out = []) {
  let list;
  try { list = fs.readdirSync(dir, { withFileTypes: true }); } catch { return out; }
  for (const e of list) {
    if (SKIP.has(e.name)) continue;
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, base, out);
    else if (e.isFile()) out.push({ rel: path.relative(base, p).replace(/\\/g, '/'), abs: p, size: fs.statSync(p).size });
  }
  return out;
}
const read = f => { try { return fs.readFileSync(f, 'utf8'); } catch { return ''; } };
const mb = n => (n / 1048576).toFixed(n > 10485760 ? 0 : 1) + ' MB';
const item = (id, label, state, detail) => ({ id, label, state, detail: detail || '' });

// Spielertexte: String-Literale aus Code/Szenen/Daten plus Store-Texte
function playerStrings(files) {
  const out = [];
  for (const f of files) {
    if (!TEXT_EXT.test(f.rel) || f.size > 400000 || /(^|\/)(CLAUDE|ARCHITECTURE|AGENTS)\.md$/i.test(f.rel) || /(^|\/)(test|tests|docs?|\.github|tools|scripts\/tools)\//i.test(f.rel)) continue;
    const t = read(f.abs);
    const store = /(^|\/)(store|steam|itch|press)\b/i.test(f.rel) || /README\.md$/i.test(f.rel);
    const parts = store ? [t] : (t.match(/"(?:[^"\\\n]|\\.){12,}"|'(?:[^'\\\n]|\\.){12,}'/g) || []).filter(s => /\s/.test(s) && /[a-zäöü]{3,}\s+[a-zäöü]{3,}/i.test(s));
    for (const s of parts) out.push({ file: f.rel, text: s });
  }
  return out;
}

function check(dir) {
  const files = walk(dir);
  const has = re => files.some(f => re.test(f.rel));
  const godot = has(/^project\.godot$/);
  const pj = godot ? read(path.join(dir, 'project.godot')) : read(path.join(dir, 'package.json'));
  const engine = godot ? 'Godot ' + ((/config\/features=PackedStringArray\("([\d.]+)"/.exec(pj) || [])[1] || '4') : (/capacitor/i.test(pj) ? 'Web/Capacitor' : 'Web');
  const code = files.filter(f => /\.(gd|cs|js|jsx|ts|tsx|mjs)$/i.test(f.rel) && !/\.min\.js$/.test(f.rel) && f.size < 600000 && !/(^|\/)(test|tests|__tests__)\//.test(f.rel));
  const src = code.map(f => ({ f, t: read(f.abs) }));
  const A = [];

  // 1. Engine-Version: lokal ist Godot 4.7 installiert, CI soll dieselbe nutzen
  if (godot) {
    const ci = files.filter(f => /^\.github\/workflows\//.test(f.rel)).map(f => read(f.abs)).join('\n');
    const ciV = (/godot-builds\/releases\/download\/([\d.]+)-stable/.exec(ci) || [])[1];
    const pv = (/config\/features=PackedStringArray\("([\d.]+)"/.exec(pj) || [])[1];
    A.push(item('engine', 'Godot-Version einheitlich (Projekt, CI, Editor 4.7)', pv && ciV && pv !== ciV ? 'bad' : pv && pv < '4.7' ? 'warn' : 'ok',
      'Projekt ' + (pv || '?') + (ciV ? ', CI ' + ciV : '') + ', Editor am Laptop 4.7.2'));
  }
  // 2. Godot-3-Reste
  if (godot) {
    const hits = [];
    for (const { f, t } of src) if (/\.gd$/.test(f.rel)) for (const [re, fix] of GODOT3) if (re.test(t)) hits.push(f.rel + ': ' + fix);
    A.push(item('godot3', 'Keine Godot-3-APIs', hits.length ? 'bad' : 'ok', hits.length ? hits.slice(0, 6).join('; ') + (hits.length > 6 ? ' …' : '') : 'nichts gefunden'));
  }
  // 3. Typisiertes GDScript
  if (godot) {
    let fn = 0, typed = 0, vars = 0, tv = 0;
    for (const { f, t } of src) if (/\.gd$/.test(f.rel)) {
      for (const m of t.matchAll(/^\s*(static\s+)?func\s+\w+\s*\(([^)]*)\)\s*(->)?/gm)) { fn++; if (m[3]) typed++; }
      for (const m of t.matchAll(/^\s*(?:@\w+(?:\([^)]*\))?\s+)*var\s+\w+\s*(:)?/gm)) { vars++; if (m[1]) tv++; }
    }
    const r = fn ? typed / fn : 1, rv = vars ? tv / vars : 1;
    A.push(item('typed', 'GDScript streng typisiert', r >= 0.9 && rv >= 0.8 ? 'ok' : r >= 0.6 ? 'warn' : 'bad', Math.round(r * 100) + ' % der Funktionen mit Rückgabetyp, ' + Math.round(rv * 100) + ' % der Variablen mit Typ'));
  }
  // 4. Automatische Tests (Testanzahl > 0 in CI)
  {
    const tests = files.filter(f => /(^|\/)(test|tests|spec)\/.*\.(gd|js|ts|mjs|py)$|\.(test|spec)\.(js|jsx|ts|tsx|mjs)$|^addons\/(gut|gdUnit4)\//i.test(f.rel));
    const fw = fs.existsSync(path.join(dir, 'addons', 'gut')) ? 'GUT' : fs.existsSync(path.join(dir, 'addons', 'gdUnit4')) ? 'GdUnit4' : '';
    const ci = files.filter(f => /^\.github\/workflows\//.test(f.rel)).map(f => read(f.abs)).join('\n');
    const ciTests = /(gut|gdunit|run_tests\.gd|npm (run )?test|node --test|pytest|vitest|jest)/i.test(ci);
    const smoke = /smoke|qa\.gd|--headless/i.test(ci + files.filter(f => /build\.sh$/.test(f.rel)).map(f => read(f.abs)).join('\n'));
    A.push(item('tests', 'Kernlogik mit automatischen Tests (in CI, Testanzahl > 0)', tests.length && ciTests ? 'ok' : tests.length || smoke ? 'warn' : 'bad',
      tests.length ? tests.length + ' Testdateien' + (fw ? ' (' + fw + ')' : '') + (ciTests ? ', laufen in CI – Anzahl im Log prüfen' : ', aber nicht in CI') : smoke ? 'nur Smoke-Test beim Build, keine Unit-Tests' : 'keine Tests gefunden'));
  }
  // 5. Versionskontrolle: .godot ignoriert, Binärdateien über Git LFS
  {
    const gi = read(path.join(dir, '.gitignore')), ga = read(path.join(dir, '.gitattributes'));
    const bin = files.filter(f => BIN_EXT.test(f.rel)), binSize = bin.reduce((s, f) => s + f.size, 0);
    const lfs = /filter=lfs/.test(ga);
    const bad = [];
    if (godot && !/^\/?\.godot\/?$/m.test(gi)) bad.push('.godot/ nicht in .gitignore');
    if (godot && /^\*\.import$/m.test(gi)) bad.push('*.import steht in .gitignore (Godot 4 braucht die .import-Dateien im Repo)');
    if (!lfs && binSize > 50 * 1048576) bad.push(bin.length + ' Binärdateien mit ' + mb(binSize) + ' ohne Git LFS');
    A.push(item('git', 'Git sauber: Import-Cache ignoriert, große Binärdateien über LFS', bad.length ? 'warn' : 'ok', bad.join('; ') || (lfs ? 'LFS aktiv' : 'Binärdateien ' + mb(binSize))));
  }
  // 6. Keine Schlüssel/Geheimnisse im Repo
  {
    const sec = files.filter(f => /(^|\/)(\.env(\..*)?|.*\.(jks|keystore|p12|pem|key)|keystore\.b64|.*credentials.*\.json|google-services\.json)$/i.test(f.rel) && !/\.example$/i.test(f.rel));
    A.push(item('secrets', 'Keine Signierschlüssel oder Zugangsdaten im Repo', sec.length ? 'bad' : 'ok', sec.length ? sec.map(f => f.rel).join(', ') + ' – als GitHub-Secret ablegen und aus der Historie entfernen' : 'nichts gefunden'));
  }
  // 7. Audio: OGG Vorbis statt WAV, keine TTS-Stimmen, Musik nicht nur generiert
  {
    const au = files.filter(f => /\.(wav|ogg|mp3|flac)$/i.test(f.rel));
    const wav = au.filter(f => /\.wav$/i.test(f.rel)), auSize = au.reduce((s, f) => s + f.size, 0);
    const music = au.filter(f => /music|musik|bgm|theme|track/i.test(f.rel));
    const tts = src.some(({ t }) => /\btts_speak\b|DisplayServer\.tts|elevenlabs|speechSynthesis|SpeechSynthesisUtterance|text-to-speech/i.test(t));
    const voice = au.filter(f => /voice|announce|ansage|vo_|dialog/i.test(f.rel));
    const genAudio = files.some(f => /(bake_audio|sfx_gen|synth|music_gen)\.(gd|js|py)$/i.test(f.rel)) || src.some(({ t }) => /createOscillator|new (webkit)?AudioContext/.test(t));
    const notes = [];
    if (!au.length && !genAudio) notes.push('keine Audiodateien');
    if (wav.length && wav.length > au.length / 2) notes.push(wav.length + ' von ' + au.length + ' Dateien als WAV (' + mb(auSize) + ') – Musik als OGG Vorbis spart Platz');
    if (tts) notes.push('Sprachausgabe per TTS im Code');
    if (voice.length) notes.push(voice.length + ' Ansage-/Stimmdateien – menschlich eingesprochen?');
    if (genAudio) notes.push('Musik und Klänge per Code erzeugt' + (music.length ? ' (' + music.length + ' Musikdateien)' : '') + ' – Hauptthema von Hand nachbearbeiten');
    A.push(item('audio', 'Audio: OGG, keine KI-Stimmen, eigenes Hauptthema', tts ? 'bad' : notes.length ? 'warn' : 'ok', notes.join('; ') || au.length + ' Dateien, ' + mb(auSize)));
  }
  // 8. LLM-Floskeln in Spieler- und Store-Texten
  {
    const hits = [];
    for (const s of playerStrings(files)) for (const re of SLOP) { const m = re.exec(s.text); if (m) { hits.push(s.file + ': „' + m[0] + '“'); break; } }
    const uniq = [...new Set(hits)];
    A.push(item('prose', 'Keine Claude-Prosa in Spieler- und Store-Texten', uniq.length > 3 ? 'bad' : uniq.length ? 'warn' : 'ok', uniq.length ? uniq.slice(0, 6).join('; ') + (uniq.length > 6 ? ' … (' + uniq.length + ')' : '') : 'keine typischen Floskeln gefunden'));
  }
  // 9. UI-Konsistenz: zentrales Theme
  {
    const themeFiles = files.filter(f => /\.tres$/i.test(f.rel) && /\[gd_resource type="Theme"/.test(read(f.abs).slice(0, 200)));
    const projTheme = godot && (/gui\/theme\/custom=/.test(pj) || /^\[gui\][^[]*^theme\/custom=/m.test(pj));
    const css = !godot && files.some(f => /(theme|tokens|variables)\.(css|scss|js)$/i.test(f.rel) || (/\.css$/.test(f.rel) && /:root\s*\{[^}]*--/.test(read(f.abs))));
    const codeTheme = godot && src.some(({ t }) => /Theme\.new\(\)/.test(t));
    A.push(item('theme', 'UI über ein zentrales Theme (einheitlich in Menü, HUD, Spiel)', projTheme || themeFiles.length || css ? 'ok' : codeTheme ? 'warn' : 'bad',
      projTheme ? 'Projekt-Theme gesetzt' : themeFiles.length ? themeFiles.length + ' Theme-Ressourcen, aber nicht als Projekt-Theme gesetzt' : css ? 'CSS-Variablen als Theme' : codeTheme ? 'Theme wird im Code gebaut – keine zentrale .tres-Ressource' : 'kein zentrales Theme gefunden'));
  }
  // 10. Gemeinsamer Post-Processing-Shader (Stil-Klammer)
  {
    const sh = files.filter(f => /\.(gdshader|shader|glsl|frag)$/i.test(f.rel));
    const post = sh.filter(f => /screen|post|grade|grading|dither|palette|crt|overlay/i.test(f.rel) || /hint_screen_texture|SCREEN_TEXTURE/.test(read(f.abs)));
    A.push(item('shader', 'Gemeinsamer Post-Processing-Shader bindet den Stil', post.length ? 'ok' : sh.length ? 'warn' : godot ? 'bad' : 'na',
      post.length ? post.map(f => path.basename(f.rel)).slice(0, 4).join(', ') : sh.length ? sh.length + ' Shader, aber kein Bildschirm-Shader' : 'keine Shader'));
  }
  // 11. Spielgefühl-Bausteine im Code (der eigentliche Juice-Pass bleibt Handarbeit)
  {
    const all = src.map(x => x.t).join('\n');
    const J = [['Hitstop', /hit_?stop|freeze_frame|time_scale\s*=\s*0\.|Engine\.time_scale/i], ['Screen-Shake', /shake/i], ['Input-Puffer', /input_?buffer|jump_buffer|buffer_time|buffered/i],
      ['Coyote Time', /coyote/i], ['Tonhöhen-Variation', /pitch_scale\s*=\s*(randf|.*rand)|playbackRate\s*=.*random|detune/i]];
    const found = J.filter(([, re]) => re.test(all)).map(([n]) => n), miss = J.filter(([n]) => !found.includes(n)).map(([n]) => n);
    A.push(item('juice', 'Spielgefühl-Bausteine vorhanden', found.length >= 4 ? 'ok' : found.length >= 2 ? 'warn' : 'bad', (found.length ? 'da: ' + found.join(', ') : 'nichts gefunden') + (miss.length ? ' · fehlt: ' + miss.join(', ') : '') + ' (Coyote Time nur bei Sprüngen nötig)'));
  }
  // 12. Telemetrie für Playtests
  {
    const tel = src.some(({ t }) => /telemetr|playtest_?log|\.csv\b.*(FileAccess|store_csv_line|writeFile)|store_csv_line/i.test(t));
    A.push(item('telemetry', 'Playtest-Telemetrie (Sitzungsdauer, Tode, Leerlauf als CSV)', tel ? 'ok' : 'warn', tel ? 'Logger gefunden' : 'kein Logger – für Tempo-Auswertung einbauen'));
  }
  // 13. Lokalisierung
  {
    const godotLoc = godot && /locale\/translations=/.test(pj);
    const trUse = src.filter(({ t }) => /\btr\(\s*["']|\bt\(\s*["'][\w.]+["']\)|i18n|i18next/.test(t)).length;
    const locFiles = files.filter(f => /\.(po|csv|translation)$/i.test(f.rel) && /(loc|lang|i18n|translation|locale)/i.test(f.rel) || /(^|\/)(locales?|i18n|lang)\/[\w-]+\.json$/i.test(f.rel));
    const langs = new Set(locFiles.map(f => (/([a-z]{2}(?:[_-][A-Z]{2})?)\.(po|json)$/.exec(f.rel) || [])[1]).filter(Boolean));
    // Wörterbücher im Code (z. B. EN_DICT neben deutschen Grundtexten)
    const dicts = new Set(src.flatMap(({ t }) => [...t.matchAll(/\b([A-Z]{2})_DICT\s*=/g)].map(m => m[1].toLowerCase())));
    if (dicts.size) { dicts.forEach(l => langs.add(l)); langs.add('basis'); }
    A.push(item('loc', 'Lokalisierung vorbereitet (Texte über Übersetzungsdateien)', godotLoc || langs.size >= 2 ? (langs.size >= 7 ? 'ok' : 'warn') : trUse ? 'warn' : 'bad',
      godotLoc || langs.size ? (langs.size ? langs.size + ' Sprachen' : 'Übersetzungen eingetragen') + (langs.size < 7 ? ' – Ziel 7–13' : '') : trUse ? 'tr() im Code, aber keine Übersetzungsdateien' : 'Texte fest im Code – noch keine Übersetzung möglich'));
  }
  // 14. Architektur-Doku und Claude-Leitplanken
  {
    const arch = has(/(^|\/)ARCHITECTURE\.md$/i);
    const cm = read(path.join(dir, 'CLAUDE.md'));
    const rails = /Spiel-Check|Playbook|Claude-Prosa|Godot-3/i.test(cm);
    A.push(item('rails', 'ARCHITECTURE.md und Claude-Leitplanken in CLAUDE.md', arch && rails ? 'ok' : arch || rails ? 'warn' : 'bad',
      [arch ? 'ARCHITECTURE.md da' : 'ARCHITECTURE.md fehlt', rails ? 'Leitplanken in CLAUDE.md' : 'Leitplanken fehlen in CLAUDE.md'].join(', ')));
  }
  // 15. Große Szenen/Skripte (Wartbarkeit)
  {
    const big = code.filter(f => f.size > 60000).sort((a, b) => b.size - a.size);
    A.push(item('size', 'Keine Riesendateien (wartbar für eigene Bugfixes)', big.length > 3 ? 'bad' : big.length ? 'warn' : 'ok',
      big.length ? big.slice(0, 5).map(f => f.rel + ' (' + Math.round(f.size / 1024) + ' KB)').join(', ') : 'alle Code-Dateien unter 60 KB'));
  }

  const pts = { ok: 2, warn: 1, bad: 0 }, rated = A.filter(x => x.state !== 'na');
  const score = rated.length ? Math.round(rated.reduce((s, x) => s + pts[x.state], 0) / (rated.length * 2) * 100) : 0;
  return { version: VERSION, at: new Date().toISOString(), engine, score, auto: A };
}

module.exports = { check, MANUAL, VERSION };

if (require.main === module) {
  const dir = process.argv[2];
  if (!dir) { console.error('Aufruf: node .dff/game-check.js <repo-ordner> [--write]'); process.exit(1); }
  const r = check(path.resolve(dir));
  const mark = { ok: '✔', warn: '!', bad: '✖', na: '–' };
  console.log(r.engine + ' · automatisch ' + r.score + ' %');
  for (const x of r.auto) console.log(' ' + mark[x.state] + ' ' + x.label + (x.detail ? '\n     ' + x.detail : ''));
  if (process.argv.includes('--write')) {
    fs.mkdirSync(path.join(dir, '.dff'), { recursive: true });
    fs.writeFileSync(path.join(dir, '.dff', 'game-check.json'), JSON.stringify(r, null, 2) + '\n');
    console.log('geschrieben: .dff/game-check.json');
  }
}
