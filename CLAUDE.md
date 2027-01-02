# Mice by Moonlight (folder: Top-view DBD)

Top-down asymmetric chase game on the lines of Dead by Daylight: one cat (killer) hunts mice (survivors). Godot 4.7, GDScript, GL Compatibility, pixel art. The user writes Hungarian: answer in Hungarian. Code, comments and commit messages are English; README.md, TODO.md and docs/ are Hungarian.

## Rules
- No em dash characters anywhere, only the plain hyphen.
- Commit when a task is done and tested, and push it. The remote is the public repo github.com/FeherJano/Mice-by-Moonlight (`master`). A new exe (`tools/release.py`) only when the user says so. Its branches `old-cpp-prototype` and `FreshStart` are the old C++ game: never change them.
- `../Legacy/` is the old C++ prototype: leave it alone.
- Do not touch a running Godot editor or game you did not start.
- DBD is the model for mechanics and numbers (look a value up when unsure), but whole map layouts are our own, never copies of DBD maps (the shack and the big loops do follow DBD's tiles, by the user's drawings: `themes/maze_tiles.gd`). Jobs (repair, heal, gate, hook) take DBD's times x 0.7; what decides a chase (speeds, cooldowns, stun, pallet break, cat vault, bloodlust) keeps DBD's full times.

## Design decisions of the user
- Walls, fences and objects only at multiples of 45 degrees. Irregular terrain (rocks, ponds, bushes) is built of square pixel blocks. Wall ends fit exactly at corners.
- Each wall type has a thickness and texture that suits it. See-through solid walls (glass, picket fence) short and rare (the bars of the prison map: short, but many). No wall one can walk through but not see through at all: scraps show behind it, and nothing interactable leans on it.
- No gap too narrow to walk through. At least 4 free cells before stairs. Every vault is two cells wide, every pallet gap three.
- Interactable things have no outlines or icons: the sprite shows what it is and from which side it is used. They stand against walls and never melt into them or each other.
- Collision and sight follow the sprites. Shadows start behind an object, not on it.
- Few vaults, more pallets (played with friends: the cat had no chance): one vault on a floor of a building, seldom two, never more; two or three plain ways out, a pallet in one or two inner doorways (`NeighborhoodTheme._with_few_vaults()`, `_with_pallets()`, `_thin_vaults()`).
- Hills are 2 high with something on top (generator, hook or chest).

## Saving tokens
- The docs are long: grep them. `docs/jatekmenet.md` the rules of play, `felepites.md` every file, `fejlesztes.md` tests and scenarios, `palyak.md` maps, `grafika.md`, `botok.md`. Keep them true; README.md stays short.
- A new map or style: read `docs/palyakeszites.md` first (rules, order of work, where to hook it in, traps) and copy the way of the hospital. Best in a conversation of its own.
- Every call reads the whole conversation again: put several edits, the import, the tests and the pictures into one command.
- Read parts of the big files (`dev_scenario.gd`, `world_map.gd`, `map_canvas.gd`, `player.gd`), found with grep.
- While working run only the tests concerned; the whole suite once, before the commit, in the background.
- Pictures: one sheet a round, `python tools/map_shots.py OUT.png --map=4 "24,14;52,60"`; plans alone, without a window: `--plan=4:1,-26:1`.

## Tests
```
python tools/test.py kick locker --map test   # scenarios and unit tests by name; prints only failures
python tools/test.py unit                     # tests/ (half a minute)
python tools/test.py                          # everything (about half an hour; run it in the background)
```
After changing maps, map generators or sizes: `tight_gaps eight_directions wall_joints soft_walls stairs_room map_file outdoor`. After changing sight or fog: `sight soft_walls hill locker lookdown`. A new mechanic gets a scenario in `scripts/dev/dev_scenario.gd` and a line in `tools/test.py`.

Godot is `C:\Program Files\Godot\Godot.exe`. After adding a `class_name` script, sprite or sound: `Godot --headless --path . --import`. Pictures of the real game (a window, not headless):
```
Godot --path . -- --test=mouse --scenario=showcase --map=test --seed=1 --fog --zoom=2 --shot=OUT.png "--spots=41,31;38,31" --other=-7,-2
```
Spots are cells; the mouse stands 3 cells below a spot, the cat at `--other` from it. Files are OUT_1.png and so on. Maps: 0 Mouser's Dwelling, 1 Pawdonfield, 2 Coldwhisker Farm, 3 Gideon Mouse Plant, 4 Purry's Memorial Institute, 5 Mousewich Elementary School, 6 Pawkins National Laboratory, -1 random, -20 to -25 indoor, -30 to -35 outdoor styles, test, -10 and -11 the chase mode's. Speed: `--scenario=perf`, run alone and with the charger in; compare with the old version by running the two in turns.

