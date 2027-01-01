# Fejlesztés

## Első lépések

1. Godot 4.7 (sima, nem .NET változat). Import, majd ennek a mappának a `project.godot` fájlja, és F5.
2. A tesztekhez és az eszközökhöz Python 3 kell; a képek készítéséhez a Pillow csomag, a felvett hangok kivágásához az ffmpeg.
3. Ha új `class_name`, kép vagy hang kerül be parancssorból, előbb importálni kell: `godot --headless --path . --import`.

A példákban a `godot` a Godot program útvonala (a `tools/test.py` a `--godot` kapcsolóval kap másikat).

## Szokások a kódban

- A kód, a megjegyzések és a commit üzenetek angolok, a dokumentáció magyar.
- Minden szám a `scripts/rules.gd`-ben van, a jelentésével és a mértékegységével. A távolság cella (16 pixel), az idő másodperc.
- A szabályokat csak a szerver dönti el, az eredményt RPC viszi szét. A kliens a saját mozgását előre számolja.
- Minden osztály elején ott van, mire való. A megjegyzés azt mondja el, miért van úgy valami, nem azt, hogy mit csinál a sor.
- Új mechanikához tartozik egy forgatókönyv a `scripts/dev/dev_scenario.gd`-ben vagy egy teszt a `tests/` mappában, és egy sor a `tools/test.py`-ban. Ha a játékosnak is új, akkor egy lecke a tutorialban és pár mondat a szabálykönyvben.
- A képek, a hangok egy része és a menük elemei generáltak: a `tools/` szkriptjeit kell módosítani, nem a kész fájlokat.
- Falak és tárgyak csak 45 fok többszörösében állhatnak. Nem lehet túl szűk rés, és lépcső előtt legalább 4 szabad cella kell. A többi szabály: [Pályák](palyak.md).

## Gyakori buktatók

