# Felépítés

Mi hol van a projektben, és hogyan beszélnek egymással a gépek egy meccsben.

Jó kiindulópont a `scripts/rules.gd` (a játék minden száma), a `scripts/game/match_rules.gd` (mit csinál a Space és az E a szerveren) és a `scripts/player/player.gd` (mozgás, vault, életállapot).

## Jelenetek (`scenes/`)

| Fájl | Mire való |
|---|---|
| `game.tscn` | pálya, karakterek, HUD, meccs vége panel |
| `lobby.tscn` | névsor botokkal, meccs beállításai, Ready, Start |
| `main_menu.tscn` | Play (Host, Join, Training), Settings, Exit, sarokban a dev eszközök |
| `map_editor.tscn` | a pályaszerkesztő |
| `player.tscn` | egy karakter (CharacterBody2D) két szinkronizálóval |
| `settings_menu.tscn` | megjelenítési mód, ablakméret, skála; Controls: billentyűk |

## Közös (`scripts/`)

| Fájl | Mire való |
|---|---|
| `rules.gd` | konstansok és enumok (Rules.Role, Rules.Health, Rules.Posture) |

## Mindig betöltött szolgáltatások (`scripts/autoload/`)

| Fájl | Mire való |
|---|---|
| `key_binds.gd` | melyik gomb mit csinál, átállítás, alapértékek |
| `lan_finder.gd` | lobby keresése kóddal a helyi hálózaton |
| `online_finder.gd` | csatlakozás kóddal az interneten, egy noray szerver segítségével |
| `router_scout.gd` | milyen router mögött vagyunk: szigorú-e (STUN), nyit-e portot (UPnP) |
| `udp_bridge.gd` | a host játékába enged olyanokat, akik nem a játék saját socketjén jönnek be |
| `network.gd` | kapcsolat, lobby állapot, meccs és dev teszt indítás (autoload: Network) |
| `settings.gd` | ablak mód, méret, skála, név mentése (autoload: Settings) |

## A meccs beállításai (`scripts/match/`)

| Fájl | Mire való |
|---|---|
| `match_setup.gd` | a lobbyban állítható dolgok és a felállás szabályai |
| `perks.gd` | a perkek és a meccsre vitt tárgy |
| `player_stats.gd` | a játékos statisztikája, fájlban |
| `skins.gd` | a választható kinézetek |

## A meccs (`scripts/game/`)