## Release
`python tools/release.py` makes `../Game/` (exe, readme, licences: only what players need, put nothing else there) and `../MiceByMoonlight.zip`. This project is in `Source/`. Their readme is `release/README.txt` (Hungarian and English): keep it true when controls or joining change.

## Where things are
- `scripts/rules.gd`: every number and enum. Cell 16 px, character radius 0.4 cells.
- `scripts/game/match_rules.gd`: the server's rules for Space and E. `match_objects.gd`: state of generators, pallets, hooks, gates, and its RPCs.
- `scripts/player/player.gd`: movement, vaults, health, animation. `player_input.gd`: the owner's input.
- `scripts/game/fog_of_war.gd` (what is drawn), `sight.gd` (who sees whom), `object_highlights.gd` (above the fog), `pointers.gd` (what is pointed out to whom: an arrow off the screen, else an aura if unseen), `auras.gd` (mice seen through walls by mice; `Auras.shows()` also decides which positions the server sends), `sound_board.gd`.
- Whose eyes: what is shown goes by `Network.view_id()` (a mouse out of the match watches another, `spectator.gd`); input, prediction and "is it me" by `Network.local_character_id()`.
- What a key does here: `MatchRules._space_use()` and `_interact_use()`, the one check behind both the key and its hint (`scripts/ui/interaction_hints.gd`). A new interaction goes in there with a label; the `hints` scenario presses keys all over the map and compares.
- Items: numbers per quality in `rules.gd`, use in `MatchRules._items_in_use()`, lying around `ground_items.gd`, `toy_mice.gd`, `flashlights.gd` (the blinding) and `scripts/ui/dazzle_overlay.gd`. Item pictures: `tools/item_sprites.py`. Scenarios `items toy binoculars flashlight itemrow`.
- Tutorial: `scripts/game/tutorial.gd` runs the lessons of `tutorial_mouse.gd` and `tutorial_cat.gd` (one Dictionary each) on `maps/tutorial/`; `Network.tutorial`. When a mechanic or a key changes, change its lesson, and what the test player does in `tests/tutorial_test.gd` (`python tools/test.py tutorial_mouse tutorial_cat`).
- Cheats of a sandbox match: `scripts/game/cheats.gd` (asked for by RPC, done on the server), `scripts/ui/cheat_panel.gd`; ghosts are `PlayerCharacter.ghost`: whatever lets characters touch each other must leave them out. Scenario `cheats`.
- Infection Tag (a mode; until December 2026 the name of the whole game): `scripts/game/infection.gd` (time, squeaks, catches, end), `PlayerCharacter.turn_into_cat()`: a character's `role` may change in a match, so never keep it. Everyone is a mouse in its lobby, `setup["cat"]` says who begins. Test `infection`; a whole match of bots: `--fixed-fps 60 -- --training=infection --autostart=1 --quit-after=700`.
- Looks: `scripts/match/skins.gd`, pictures by `tools/skin_sprites.py`, blood of hurt mice by `tools/blood_sprites.py` (run both again after changing characters in `make_sprites.py` or `motion_sprites.py`). Keys: `scripts/autoload/key_binds.gd` (a new action gets a row in ACTIONS). Tooltips: `scripts/ui/tips.gd`. Rule book: `scripts/ui/rule_book.gd`: change its text when a mechanic changes. Test `menus`.
- Perks and the item brought into a Match: `scripts/match/perks.gd` (texts, lists), numbers `Rules.PERK_*`, chosen in `scripts/ui/loadout_picker.gd`, handed out by `game.gd::_loadout_of()`. Only one's own side sees them (`Network._send_players()`: never send `players` around any other way). Scenario `perks`, test `loadout`.
- Statistics: any deed reported to `MatchStats.add()` is counted (points only if in `Rules.SCORES`); kept by `scripts/match/player_stats.gd`, shown by `scripts/ui/stats_page.gd` (a row there for a new number), which no button opens for now (the user's wish).
- Falling off an upper floor: action "fall" (`Rules.FALL_TIME`), then "land"; the body is drawn above where it already is, the floor it left passes by (`LevelWindow._pass_by()`). Scenarios `plunge falls`.
- Being healed holds a mouse (`PlayerCharacter.be_healed()`), running breaks away. Scenario `heal`.
- Edge of the map: `scripts/map/map_edge.gd` (shader), seen into by `FogOfWar._into_edge()`. Scenarios `edge`, `daze` (`PlayerCharacter.sight`).
- Suburb: `themes/neighborhood_theme.gd` (streets, HOUSES, gardens, GYMS; the big loops and the shack: `maze_tiles.gd`), things by `tools/suburb_sprites.py`, placed with `MapGenerator.add_thing()`. Forest (layout -35): `themes/woodland_theme.gd` on top of it, things by `tools/nature_sprites.py`. Farm (layout -32): `themes/farm_theme.gd` on top of that (parcels, `_sow()` last of all), things, crops and wall looks by `tools/farm_sprites.py`. Ground `map_ground.gd`, `ground_cover.gd`, water `map_water.gd`. Test `outdoor` (many seeds). The three presets are fixed plans of these (`MapLayouts.LAYOUTS`, "plan"); what differs from match to match is placed after `place_by_match()`.
- Warehouse (layout -20, preset 3): `themes/warehouse_theme.gd` (two whole floors of blocks: KINDS, SETS, LOOPS; what is where in the preset: `themes/meat_plant.gd`), things by `tools/warehouse_sprites.py`. Roller doors `WallKind.ROLLER`, `MapGenerator.rollers`, opened by their generator in `match_objects.gd`; lamps wait for their generator in `map_life.gd` (`connect_mains()`), on every map. Scenario `rollers`, test `warehouse`.
- Hospital (layout -26, preset 4): `themes/hospital_theme.gd`, its rooms as plans in `themes/hospital_rooms.gd`, things and the walls around all maps (`sprites/edges/`, outdoors what lies beyond the edge: `edge_woods.gd`, `edge_street.gd`, `edge_farm.gd`, pictures `tools/edge_sprites.py`) by `tools/hospital_sprites.py`. Test `hospital`.
- School (layout -24, preset 5): `themes/school_theme.gd` (planned once as in the preset and put on the map through one Frame, so random ones are turned and mirrored), rooms, court and preset in `themes/school_rooms.gd`, things and the stairs of rubble by `tools/school_sprites.py`. Test `school`.
- Laboratory (layout -22, preset 6): `themes/laboratory_theme.gd` on the school's Frame and the hospital's grid (cut corners, two separate parts upstairs with gaps to drop from, a burnt half with ash), rooms and preset in `themes/laboratory_rooms.gd`, things by `tools/laboratory_sprites.py`. Test `laboratory`. All under the ground, no yard.
- What the lobby offers and "Any" picks: `MapGenerator.OUTDOOR_STYLES`, `INDOOR_STYLES`. The other styles (camp, fair, junkyard, garage, apartments) are only in the dev menu.
- Other outdoor styles (layouts -30 to -34; `outdoor_style` of the lobby): `themes/style_theme.gd` (STYLES, PLANS), pictures `tools/outdoor_sprites.py`; same wall kinds as everywhere. Every outdoor map keeps a part under a roof, every indoor map a yard (`IndoorTheme.YARDS`). No style is a preset yet (the user's wish). Scenario `styles`, tests `map_options map_styles`.
- What makes a place lively (fire, candles, sparks, shutters, snow): `scripts/game/map_life.gd`, tables per `MapGenerator.look()`; cosmetic like the ambience. What hangs from the ceiling (and signs) goes over the characters, faint: `Thing.is_overhead()`; anything new one can walk under does too. Scenario `overhead`.
- Indoor maps (layouts -20 to -25): `themes/indoor_theme.gd`, the whole map one building; it uses the ordinary wall kinds, only their pictures differ (`MapGenerator.building`, `SpriteBank.skinned()`, `tools/indoor_sprites.py`), floors in `MapGenerator.floors`. Scenario `indoor`, tests `map_styles tight_gaps`.
- Music plays all the time: `scripts/ui/menu_music.gd` outside a match, `match_music.gd` in it. The menu's piece is written in `tools/make_music.py`, the collapse's (as long as `Rules.COLLAPSE_TIME`, in step with the time left: run it again if that changes) and its toll in `tools/make_endgame.py`.
- Loading: `Network._goto()` and `scripts/ui/loading_screen.gd`. The main thread is busy while a map is built: call `LoadTick.tick()` in anything new that takes over 50 ms there.
- Animated actions: `scripts/player/action_motion.gd` (a table per action: poses, offsets, path, doors, sounds) and `scripts/game/object_motion.gd` (doors, lids, pallets, gate parts, drawn from the actions' progress on every machine). A new timed action gets a row there, not a progress ring. Scenario `motions` checks them; with `--shot=OUT.png --only=PART,..` in a window it films them.
- The little things that live on the map: `scripts/game/ambience.gd` (what lives where, wind, sounds) and `critter.gd` (behaviour and drawing). Purely cosmetic and local: no bodies, no RPC, nothing for the rules or the bots, and they may only react to characters this peer sees. Scenario `ambience`.
- The basement is one plan, turned with the stairs that lead down: `scripts/map/basement.gd` (the user's drawing).
- `scripts/map/`: `map_generator.gd` (seed to grid), `map_canvas.gd`, `themes/`, `world_map.gd` (drawing, collision, sight bodies), `map_pieces.gd`, `map_hill.gd`, `soft_walls.gd`. Editable map scenes in `maps/`. What draws tufts or bushes needs `SoftWalls.material()` on its node (they sway).
- `scripts/ai/`: bots and path finding. What a bot wants to do goes through `eight_ways.gd`: only the eight directions of the keys (scenario `eightways`). Difficulty: `bot_skill.gd` (cheater: cats only); what the cat spends its time on `cat_plan.gd`, tricks and what it learns about each player `trick_book.gd`, how mice help each other `mouse_help.gd`, the state of the match `match_sense.gd` (scenario `tactics`); numbers found by `tools/tune_bots.py` in `bot_tuning.gd`; what they make of perks and items: `bot_habits.gd` (a new perk or item gets a row and a Habit there, with numbers from `Rules`; scenario `habits`); chase planning: `chase_map.gd`, `chase_reader.gd`. After changing how bots chase or flee, measure with `python tools/bot_match.py` (whole matches, at least 24 a pair) and `python tools/duel.py` (a pair needs 30+ chases, 2-3 s is noise). `scripts/ui/`: `match_hud.gd`, `match_end.gd` (result and scores), dev menu, skill checks. Scores: `scripts/game/match_stats.gd`.
- `scripts/autoload/network.gd`: connection and lobby (`lan_finder.gd`: joining by the short code, `online_finder.gd`: by a `MICE-` code over the internet, with `router_scout.gd` and `udp_bridge.gd` for strict routers, test `online`). Server authoritative (ENet), clients predict their own movement: rules run on the server only, state goes out by RPC.
- `scripts/match/match_setup.gd`: what the lobby can set (mode, map options, sandbox) and the line-up rules. Bots of the lobby are entries of `Network.players`; send things for a character to `home_peer()`, never to its `peer_id`. `tests/lobby_test.gd` walks from the menu through a match and back.
- Names: cat and mouse everywhere (not killer, survivor). Nodes of map scenes are named after what they are and where: `InteriorWallNorth`, `PondSouthEast`.
- `tools/make_sprites.py`, `hook_sprites.py`, `motion_sprites.py` (moving parts and their poses), `ambient_sprites.py` (critters), `make_sounds.py`, `make_ui.py`: the art and sounds are generated; edit these, not the files they write. Recorded sounds and music: `import_sounds.py`, sources in `assets/sounds/CREDITS.md` (CC0 only).

## Speed
- Nothing slow in a frame of its own: a `print` can take 15 ms on Windows (use `Network.log_line()`), so can a first `load()` (load with the map: `SpriteBank.warm_up()`).
- Heavy bot plans ask `ChaseMap.my_turn()` first; work for later goes to `WorkerThreadPool` with copies of what it needs, and is waited for before the map goes.
- What is off the screen or unchanged is not drawn or computed again. `draw_circle()` and `draw_colored_polygon()` are dear: a texture or `draw_primitive()` for what is drawn every frame.

## GDScript traps
- `:=` cannot infer from an untyped Variant: give the type.
- A multi-line boolean inside a lambda needs `\`.
- A `--script` test cannot use classes that need autoloads; make it a scene (.tscn).
- Some files have CRLF line endings: keep them.

Next things to do are in TODO.md, one point per conversation.