- A `:=` nem tud típust kitalálni egy típus nélküli értékből: olyankor ki kell írni.
- Lambdán belül a több soros feltételhez `\` kell a sor végére.
- A `--script`-tel indított teszt nem éri el az autoloadokat (`Network`, `Settings`). Amelyik ilyet használ, az legyen jelenet.
- A `print` Windowson akár 15 ms is lehet: meccs közben `Network.log_line()` kell helyette.
- Infection Tagben egy karakter szerepe (`role`) meccs közben megváltozhat, ezért nem szabad eltárolni.

## Tesztelés röviden

```
python tools/test.py                          # minden (kb. 11 perc)
python tools/test.py unit                     # csak a tests/ mappa (kb. 2 perc)
python tools/test.py kick locker --map test   # név szerint, egy pályán
```

Csak a hibákat írja ki, a teljes naplók helyét a végén.

| Mi változott | Mit érdemes futtatni |
|---|---|
| pálya, generátor, méretek | `tight_gaps eight_directions wall_joints soft_walls stairs_room map_file outdoor` |
| látás, köd | `sight soft_walls hill locker lookdown` |
| tutorial, gombok | `tutorial_mouse tutorial_cat menus hints` |
| lobby, módok | `lobby infection map_options` |
| botok | `eightways wits habits`, és mérésre a `python tools/duel.py` |

## Dev teszt

A főmenü "Dev Test" gombja offline indít egy meccset győzelmi feltétel nélkül, egy macskával és egy egérrel egymás közelében, mindig a **Test map**-on: egy kicsi (80x80 cellás), kézzel rajzolt pályán, ahol a játék minden eleme megvan, így mindent gyorsan ki lehet próbálni ([Pályák](palyak.md)). A dev menü "Preset" listájából bármelyik másik pályára át lehet váltani. A **Q** vált, melyiket irányítod; a másik áll, a köd, a kamera és a HUD mindig az irányítotté. Billentyűk: WASD vagy nyilak a mozgás (az egér alapból sétál), Shift futás, Ctrl guggolás, Space vault (egér: raklap ledöntése is; macska: felvétel, kampóra akasztás, raklap törése), bal egérgomb vagy Ctrl a macska támadása (nyomva tartva kitörés), jobb egérgomb az egér tárgyának használata, E nyomva tartva javítás, gyógyítás, leakasztás, kapunyitás, Q a következő karakter irányítása, R új pálya (ugyanazzal a választott presettel), Tab az egész pálya áttekintése, F a köd ki- és bekapcsolása, középső egérgomb a karakter odateleportálása, F1 a dev menü, Esc vissza a menübe. A HUD mutatja a pálya nevét. A Tab, az F és a dev menü kapcsolói (`DevSettings`) karakterváltáskor és új pályán is megmaradnak.

## Kiadás

`python tools/release.py` elkészíti azt, amit a játékosok kapnak: a projekt melletti `../Game` mappát (az exe, a `release/README.txt` és a licencek) és ugyanezt tömörítve, `../MiceByMoonlight.zip`. Kellenek hozzá a Godot 4.7 export sablonjai (Editor > Manage Export Templates), a beállítások az `export_presets.cfg`-ben vannak (egyetlen, 64 bites Windows exe). A Dev Test és a pályaszerkesztő a kiadott változatban is benne van.

## Pályaszerkesztő

A szerkesztő (főmenü "Map Editor", vagy a dev menü "Edit this map" gombja a játszott pályával): külön jelenet, csak a pálya, karakterek, köd és szabályok nélkül, így a festés azonnali (a szerkesztő maga rajzolja a képernyőn látható cellákat). WASD / nyilak / középső egérgomb: mozgatás, görgő: zoom. Bal oldalon a paletta: minden faltípus (tégla, belső fal, ablak, kerítések, sövény, üveg, víz, autó, fa, szikla, rönk, oszlop, gerendafal ...) és minden objektum (generátor 2x2, kampó, négyágú kampó, szekrény, láda, raklap, hatch, kijárati kapu és kapcsoló), plusz beltéri és kültéri padló. Eszközök: ecset (méret 1-9), vonal, téglalap keret, kitöltött téglalap; átlós falak kapcsolója. Bal egérgomb fest, jobb töröl.

A szerkesztő **szabad eszközei** nem cellákba dolgoznak, hanem bárhová, de mindig a 8 égtáj irányában (45 fokonként): "Wall" (fal húzással), "Terrain" (szikla, tó, bokros, farakás a sarkaira kattintva, az élei is a 8 irányba igazodnak; Enter vagy az első sarok zárja), "Object" (bármelyik tárgy; Q / E forgatja a következőt 45 fokkal, az ablak, a kerítésrés és a raklap a közeli szabad falba illeszkedik és kivágja a helyét, a domb negyedfordulatokkal, a cellákra igazodik), "Stairs" (lépcső a fölötte vagy alatta lévő szintre). A "Select / move" eszközzel a szabad elemek húzhatók, Q / E-vel forgathatók, Delete-tel törölhetők. **Szintek:** a "New upper floor" és a "New basement" a földszinten húzott téglalap fölé vagy alá tesz egy szintet (a pálya jobb szélén jelenik meg, a "Level" listából lehet odaugrani vagy törölni). Ctrl+Z visszavon (40 lépés).

Új üres pálya megadott méretben; mentés név szerint és betöltés (`user://maps/*.json`, a régi mentések is megnyílnak). A "Edit this map" a teljes pályát viszi át, minden szinttel, szabad fallal és lépcsővel (`MapFile`), így visszajátszva ugyanaz marad. A "Play test" dev játékot indít a pályán (macskával, egérrel, botokkal), az Esc vagy a "Menu" vissza a főmenübe.

## Dev menü

A dev menü (jobb felső sarok, "DEV menu" gomb vagy F1): nézet (köd, egész pálya, minden tárgy a ködön át, zoom, játéksebesség 0,25-4x), szabályok (önmaguktól megoldódó skill checkek, sebezhetetlen egerek, el nem fogyó tárgyak), karakterek (lista: irányítás, bot be/ki, törlés; új egér vagy macska a közelbe, alapból botként; mindenki ide hozása), az irányított egér élete és tárgya, teljes visszaállítása, tárgyak visszaállítása egyenként vagy egyszerre (raklapok, generátorok, kapuk, kampók, szekrények, ládák, hatch, nyomok), egy generátor befejezése, kapuk áram alá helyezése, hatch kinyitása, összeomlás indítása, új pálya választott presettel. A menü gombjai nem veszik el a billentyűzetet, és a rájuk kattintás nem számít támadásnak. A gomb csak debug buildben látszik (szerkesztőből futtatva mindig).

## Ablak és skálázás