| Fájl | Mire való |
|---|---|
| `ambience.gd` | a pálya apró élővilága (madarak, békák, levelek, szél): csak látvány és halk hang |
| `auras.gd` | ami a falon át izzik: társak (kampón, földön) és a jelzett dolgok |
| `pointers.gd` | kinek mi van jelezve (generátor, kapu, kampó, térkép): nyíl vagy aura |
| `cheats.gd` | a sandbox cheatek a szerveren |
| `map_life.gd` | a helyek hangulata: tűz, gyertya, lámpás, szikra, spaletta, égősor, hóesés, kamera, gőz; a generátorhoz kötött lámpák a javításáig pislákolnak; csak látvány és halk hang |
| `critter.gd` | egy-egy ilyen apróság viselkedése és rajza |
| `flashlights.gd` | a zseblámpák fénye és a macska elvakítása |
| `fog_of_war.gd` | köd és látóvonal a saját karakter szemszögéből |
| `game.gd` | spawnolás, ütések, győzelmi feltétel |
| `generator_lights.gd` | a kész generátor környékének lámpái |
| `hatch_glow.gd` | a hatch fénye: nyitva hideg fény, zárva villogó piros lámpák |
| `ground_items.gd` | a földön lévő tárgyak |
| `infection.gd` | az Infection Tag mód: idő, cincogás, átváltozás, befejezés |
| `level_window.gd` | az emelet alatti földszint élő képe, és esés közben az elhagyott emelet elhaladó képe |
| `match_music.gd` | zene meccs közben: nyugodt, üldözéskor feszült, az endgame collapse alatt ketyegő, a hátralévő idővel együtt haladva |
| `match_objects.gd` | raklapok, generátorok, kampók, kijárati kapuk állapota és rajza |
| `match_rules.gd` | a szerver meccsszabályai: Space/E, skill checkek, kampó, menekülés, meccs vége |
| `match_stats.gd` | ki mit csinált a meccsben, pontszámok |
| `object_highlights.gd` | jól látható ikonok a tárgyakon |
| `object_motion.gd` | a tárgyak mozgó részei: ajtók, fedelek, dőlő és repedő raklap, kapukar, kapuszárnyak |
| `hook_sway.gd` | az üres kampók acélhorga, amit néha meglenget a szellő |
| `red_stain.gd` | a macska piros fénye a földön |
| `scratch_marks.gd` | karmolásnyomok (csak a macskának) és vérfoltok (mindenkinek) |
| `sight.gd` | közös látásszámítás (köd és szerveroldali üldözés) |
| `sound_board.gd` | hangok: események, lépések, generátorzúgás, UI-hangok |
| `sprite_bank.gd` | a pixel art sprite-ok betöltése és rajzolása |
| `toy_mice.gd` | a felhúzós játékegerek |
| `tutorial.gd` | a tutorial menete; a leckék: tutorial_mouse.gd, tutorial_cat.gd |
| `tutorial_cat.gd` | a macska leckéi |
| `tutorial_mouse.gd` | az egér leckéi |
| `world_markers.gd` | köd fölötti jelzések: hangos zaj a macskának, blokkolt ablak az egérnek |

## A karakterek (`scripts/player/`)

| Fájl | Mire való |
|---|---|
| `action_motion.gd` | a karakterek mozdulatai műveletenként, táblázatban (póz, elmozdulás, útvonal, ajtó, hang) |
| `player.gd` | mozgás (séta, futás, guggolás, falsúrlódás), vault, életállapotok, ütés (szerver oldalon) |
| `player_input.gd` | a tulajdonos inputja a szerver felé |

## Botok (`scripts/ai/`)

| Fájl | Mire való |
|---|---|
| `ai_overlay.gd` | dev nézet: a botok útvonala és szándéka |
| `bot_skill.gd` | a botok nehézségi szintjei (egy sor = egy szint) |
| `bot_habits.gd` | hogyan használják a botok a perkeket és a tárgyakat (egy osztály = egy perk vagy tárgy) |
| `bot_tuning.gd` | a botok hangolt számai (`tools/tune_bots.py` írja) |
| `trick_book.gd` | melyik csel kin vált be |
| `cat_plan.gd` | a macska időbeosztása: kit üldözzön, meddig, megéri-e rúgni |
| `pallet_game.gd` | raklap a macska és az egér között: kerülőút, gyenge-e |
| `match_sense.gd` | hogyan áll a meccs, és mennyit ér most egy kockázat |
| `mouse_help.gd` | hogyan segít egy egér bot a bajba jutott társán |
| `cat_brain.gd` | a macska bot: járőrözés, üldözés, nyomkeresés, akasztás, cselek |
| `chase_map.gd` | az üldözés térképe: sarkok, ablakok, raklapok, és ki hová ér oda előbb |
| `chase_reader.gd` | mit csinál a másik: merre tart, áll-e, körbe-körbe fut-e |
| `eight_ways.gd` | a botok mozgása a billentyűk 8 irányára kerekítve |
| `mouse_brain.gd` | az egér bot: észlelés, célok, menekülés |
| `nav_grid.gd` | útkeresés navmesh-en (egér és macska, vault- és raklap-linkek, lépcsők), a rács tartalékként |
| `path_follower.gd` | egy útvonal követése (kanyarlevágás, Space vault előtt, elakadás) |

## Pályák (`scripts/map/`)

