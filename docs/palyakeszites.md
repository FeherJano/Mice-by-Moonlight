# Új pálya vagy stílus készítése

Az eddigi pályák (kertváros, erdő, farm, raktár, kórház, iskola, laboratórium) közben tanultak egy helyen. Új pálya előtt ezt elég elolvasni; a részletek a `palyak.md`-ben vannak, ott csak keresni érdemes.

## A munka menete

1. **Kérés:** egy üzenetben a képek, a helyiségek, a kijáratok, a hangulat, és hogy mi NE legyen. Egyszerre egy stílus.
2. **Alaprajz:** előbb csak a falak, ajtók, raklapok, ablakok. Ellenőrzés tervrajzon, ablak nélkül: `python tools/map_shots.py OUT.png --plan=4:1,-26:1` (layout:seed). Itt kell eldőlnie az alaknak: a berendezés után drága átrajzolni.
3. **Berendezés:** szobánként egy rajz (lista: mi, hol, merre), nem véletlen szórás. Minta: `themes/hospital_rooms.gd`, `themes/meat_plant.gd`.
4. **Rajzok:** a hiányzó tárgyak egy menetben, egy előnézeti lapon nézve.
5. **Képek:** 4-6 hely egy lapon: `python tools/map_shots.py OUT.png --map=4 "24,14;52,60"`. A hibákat összegyűjtve javítani, nem egyenként.
6. **Tesztek:** először a saját tesztje és a `tight_gaps`, a végén egyszer minden.

A preset egy átgondolt, állandó alaprajz. A véletlen pálya ugyanazokat a szobákat rakja más alakba.

## Ami minden pályára igaz

**Méretek (cella)**
- Raklapos nyílás 3, ablak 2, lépcső előtt 4 szabad cella, folyosó 8, ajtó 3-4, főbejárat 7.
- Két dolog között vagy legalább 3 szabad cella van, vagy semennyi. A `TightGaps` 2,5 és 13,5 pixel között hibát jelez.
- Fal és tárgy csak 45 fok többszörösében áll. A szabálytalan terep pixelkockákból épül.

**Játék**
- Sok raklap, kevés ablak: legalább kétszer annyi raklap. Összehasonlításul: Gideon 65, Coldwhisker Farm 63, iskola 61, kórház 53, Pawdonfield 33, Mouser's Dwelling 28.
- Egy épületszinten egy, ritkán két ablak. Átlátszó, de tömör falból (üveg, léckerítés) szintenként legfeljebb kettő, röviden.
- Minden szobának legyen legalább két kijárata, és a közepén vagy mellette valami, amit körbe lehet futni.
- Szekrény ne álljon közvetlenül a raklapot ledobó mögött. Szekrény, láda és kampó ne szűkítse a lépcső előterét.
- Az akadályok többsége alacsony legyen: a mozgást állja el, a látást nem. Magas kevés kell.
- A pince a pálya közepe felé legyen, ne a sarokban.
- Az exit gate kiugró részben van, zsákutca nélküli térrel előtte.

**Hangulat**
- A stílust az elrendezés adja, nem csak a tárgyak. Minden elemnél kérdés: tényleg itt lenne ez?
- Kerüljük a csápos, entitásszerű díszeket. A vér, a tócsa és a kábel tompa és ritka legyen.
- Semmi ne legyen véletlen zaj: a foltok nagyok és kevesek, a repedés 16 csempéből 1-2.
- Ránézésre látszódjon, mi micsoda. A használható tárgy ne olvadjon a háttérbe, a csak dísz ne nézzen ki használhatónak (a dísz szekrény másmilyen, mint a bebújós).
- A pálya széle soha nem puszta fekete: beltéren az épület fala perspektívában, ami fölfelé sötétbe vész. Kültéren ne körbefutó fal legyen, hanem a környék folytatása, több távolságban álló dolgokkal: néhol egy-egy épület oldala, a résekben kerítés és ami mögötte odaillik (`EdgeWoods`, `EdgeStreet`, `EdgeFarm`; épülethez, kerítéshez, vetéssorhoz az `EdgeBuilt` ad kész darabokat). Dőlő álló lap csak hengeres dologhoz jó (fatörzs); aminek talpa és teste van (bokor, szikla, fenyőlomb), azt felülnézeti szeletekből kell rakni (`EdgeWoods.PILES`), különben kifordul a helyéről. A minta ne hasonlítson olyasmire, amin a játékban át lehet menni.

## Beltér