Minden az ablakkal együtt skálázódik (1280x720 az alapméret, `canvas_items` stretch, `expand` arány), így teljes képernyőn is kitölti a kijelzőt. F11 bárhol vált a teljes képernyő és az ablak között. A Settings menüben a megjelenítési mód (ablak, maximalizált, teljes képernyő), az ablakméret és egy plusz skálázás (75-150%) állítható; ezek a `user://settings.cfg` fájlba mentődnek. A "Camera zoom" (80-160%, `Settings.view_zoom`) azt állítja, milyen közel legyen a kamera meccs közben: 100%-nál pont a teljes látótávolság fér a képernyőre; meccs közben az egérgörgő is ezt állítja. Ugyanitt van a skill check minijáték, az interakciós hintek (látszanak vagy rejtve), a pálya hangjainak és a zenének a hangereje (csúszka 0-tól 10-ig, `Settings.strength()`). A Settings meccs közben is elérhető az Esc menüjéből (`PauseMenu.open_settings()`): ugyanaz a jelenet, a meccs fölött. A szerkesztő beágyazott Game nézetében az ablak módját és méretét a szerkesztő kezeli, ezeket csak külön ablakban futtatva lehet kipróbálni.

## Több példány egy gépen

Helyi teszt két példánnyal: a szerkesztőben a Debug menü, Customize Run Instances pontjánál állíts be 2 példányt. Az egyikben Play, Host Lobby, a másikban Play, Join Lobby (a kóddal, vagy a `127.0.0.1` címmel).

## Parancssori kapcsolók

Parancssoros debug kapcsolók (a `--` után):

```powershell
& "C:\Program Files\Godot\Godot.exe" --path . -- --host --name=Cat --role=cat --autostart=2
```

```powershell
& "C:\Program Files\Godot\Godot.exe" --path . -- --join=127.0.0.1 --name=Mouse
```

| Kapcsoló | Jelentés |
|---|---|
| `--host` | azonnal hostol (port 8085) |
| `--code=NNNN` | a hostolt lobby kódja (enélkül véletlen) |
| `--noray=HOST[:PORT[:REGISTRAR]]` | másik közvetítő szerver az internetes kódhoz |
| `--join=KÓD` vagy `--join=IP[:port]` | azonnal csatlakozik |
| `--name=NÉV` | játékosnév |
| `--role=cat` / `--role=mouse` | ezt az oldalt kéri a lobbyban (enélkül azt kapja, ami hiányzik) |
| `--bot-cats=N`, `--bot-mice=N` | ennyi botot tesz a hostolt lobbyba |
| `--training=match` / `chase` / `infection` | a Training lobbyt nyitja meg (`--autostart=1` mellett rögtön a meccset) |
| `--tutorial=mouse` / `--tutorial=cat` | azonnal ezt a tutorialt indítja |
| `--autostart=N` | a host N játékosnál magától indítja a meccset |
| `--bot` | a saját karaktert bot irányítja ([Botok](botok.md)) |
| `--bot-level=SZINT` | a botok nehézsége: `easy`, `normal`, `hard` (alap) |
| `--bot-style=STÍLUS` | a bot stílusa; egér: `balanced` (alap), `objective`, `altruist`, `chaser`; macska: `balanced` (alap), `patroller`, `hunter`, `camper` |
| `--test=cat` / `--test=mouse` | azonnal dev teszt futást indít (macska és egér), ezt a karaktert irányítva |
| `--map=N` | az N-edik elrendezés-preset (0-tól; -1 véletlen, -20-tól -25-ig a beltéri épületek, -30-tól -35-ig a kültéri stílusok), dev tesztben és hostként |
| `--quit-after=MP` | ennyi másodperc után kiírja az állapotot és kilép |

A `--headless` kapcsolóval ablak nélkül is fut, így két botos példánnyal végig lehet tesztelni egy meccset.


## Tesztek és forgatókönyvek

A meccsszabályok a valódi játékban, szkriptelt dev futásként tesztelhetők (ok/FAIL sorokat írnak, aztán kilépnek):

