# Bastion — Prioritised ElevenLabs sound manifest (Operation 002 #007)

**Status: prepared, not generated.** No paid service credits were spent. Every sound below has a
procedural default made by `tools/gen_audio.py` (in `assets/audio/`, `template_` prefix). This
manifest lists the sounds that would gain most from a recorded or generated replacement, in
priority order, with a prompt for each. Generating them needs the user's approval.

## How a replacement goes in

- No code change or rebuild is needed: drop the file into `custom/audio/<folder>/<name>.ogg` (or
  `.wav`). This works in the project and next to the exported game; see `assets/README.md`.
- **Format:**
  - mono or stereo, 44.1 kHz or 22.05 kHz, OGG Vorbis preferred;
  - peaks around −1 dBFS;
  - no silence at the start of one-shots.
- **Loops (`loops/`, `ambient/`):**
  - They must loop seamlessly; the game sets looping on load.
  - If the generator cannot produce a seamless loop, crossfade the ends (about 0.3 s) before
    use.
  - Several copies play at random offsets, so avoid a distinctive event that would be noticed
    repeating.
- **Level:** the mix sets relative levels (`GameAudio.LOOP_DB`, event volumes), so normalise
  replacements rather than pre-mixing them quieter.
- **Character:**
  - grounded, heavy, near-future military-industrial in an open desert;
  - no sci-fi lasers, cartoon or arcade effects, and no music stings;
  - a dry, outdoor sound with a little slap-back from rock walls.

## Priority 1: heard all the time

| # | File (`custom/audio/…`) | Type, length | Prompt |
| --- | --- | --- | --- |
| 1 | `loops/engine_tracked.ogg` | loop, 4–6 s | Heavy tracked armoured vehicle cruising on hard desert ground: low turbo-diesel rumble, steady engine note, rhythmic steel track links clanking and squeaking, recorded close, outdoors, no music |
| 2 | `sfx/cannon.ogg` | one-shot, 1.5–2 s | Single 105 mm tank gun shot in an open desert: sharp supersonic crack, deep chest thump, short rolling rumble and a faint echo off rock cliffs |
| 3 | `sfx/heavy_cannon.ogg` | one-shot, 2 s | 120 mm main battle tank cannon firing: violent muzzle blast, heavy low-frequency boom, brief metallic breech clank, desert echo |
| 4 | `sfx/explosion_small.ogg` | one-shot, 2 s | High-explosive shell impact on sand and rock: punchy blast, debris and grit raining down, short low rumble |
| 5 | `sfx/explosion_large.ogg` | one-shot, 3–4 s | Armoured vehicle destroyed: large explosion, secondary ammunition cook-off, metal debris clattering, long rolling rumble across a desert valley |
| 6 | `ambient/wind.ogg` | loop, 20–30 s | Open desert wind on a high plateau: steady airflow with slow gusts, fine sand hissing over rock, no birds, no voices, no music |
| 7 | `ui/ack.ogg` | one-shot, 0.3 s | Short military radio acknowledgement: squelch click, two quick clean tones, squelch tail; no voice |

## Priority 2: frequent, characterful

| # | File | Type, length | Prompt |
| --- | --- | --- | --- |
| 8 | `loops/engine_wheeled.ogg` | loop, 4 s | 8×8 wheeled armoured vehicle driving on gravel: mid-range diesel engine, tyre roar, light suspension creaks |
| 9 | `loops/rotor.ogg` | loop, 2–4 s | Heavy attack helicopter hovering nearby: deep rotor blade slap, turbine whine, outdoors |
| 10 | `loops/jet.ogg` | loop, 3–4 s | Military fighter jet passing at low altitude, sustained turbine roar (loopable middle section) |
| 11 | `sfx/howitzer.ogg` | one-shot, 3 s | 155 mm self-propelled howitzer firing: enormous low boom, pressure wave, long echo rolling off distant mesas |
| 12 | `sfx/mg.ogg` | one-shot, 0.6–1 s | Short burst (five rounds) of a vehicle-mounted heavy machine gun, outdoors, slight echo |
| 13 | `sfx/missile.ogg` | one-shot, 1.3 s | Surface-to-air missile launch: ignition pop, fierce rocket motor roar receding quickly |
| 14 | `loops/factory.ogg` | loop, 6–8 s | Heavy vehicle assembly plant: hydraulic press thumps, air tools, metal clanks, conveyor, electrical hum; no voices |
| 15 | `loops/welding.ogg` | loop, 3–4 s | Construction site arc welding and grinding: electric arc crackle and buzz in bursts, occasional grinder, outdoors |
| 16 | `loops/harvester.ogg` | loop, 4 s | Large mining excavator digging into ore: engine under load, steel bucket scraping rock, rocks tumbling |

## Priority 3: occasional or background

| # | File | Type, length | Prompt |
| --- | --- | --- | --- |
| 17 | `loops/refinery.ogg` | loop, 5 s | Ore processing plant: rock crusher grinding, conveyor belt rattle, low machinery hum |
| 18 | `loops/power_plant.ogg` | loop, 4 s | Gas turbine power station heard from outside: steady generator hum, turbine whine, steam hiss |
| 19 | `loops/mech_walk.ogg` | loop, 1.6 s (two steps) | Heavy bipedal combat walker: two ground-shaking footfalls, hydraulic hiss and servo whine; mechanical, not robotic voice |
| 20 | `loops/turboprop.ogg` | loop, 2 s | Light turboprop survey aircraft flying overhead, steady propeller buzz |
| 21 | `sfx/rocket.ogg` | one-shot, 0.8 s | Unguided artillery rocket launch whoosh |
| 22 | `sfx/flak.ogg` | one-shot, 0.9 s | Two rapid anti-aircraft autocannon shots with distant airbursts |
| 23 | `sfx/impact_metal.ogg` | one-shot, 0.7 s | Tank shell glancing off thick steel armour: hard metallic clang and ring |
| 24 | `ui/alert.ogg` | one-shot, 0.8 s | Military command-post warning: two-tone alarm over a radio channel, urgent but not shrill; no voice |
| 25 | `ui/research.ogg` | one-shot, 1.4 s | Engineering milestone complete: short bright four-note chime, clean, understated |
| 26 | `ui/unit_ready.ogg` | one-shot, 0.6 s | Vehicle leaving the factory: air-brake release hiss followed by a two-tone radio confirmation |
| 27 | `ui/built.ogg` | one-shot, 0.6 s | Structure complete: single heavy steel clank followed by a three-note confirmation tone |
| 28 | `ui/select.ogg` | one-shot, 0.2 s | Very short, quiet radio chirp when units are selected; must stay pleasant when repeated often |

The remaining interface sounds (`click`, `place`, `error`, `discovery`, `victory`, `defeat`) are
adequate as tones and are not listed.

## Not in scope for this manifest

- Music, voice lines and unit speech.
- Speech synthesis.
- Any sound that would need new game events.