- Rács: a szoba oldala és a folyosó állandó (kórház 24 + 8 = 32, raktár 30). A pálya alakja modulokból áll (`MapShape.rows()`), nem kell téglalapnak lennie.
- Sorrend: minden fal, ajtók és ablakok, lépcső, berendezés, folyosók, táblák, végül generátor, láda, kampó. Így semmi nem áll ajtóban.
- A folyosó is játéktér: ágy, törmelék, széksor akadálynak, néhol raklapos torlasz. Ferde tárgynál az egyik vég a falhoz ér, a másiknál marad legalább 3 cella.
- Többszintes, forgatható pálya: egy terv szerint gondolkodni, és egy `Frame`-mel a térképre tenni (`SchoolTheme._frame_it()`, `_sub()`); a szobák rajzai így minden oldalon jók.
- Lyuk a felső padlón: a padló képét ki kell hagyni alatta (`MapPieces.without()`), és lent szabad föld kell alá.
- Levágott szobasarok: `LaboratoryTheme._cut_corner()`; csak részben fedett emelet: a többi BORDER marad, a leugró `RAILING` résén át vezet AIR cellákra.
- Ami magasabb a karakternél és alá lehet menni, a karakterek fölé rajzolódik (`MapLife.Thing.is_overhead()`, a tárgyaknál "over"); a plafonról lógó dolgok haloványak. A leugrók szélét jelölni kell (csík, letört perem, sötét mélység).
- Udvar vagy szabad ég: `mark_outdoor()`, saját padló a kapu alatt is.
- A külső fal BORDER, így a `MapEdge` rajzolja. Az új fal képe (`edge_*` a `tools/hospital_sprites.py`-ban): `edges/<név>.png`, 384x96, 128 pixelenként egy szakasz, ablak nem lóghat át szakaszhatáron.
- Hosszú falminta (pl. 160 pixel) kell, mert a 16 pixeles ismétlődés szőnyegmintának látszik.

## Kültér

- A háttér házai a hátoldalukat mutatják a pálya felé, ajtó nélkül. A kerítés egy síkban van a házak falával (`FENCE_AT`), különben mozgás közben alájuk csúszik, és a pálya sarkaiban össze kell érnie.
- A pálya széle: `MapEdge.OUTDOORS`-ba egy sor (téma -> név), a képei a `tools/edge_sprites.py`-ban.
- Az utak és ösvények adják a szerkezetet, a telkek ezek mellé kerülnek. Az úton is legyen akadály (autó, kocsi, rönk).
- Mindig maradjon fedett rész is, és egy nagy épület, amiben több kijárat van.
- A domb 2 magas, tetején legyen értelme felmenni (generátor, kampó vagy láda).
- Vízben, úton és a térkép hiányzó részein ne kérdezzük a befoglaló téglalapot: a pálya alakja szabálytalan.
- Oda nem illő tárgy ne kerüljön ki (mezőn neoncső, szikrázó vezeték).

## Hová kell bekötni egy új stílust

| Hol | Mit |
|---|---|
| `map_generator.gd` | `MapType`, `THEME_SCRIPTS`, `INDOOR_STYLES` vagy `OUTDOOR_STYLES`, `VARIED` (több változatú tárgyak) |
| `themes/indoor_theme.gd` | `BUILDINGS`, `WOODEN` (fapadlók) |
| `map_layouts.gd` | a preset |
| `match_setup.gd`, `tips.gd` | a lobby neve és leírása; a sorrend egyezzen az `INDOOR_STYLES`-szal |
| `map_life.gd`, `ground_cover.gd` | falra való apróságok, szemét padlónként |
| `tools/*_sprites.py`, `make_sprites.py` | képek, az új fájl hívása |
| `tools/test.py`, `tests/<stílus>_test.gd` | pályalista, saját teszt |
| `tight_gaps_test.gd`, `map_options_test.gd` | az új layout, kivételek |
| `palyak.md`, `felepites.md`, `CLAUDE.md` | leírás |

## Buktatók, amikbe már belefutottunk

- A véletlen pályán a "messze" és a "sarok" nem biztos, hogy a pályán van: a teszt keressen szabad helyet.
- A bukó teszt nem mindig játékhiba: előbb nézd meg, mit mér.
- Két `test.py` ne fusson egyszerre. A netes teszt állandó portot használ.
- `:=` nem tud típust kitalálni szótárból vagy típus nélküli tömbből: írd ki.
- Új `class_name` vagy kép után `--import` kell, különben a régi látszik.
- Az autoloadot használó teszt jelenet legyen, ne `--script`.
- Ideiglenes tesztfájl (`tests/zz.gd`) ne maradjon a mappában.

## Takarékosan

A legtöbb token nem a kódírásra megy el, hanem arra, hogy minden lépésnél újra beolvasódik az egész beszélgetés. Ezért:

- Minden új pálya új beszélgetésben induljon, ezzel a fájllal. Ha kész és fel van töltve, lezárjuk.
- A javításokat egy üzenetben, listában érdemes küldeni.
- Kevés, összevont lépés: több szerkesztés, import, teszt és kép egy parancsban.
- Képből egy lap körönként. A teljes teszt egyszer, a végén.
