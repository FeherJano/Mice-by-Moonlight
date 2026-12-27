# TODO

Ötletek későbbre. Ami kész, azt innen töröljük.

## Korábbról
- Chase mód: a két pálya (Lumber Camp, Back Yards) kipróbálása emberrel, finomítás; esetleg több pálya.
- Botok kipróbálása emberrel (nehézségi szintek: `BotSkill`). Bot az egy bot ellen a hard egér alig bírja tovább, mint az easy; a hard macska viszont kb. feleannyi idő alatt elkapja az egeret.
- Infection Tag kipróbálása emberekkel és az idők hangolása (`Rules.INFECTION_*`): botok között többnyire a macskák győznek, 7 fővel nagyjából 2 és fél perc alatt kapnak el mindenkit.
- Internetes csatlakozás kipróbálása két különböző otthoni hálózatról (`OnlineFinder`). Szimmetrikus NAT mögül (mobilnet, céges és vendég wifi) a noray-jel nem megy: oda saját közvetítő szerver kell, amely kóddal azonosítja a játékost, nem a címével, vagy az Epic Online Services.
- A perkek számainak hangolása emberekkel (`Rules.PERK_*`), és a közös javításé (`Rules.REPAIR_TOGETHER`).
- Statistics gomb: a főmenüből egyelőre lekerült. A lap (`StatsPage`) és a számlálás megvan, csak a gomb kell vissza.
- További valódi hangok a még generáltak helyett (gyors szekrény, hatch, kész generátor, madarak), a `tools/import_sounds.py` táblázatába. A bent lévő felvételek: `assets/sounds/CREDITS.md`. További CC0 források (a licenc az oldalukon olvasható, forrásmegjelölés nem kell):
  - opengameart.org: Meow, Mouse Imitation.
  - opengameart.org, zene: Horror Loop, Horror Cliche (feszült), The Hunt (üldözés).
  - Nem jó: Dark Ambience Loop (CC-BY / GPL). A Sonniss GDC csomagok és a Pixabay játékban használhatók, de nem CC0: a nyers fájljaik nem kerülhetnek nyilvános repóba.

## Nagyobb ötletek
- **Áttörhető fal:** a macska betöri, utána nyitva marad. Ez kell a Western Gymhez (most rendes fal van a helyén) és a Sandwich Gymhez (két áttörhető fal, köztük ablak; ehhez még hiányzik a rajz).
- **Kihívások:** például "szökj meg kampó nélkül", új kinézettel jutalomként. Még nincs eldöntve, hol és milyenek legyenek; a számok már megvannak hozzá (`PlayerStats`).
- **A pályastílusok finomítása, stílusonként:** nem csak a tárgyak adják a stílust, hanem az elrendezésük is: a szobák és folyosók kialakítása, az elágazások, hogy mi mi mellett áll. Kész: kertváros, erdő. Következik a farm (szántó, búzamező, bálák; a vásár helyére lép), a mocsár, a kastély vagy dungeon és a többi, ahogy a leírásuk megvan. A havas falu és a farm még a régi tile-kiosztást használja.
- **A farm leírása (a felhasználóé):** a szántóföldek legyenek a lényeg: veteményes, napraforgó, búza, madárijesztővel; szénaboglyák és bálák különböző méretben és alakban, ezekből falrészletek is; istálló karámokkal, pajta, siló; elszórva munkagépek (traktor, kombájn és mások) különböző színben. Főépület: nagyobb, texasi stílusú, régimódi családi ház emelettel, az emeleti padlón lyukkal. Kevés fa, ritkásan. A fű egészen más színű, és mindenhol hosszabb szálú. Sáros, mocskos földút. Fehér és barna fakerítés, kőkerítés, drótkerítés.
- **Barlang** (az erdőbe, később más stílusokba is): úgy viselkedik, mint egy épület (fala, teteje, több bejárata van, belül körbe lehet futni), de sziklából, szabálytalan alakkal. Belül cseppkövek, denevérek, víz, fáklya; lehet benne generátor, láda vagy a pince lejárata.
- **További pályatípusok:** kórház (új épület az `IndoorTheme`-ben). A stílusokból később presetek készülnek. A beltéri pályák emelete még hiányzik (galéria a nagy terem fölött).
- **Többféle macska:** eltérő magassággal és képességekkel.

