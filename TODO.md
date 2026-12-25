# TODO

Ötletek későbbre. Ami kész, azt innen töröljük.

## Korábbról
- Chase mód: a két pálya (Lumber Camp, Back Yards) kipróbálása emberrel, finomítás; esetleg több pálya.
- Botok kipróbálása emberrel (nehézségi szintek: `BotSkill`). Bot az egy bot ellen a hard egér alig bírja tovább, mint az easy; a hard macska viszont kb. feleannyi idő alatt elkapja az egeret.
- Infection Tag kipróbálása emberekkel és az idők hangolása (`Rules.INFECTION_*`): botok között eddig a macskák győznek, 7 fővel nagyjából 2 perc alatt mindenkit elkapnak.
- Online próba két géppel (a kódos csatlakozás is csak egy gépen volt kipróbálva, a Windows tűzfallal nem).
- További valódi hangok a még generáltak helyett (vault, gyors szekrény, hatch, kapu, generátor, varjak, madarak), a `tools/import_sounds.py` táblázatába. A bent lévő felvételek: `assets/sounds/CREDITS.md`. További CC0 források (a licenc az oldalukon olvasható, forrásmegjelölés nem kell):
  - opengameart.org: Meow, Mouse Imitation.
  - opengameart.org, zene: Horror Loop, Horror Cliche (feszült), The Hunt (üldözés).
  - Nem jó: Dark Ambience Loop (CC-BY / GPL). A Sonniss GDC csomagok és a Pixabay játékban használhatók, de nem CC0: a nyers fájljaik nem kerülhetnek nyilvános repóba.

## Nagyobb ötletek
- **Perkek:** 3-4 választható képesség oldalanként.
- **További pályatípusok:** kórház, börtön, labor, szántó, mind saját objektumokkal és elrendezéssel.
- **Többféle macska:** eltérő magassággal és képességekkel.
- **Játék az interneten port továbbítás nélkül:** relay vagy Steam networking (GodotSteam).