```
python tools/test.py [kick locker ...] [--map test]   # több teszt párhuzamosan, csak a hibákat írja ki; név nélkül mind (kb. 4 perc)
godot --headless --path . -- --test=mouse --scenario=pallet
godot --headless --path . -- --test=mouse --scenario=objectives
godot --headless --path . -- --test=cat --scenario=kick [--shot=C:/tmp/kick.png]   # generátor rúgása, visszafejlődés
godot --headless --path . -- --test=mouse --scenario=perks   # mit ér egy-egy perk
godot --headless --path . -- --test=mouse --scenario=generator   # dugattyúk, hang, lámpák
godot --headless --path . -- --test=mouse --scenario=hud --map=test [--shot=C:/tmp/hud.png]   # HUD és a meccs vége
godot --headless --path . -- --test=mouse --scenario=poses --map=test [--shot=C:/tmp/poses.png]   # animációk
godot --headless --path . -- --test=cat --scenario=motions --map=test   # szekrény, láda, raklap, kapu, hatch mozgása
godot --path . -- --test=cat --scenario=motions --map=test --fog --only=hide,grab --shot=C:/tmp/motion.png   # ugyanez filmkockákon (ablakban)
godot --headless --path . -- --test=cat --scenario=ambience --map=1 [--shot=C:/tmp/life.png, ablakban]   # élővilág
godot --headless --path . -- --test=mouse --scenario=styles --map=-31 [--shot=C:/tmp/styles.png, ablakban]   # kültéri stílus és apróságai
godot --headless --path . -- --test=cat --scenario=sway --map=test [--shot=C:/tmp/sway.png]   # az áthatolható falak mozgása
godot --headless --path . -- --test=cat --scenario=chase --map=-10 [--shot=C:/tmp/chase.png]   # chase mód (-10, -11: a pályái)
godot --headless --path . -- --test=mouse --scenario=hook
godot --headless --path . -- --test=mouse --scenario=hooked
godot --headless --path . -- --test=mouse --scenario=slip
godot --headless --path . -- --test=mouse --scenario=cues
godot --headless --path . -- --test=cat --scenario=aim
godot --headless --path . -- --test=cat --scenario=attack
godot --headless --path . -- --test=cat --scenario=extras
godot --headless --path . -- --test=mouse --scenario=locker
godot --headless --path . -- --test=mouse --scenario=items      # és toy, binoculars, flashlight, itemrow (a Test map tárgysora)
godot --headless --path . -- --test=mouse --scenario=edge       # a pálya széle; --test=cat --scenario=daze: a látás egy raklap után
godot --headless --path . -- --test=mouse --scenario=sounds
godot --path . -- --test=cat --scenario=indicators
godot --headless --path . -- --test=mouse --scenario=reveal
godot --headless --path . -- --test=mouse --scenario=stairs [--shot=C:/tmp/stairs.png]
godot --headless --path . -- --test=mouse --scenario=lookdown --map=0 [--shot=C:/tmp/lookdown.png]
godot --headless --path . -- --test=mouse --scenario=editor [--shot=C:/tmp/editor.png]
godot --headless --path . -- --test=mouse --scenario=freemap --map=0 [--shot=C:/tmp/freemap.png]
godot --headless --path . -- --test=mouse --scenario=snap --map=-1
godot --headless --path . -- --test=mouse --scenario=snap --map=-1 --seed=582718296   # ugyanaz a pálya újra
godot --path . -- --test=mouse --scenario=showcase --shot=C:/tmp/show.png [--hitboxes] [--fog] [--devmenu] [--zoom=4] [--cat] [--overview] [--spots=60,2;70,2]
# --cat: a macska szemével (a tárgyak halványan a ködben); --overview: az egész pálya is (0. kép); --spots: csak ezek a cellák
godot --headless --path . -- --test=mouse --scenario=free --map=test   # elforgatott tárgyak, ferde ablakok és raklap, szabad körvonalú terep
godot --headless --path . -- --test=mouse --scenario=objectives --map=test   # bármelyik forgatókönyv a Test map-on
godot --headless --path . -- --test=cat --scenario=devswitch
godot --headless --path . -- --test=mouse --scenario=devmenu
godot --headless --path . -- --test=mouse --scenario=dying
godot --headless --path . -- --test=cat --scenario=aimatch --map=2 --seconds=300 [--cat-style=patroller] [--trace] [--trace-chase] [--styles=chaser,objective,...] [--speed=4]
godot --path . -- --test=mouse --scenario=skillchecks
  map_preview.tscn    pályák generálása, statisztika, a köd árnyékszámításának ideje és PNG előnézet
```

A tesztek ablak nélkül futnak, például:

```
godot --headless --path . res://tests/vault_test.tscn
godot --headless --path . res://tests/map_preview.tscn -- --out=C:/valahova --seeds=1,2,3,4,5 --all-layouts
```