| Fájl | Mire való |
|---|---|
| `draw_batch.gd` | sok sokszög kirajzolása kevés rajzhívással |
| `load_tick.gd` | életjel a töltőképernyőnek hosszú munka közben |
| `map_blocks.gd` | sziklák, tavak, bokrok kis négyzetes blokkokból |
| `map_canvas.gd` | rajzoló segédfüggvények, ASCII stampek, vault javítás, összefüggőség |
| `edge_built.gd` | épületek, kerítések, utak a pálya szélén túl; ebből a kertváros (`edge_street.gd`) és a farm (`edge_farm.gd`) széle |
| `edge_woods.gd` | az erdő széle: külön álló fák több távolságban (shader) |
| `map_edge.gd` | a pálya széle: perspektivikus fal stílusonként, a ki nem dolgozottaknál sziklafal (shader) |
| `map_file.gd` | egy teljes pálya adatként: mentés, betöltés, felépítés |
| `map_generator.gd` | belépési pont: seed + pályatípus -> grid, a pálya mérete, spawn pontok |
| `map_ground.gd` | a csupasz talaj kint: fű, avar, föld keverve (shader) |
| `ground_cover.gd` | az aljnövényzet: fűcsomók, ágak, levelek, virágok |
| `map_water.gd` | a víz rajza (shader), a pálya szélén túl is |
| `map_hill.gd` | a dombok alakja, feljárója és rajza |
| `map_layouts.gd` | elrendezés-presetek (alak, M/S/L/t/o helyek, elválasztó falak) |
| `map_pieces.gd` | a pálya tárgyai: hol állnak, merre néznek, mekkorák |
| `map_shape.gd` | a véletlen pályák alakja: mi hiányzik a téglalapból |
| `map_walls.gd` | a falak vonalként: alak, sarkok, ütközés |
| `sight_shapes.gd` | mi takar a pályán, a valódi formájával |
| `soft_sway.gd` | az áthatolható falak mozgása, ahol valaki átmegy |
| `stair_shapes.gd` | a lépcsők alakjai (egyenes, sarkos, dupla, csiga), a fokok magassága és szélei |
| `soft_walls.gd` | az áthatolható falak: sövény, búza, ruha, függöny |
| `start_spots.gd` | hol kezdenek a karakterek |
| `thresholds.gd` | küszöbök és ajtófélfák az ajtónyílásokban |
| `tight_gaps.gd` | megkeresi a túl szűk réseket |
| `wall_heights.gd` | a magasság jelzése: vetett árnyék, a falak homlokzata |
| `wall_kind.gd` | faltípusok: átjárhatóság, átláthatóság, magasság, vault, szín |
| `world_map.gd` | a grid kirajzolása és ütközései (mozgás és látás rétegek) |

## Pályajelenetek elemei (`scripts/map/scene/`)

| Fájl | Mire való |
|---|---|
| `map_area.gd` | pályajelenet: téglalap alakú terep |
| `map_marker.gd` | pályajelenet: generátor vagy kampó lehetséges helye |
| `map_piece.gd` | pályajelenet: egy tárgy |
| `map_scene.gd` | a szerkesztőben rajzolt pályarész |
| `map_stairs.gd` | pályajelenet: lépcső |
| `map_terrain.gd` | pályajelenet: szabad körvonalú terep |
| `map_wall.gd` | pályajelenet: fal |

A pince alaprajza és felépítése: `scripts/map/basement.gd` (`Basement`).

## Pályatípusok (`scripts/map/themes/`)

