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
- **Kihívások:** például "szökj meg kampó nélkül", új kinézettel jutalomként. Még nincs eldöntve, hol és milyenek legyenek; a számok már megvannak hozzá (`PlayerStats`).
- **A pályastílusok finomítása, stílusonként:** nem csak a tárgyak adják a stílust, hanem az elrendezésük is: a szobák és folyosók kialakítása, az elágazások, hogy mi mi mellett áll. A kültéri stílusok most a kertváros tile-kiosztását használják. Amelyik elem nem illik a helyre, az menjen ki.
- **További pályatípusok:** kórház (új épület az `IndoorTheme`-ben). A stílusokból később presetek készülnek. A beltéri pályák emelete még hiányzik (galéria a nagy terem fölött).
- **Többféle macska:** eltérő magassággal és képességekkel.