| Fájl | Mire való |
|---|---|
| `chase_theme.gd` | a chase mód kis pályái |
| `map_theme.gd` | pályatípus alaposztály |
| `suburb_theme.gd` | a loopok és tile-ok, amelyekből a többi kinti téma épít |
| `maze_tiles.gd` | a nagy loopok és a shack alaprajzai (`MazeTiles`) |
| `neighborhood_theme.gd` | kertváros (és Pawdonfield) utcákkal, házakkal, kertekkel |
| `woodland_theme.gd` | erdő (és Mouser's Dwelling): táborok, tó, erdészház, farakodó |
| `farm_theme.gd` | farm (és Coldwhisker Farm): parcellák, termés, tanya, pajta, istálló |
| `warehouse_theme.gd` | raktár (és Gideon Mouse Plant): két szint, blokkok, görgős kapuk, garázsok |
| `meat_plant.gd` | a Gideon Mouse Plant rajza blokkonként: berendezés, lépcsők, lyukak, a kiugró iroda |
| `hospital_theme.gd` | kórház (és Purry's Memorial Institute): szobák, folyosók, csarnok, bejáratok udvarral |
| `hospital_rooms.gd` | a kórház szobáinak rajza: berendezés, ajtók, raklapok, padló, fény |
| `school_theme.gd` | iskola (és Mousewich Elementary School): két szint egy udvar körül, lépcsők, lyukak, áttört falak |
| `school_rooms.gd` | az iskola termeinek és udvarának rajza, a preset kiosztása |
| `laboratory_theme.gd` | laboratórium (és Pawkins National Laboratory): levágott sarkú laborok, két emeleti rész leugrókkal, a hasadék csarnoka, kijárati kamrák |
| `laboratory_rooms.gd` | a labor szobáinak rajza, a folyosói holmik, a preset kiosztása |
| `style_theme.gd` | kültéri stílusok: havas falu, tábor, vásár, roncstelep |
| `indoor_theme.gd` | beltéri pályák: garázs, társasház, börtön, mind udvarral |
| `test_theme.gd` | a Test map |
| `tutorial_theme.gd` | a tutorial pályája |

## Menük és kijelzők (`scripts/ui/`)

| Fájl | Mire való |
|---|---|
| `chat_box.gd` | a lobby és a score screen közös beszélgetése |
| `cheat_panel.gd` | a cheatek panelje (a közös elemek: ui/menu_panel.gd) |
| `controls_page.gd` | a beállítások Controls oldala |
| `dazzle_overlay.gd` | amit a macska a szemébe világító lámpából lát |
| `dev_panel.gd` | a dev menü (jobb felső sarok) |
| `edge_indicators.gd` | képernyőszéli nyilak |
| `generator_news.gd` | közös örömhang és jelzés, ha kész egy generátor |
| `interaction_hints.gd` | a gombok azon, amit a játékos épp használni tud |
| `loading_screen.gd` | töltőképernyő: a macska körbe-körbe kergeti az egeret, alul a töltéssáv; pálya betöltése, várakozás a többiekre, csatlakozás |
| `menu_music.gd` | zene meccsen kívül: menük, lobby, töltés, szerkesztő, eredmények |
| `lobby.gd` | lobby: névsor, meccs beállításai |
| `book_window.gd` | nagy olvasóablak fejezetekkel (a szabálykönyv és a statisztika alapja) |
| `loadout_picker.gd` | perk- és tárgyválasztó a lobbyban |
| `look_picker.gd` | kinézetválasztó a lobbyban |
| `stats_page.gd` | a statisztika lapja (most nem nyitja meg semmi) |
| `main_menu.gd` | főmenü |
| `match_end.gd` | eredmény, utána pontszámok |
| `match_hud.gd` | óra, collapse-sáv, állapotok, számlálók, tárgyhely |
| `menu_panel.gd` | a dev menü és a cheat panel közös elemei |
| `pause_menu.gd` | Esc menü meccs közben |
| `rule_book.gd` | az olvasható szabálykönyv |
| `settings_menu.gd` | beállítások |
| `skill_check.gd` | a skill check minijátékok |
| `spectator.gd` | kijutás vagy halál után a társak nézése |
| `start_countdown.gd` | visszaszámlálás a meccs elején |
| `terror_radius.gd` | szívverés-keret a macska közelében |
| `tips.gd` | a menük tooltipjeinek szövegei |
| `tutorial_panel.gd` | a lecke szövege és a célra mutató nyíl |
| `ui_theme.gd` | az ablakok és gombok közös kinézete |

## Fejlesztői eszközök (`scripts/dev/`)

| Fájl | Mire való |
|---|---|
| `dev_scenario.gd` | szkriptelt dev futások (--scenario=...) |
| `dev_settings.gd` | a dev teszt kapcsolói (megmaradnak váltáskor és új pályán) |
| `editor_panel.gd` | a szerkesztő panelje |
| `hitbox_overlay.gd` | dev nézet: az ütközési és látást takaró formák |
| `map_editor.gd` | a szerkesztő eszközei (festés, szabad elemek, szintek, visszavonás, mentés, betöltés) |
| `map_editor_scene.gd` | a pályaszerkesztő jelenete (rajz, nézet, próbajáték) |

## Tesztek (`tests/`)

| Fájl | Mire való |
|---|---|
| `diagonal_test.gd` | átlós fal: ütközés, átlós vault, látás |
| `eight_directions_test.gd` | minden fal és tárgy a 8 irány egyikében áll |
| `hill_test.gd` | dombok: feljárók, lelépés, megtántorodás, látás, tárgyak a tetején, botok útja, mentés (mind a 4 irányban) |
| `infection_test.gd` | az Infection Tag mód: lobby, átváltozás, idő, cincogás, mindkét befejezés |
| `ledge_test.gd` | a kiálló párkányok nem akasztják meg a futót |
| `hospital_test.gd` | a kórház: kapuk az udvarokban, minden elérhető, nincs túl szűk rés |
| `school_test.gd` | az iskola: két szint, lyukak szabad föld fölött, minden elérhető, nincs túl szűk rés |
| `laboratory_test.gd` | a labor: szintek, lépcsők, leugrók szabad föld fölött, minden elérhető, nincs túl szűk rés |
| `loadout_test.gd` | perkek és tárgy a lobbyból a meccsbe, statisztika |
| `online_test.gd` | csatlakozás kóddal egy saját kis noray szerveren át (`-- --real`: az igazin) |
| `lobby_test.gd` | a menüből meccsbe és vissza |
| `map_file_test.gd` | minden pálya elmentve és újraépítve ugyanaz (--script tests/map_file_test.gd) |
| `map_options_test.gd` | a véletlen pályák beállításai |
| `map_shape_test.gd` | a véletlen pályák alakja: változatos, egybefüggő, mindenhol berendezett (--script tests/map_shape_test.gd) |
| `map_preview.gd` | pályák képei és statisztikái (nem teszt) |
| `menus_test.gd` | Controls oldal, szabálykönyv, kinézetek |
| `outdoor_test.gd` | kertváros, erdő és farm sok seeddel: rések, elérhetőség, generátorok, berendezés (`-- suburb\|forest\|farm MÉRET SEED ...`) |
| `sight_test.gd` | látás faltípusonként, állva és guggolva, falhoz bújva, 3 magas macskával |
| `soft_walls_test.gd` | áthatolható falak |
| `stairs_room_test.gd` | 4 szabad cella minden lépcső mindkét vége előtt (--script tests/stairs_room_test.gd) |
| `start_spots_test.gd` | kezdőhelyek |
| `tight_gaps_test.gd` | nincs túl szűk rés |
| `tutorial_test.gd` | a két tutorial végigjátszva (-- --only=mouse\|cat, --shot=KEP.png képpel) |
| `vault_test.gd` | vault sebességek különböző megközelítésekkel |
| `wall_heights_test.gd` | falmagasság jelzése |
| `wall_joints_test.gd` | a falak sarkai pontosan illeszkednek |
| `wall_speed_test.gd` | falmenti sebesség mérése különböző irányokkal |
| `window_block_test.gd` | hangos zaj és ablakblokkoló végigjátszva |

## Eszközök (`tools/`)

| Fájl | Mire való |
|---|---|
| `ambient_sprites.py` | az élővilág apró képei (a make_sprites.py is futtatja) |
| `duel.py` | botok üldözéseinek mérése egymás ellen |
| `bot_match.py` | egész meccsek botokkal: ki nyer, melyik szint erősebb |
| `tune_bots.py` | jobb számokat keres a botoknak, és beírja a `bot_tuning.gd`-be |
| `import_sounds.py` | a felvett hangok és a zene kivágása az eredetikből (python, ffmpeg) |
| `item_sprites.py` | a játékegér, a távcső és a zseblámpa képei |
| `licenses.gd` | a kiadás LICENSES.txt fájlja |
| `suburb_sprites.py` | a kertváros tárgyai, bútorai, autói, lépcsői (a make_sprites.py is futtatja) |
| `nature_sprites.py` | fák, bokrok, tábori tárgyak, víz, talaj, aljnövényzet (a make_sprites.py is futtatja) |
| `farm_sprites.py` | a farm gépei, bálái, bútorai, falmintái, növényei, földjei |
| `warehouse_sprites.py` | a raktár árui, gépei, bútorai, padlói, falai (a make_sprites.py is futtatja) |
| `edge_sprites.py` | ami a kültéri pályák szélén túl van: erdő, kertváros, farm (a make_sprites.py is futtatja) |
| `hospital_sprites.py` | a kórház ágyai, műszerei, táblái, padlói, falai, és a beltéri pályák széle (`edges/`; a make_sprites.py is futtatja) |
| `school_sprites.py` | az iskola padjai, táblái, törmeléke, az udvar tárgyai, a lyukak széle, padlók, falak (a make_sprites.py is futtatja) |
| `laboratory_sprites.py` | a labor gépei, hordói, a tartály, a hasadék, ketrecek, padlók, falak, a pálya szélének fala (a make_sprites.py is futtatja) |
| `make_icon.py` | a játék ikonja: `app_icon.png` (projekt, ablak) és `app_icon.ico` (exe), és az indítókép (`boot_splash.png`); minden méret külön rajzolva |
| `outdoor_sprites.py` | a kültéri stílusok falai, tárgyai, fái, talajai (a make_sprites.py is futtatja) |
| `indoor_sprites.py` | a beltéri pályák falai, bútorai, padlói (a make_sprites.py is futtatja) |
| `make_sounds.py` | a generált hangok előállítása (python) |
| `make_endgame.py` | az endgame collapse harangja és zenéje (python, numpy, ffmpeg) |
| `make_music.py` | a menü zenéje és a beltéri alapzaj (python, numpy, ffmpeg) |
| `make_sprites.py` | a sprite-ok generátora |
| `make_ui.py` | a menük képei |
| `hook_sprites.py` | a kampók és alattuk a vér (a make_sprites.py is futtatja) |
| `motion_sprites.py` | a tárgyak mozgó részei és a hozzájuk tartozó pózok (a make_sprites.py is futtatja) |
| `plan_to_scene.gd` | szöveges alaprajzból pályajelenet |
| `release.py` | a játékosoknak szánt mappa és zip elkészítése |
| `save_ui_theme.gd` | a téma mentése |
| `skin_sprites.py` | a kinézetek átfestése az alap rajzokból |
| `test.py` | az összes teszt futtatása |
| `map_shots.py` | pályák képei vagy tervrajzai egy lapon |

## Hálózati modell

- A host egyben szerver is (peer 1). Godot high-level multiplayer, ENet, UDP 8085-ös port. A lobby 4 számjegyű kódját a `LanFinder` a 8086-8089-es UDP portok egyikén hirdeti: a csatlakozó broadcasttal kérdezi meg a helyi hálózatot, és a kód gazdája válaszol. Futó meccsbe így sem lehet belépni. Más hálózatról a `MICE-` kóddal (`OnlineFinder`): a host és a csatlakozó is bejelentkezik egy noray szerverre (alapból a nyilvános `foxssake.studio`; másik: `-- --noray=HOST[:PORT[:REGISTRAR]]`), az megmondja nekik egymás külső címét, és egyszerre küldenek egymásnak csomagot, így a routerek átengedik őket. Ha ez nem megy, a szerver továbbítja a csomagokat. A host az ENet saját socketjéről jelentkezik be, mert a routernek azt a portot kell ismernie. A két fél látja egymás IP-címét. Szigorú router (szimmetrikus NAT: minden címhez más külső port) mögött ez nem elég, ott két további út van. Az ajtó: a host routere UPnP-vel portot nyit (`RouterScout`), ezt a kód is tartalmazza (`MICE-....PORT`; az `s` a pont után azt jelzi, hogy a host routere szigorú). A találgatás: a szigorú oldal 256 portot nyit a másik felé, az pedig 2400 véletlen portot próbál végig 13 mp alatt; ha a host a szigorú, a játék a `UdpBridge`-en át megy. Egy találat után a host a többi portot is nyitva tartja, amíg a játékos be nem ért (vagy le nem jár az idő), mert az közben egy másik porton is meghallhatta. Két szigorú router között, ajtó nélkül nincs út, ezt a játék kiírja. IP-címmel továbbra is lehet csatlakozni.
- A lobby állapotát a szerver tartja és küldi szét; a kliensek csak kéréseket küldenek (szerep, ready). A botok is a `Network.players` tagjai (kis azonosítóval), a karakterüket a szerver irányítja (`PlayerCharacter.is_bot`, `home_peer()`). A beállítások (`Network.setup`) a seeddel együtt jutnak el a pályagenerálásig.
- A meccs elején csak a pálya seedje és az elrendezés megy át, minden gép ugyanazt a pályát generálja belőle.
- Szerver-authoritatív: a kliens csak az inputot küldi (`PlayerInput`: irány, futás, guggolás, célzás, támadás, E, jobb egérgomb, a Space-lenyomások száma és a képkocka-sorszám), a szerver mozgat és dönt mindenről (ütés, raklap, kampó, generátor, skill check eredménye).
- Szerveroldali láthatóság-szűrés: a pozíciókat a szerver minden fizikai lépésben kötegelve, gépenként külön küldi, és csak azokét a karakterekét, amiket az adott gép karaktere lát (`Sight`), a sajátját, az egereknek a falon át látszó társakat (`Auras.shows()`, mint a DBD-ben az aura), a kiesett játékosnak mindenkit. A látás elvesztése után még 0,25 mp-ig küldi (villogás ellen); a kliens 0,35 mp után elrejti, akiről nem kap hírt. A terror radius erőssége számként jut el az egérhez (nem kell hozzá a macska pozíciója), a karmolásnyomok és a hangos zaj jelzése csak a macska gépére megy (a vérfoltok mindenkiére). Így egy módosított kliens sem tudja, hol vannak a nem látott karakterek. A többi állapot (életállapot, testtartás stb.) `MultiplayerSynchronizer`-rel jut el mindenkihez.
- Kliensoldali előrejelzés: a kliens a saját karakterét azonnal mozgatja a helyi inputtal (ugyanazokkal a szabályokkal), amíg az szabadon mozog. A szerver minden pozícióval visszaküldi, melyik input-képkockáig dolgozott; a kliens az akkori saját előrejelzett helyzetéhez méri a hibát, és azt javítja (3 cellánál nagyobb eltérésnél ugrik). Vault, cselekvések, kábulás alatt a kliens a szervert követi. A többi karaktert a kliens a kapott pozíciók felé simítja.
- A karaktereket a `MultiplayerSpawner` hozza létre minden gépen, akkor, amikor már mindenki betöltötte a játék jelenetet.
