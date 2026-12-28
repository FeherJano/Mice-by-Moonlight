# TODO

Ötletek későbbre. Ami kész, azt innen töröljük.

## Következő

- **Kapunyitás hangja:** amikor egy exit gate kinyílik (ezzel indul az endgame collapse), szóljon egy drasztikus jelzés, amit mindenki hall, bárhol van.
- **Az endgame collapse zenéje:** váltsa le a meccs alapzenéjét. Óraketyegés-szerű, sürgető, az idő fogytával egyre feszültebb.
- **Dev Test pálya frissítése:** kerüljön rá minden, ami az elkészülte óta új (például görgős kapu generátorral, áramra váró lámpák).
- **Tutorial pálya és leckék frissítése** az új dolgokhoz. Elsőként a kampós lecke: a leugrás csak B terv, vészhelyzetre. Kicsi az esélye (4%, `Rules.SELF_UNHOOK_CHANCE`), és minden próba sokat levesz a kampó-szakasz idejéből (`SELF_UNHOOK_COST`), de ha már senki sem jön, jobb megpróbálni, mint semmit sem tenni.
- **Perk a felálláshoz:** amivel a haldokló egér egyedül is felállhat (most csak 95%-ig tud felépülni, a többihez társ kell).

## Korábbról
- Chase mód: a két pálya (Lumber Camp, Back Yards) kipróbálása emberrel, finomítás; esetleg több pálya.
- Botok kipróbálása emberrel (nehézségi szintek: `BotSkill`). Bot az egy bot ellen a hard egér alig bírja tovább, mint az easy; a hard macska viszont kb. feleannyi idő alatt elkapja az egeret.
- Infection Tag kipróbálása emberekkel és az idők hangolása (`Rules.INFECTION_*`): botok között többnyire a macskák győznek, 7 fővel nagyjából 2 és fél perc alatt kapnak el mindenkit.
- Internetes csatlakozás kipróbálása két különböző otthoni hálózatról (`OnlineFinder`). Szigorú router (szimmetrikus NAT) mögül is mennie kell, ha a másik oldal nem az; két szigorú között csak saját közvetítő szerver vagy az Epic Online Services segítene.
- A perkek számainak hangolása emberekkel (`Rules.PERK_*`), és a közös javításé (`Rules.REPAIR_TOGETHER`).
- Statistics gomb: a főmenüből egyelőre lekerült. A lap (`StatsPage`) és a számlálás megvan, csak a gomb kell vissza.
- További valódi hangok a még generáltak helyett (gyors szekrény, hatch, kész generátor, madarak), a `tools/import_sounds.py` táblázatába. A bent lévő felvételek: `assets/sounds/CREDITS.md`. További CC0 források (a licenc az oldalukon olvasható, forrásmegjelölés nem kell):
  - opengameart.org: Meow, Mouse Imitation.
  - opengameart.org, zene: Horror Loop, Horror Cliche (feszült), The Hunt (üldözés).
  - Nem jó: Dark Ambience Loop (CC-BY / GPL). A Sonniss GDC csomagok és a Pixabay játékban használhatók, de nem CC0: a nyers fájljaik nem kerülhetnek nyilvános repóba.

## Nagyobb ötletek
- **Áttörhető fal:** a macska betöri, utána nyitva marad. Ez kell a Western Gymhez (most rendes fal van a helyén) és a Sandwich Gymhez (két áttörhető fal, köztük ablak; ehhez még hiányzik a rajz).
- **Kihívások:** például "szökj meg kampó nélkül", új kinézettel jutalomként. Még nincs eldöntve, hol és milyenek legyenek; a számok már megvannak hozzá (`PlayerStats`).
- **A pályastílusok finomítása, stílusonként:** nem csak a tárgyak adják a stílust, hanem az elrendezésük is: a szobák és folyosók kialakítása, az elágazások, hogy mi mi mellett áll. Kész: kertváros, erdő, farm, raktár. Következik a mocsár, a kastély vagy dungeon és a többi, ahogy a leírásuk megvan. A havas falu még a régi tile-kiosztást használja.
- **Barlang** (az erdőbe, később más stílusokba is): úgy viselkedik, mint egy épület (fala, teteje, több bejárata van, belül körbe lehet futni), de sziklából, szabálytalan alakkal. Belül cseppkövek, denevérek, víz, fáklya; lehet benne generátor, láda vagy a pince lejárata.
- **További pályatípusok:** kórház (új épület az `IndoorTheme`-ben). A stílusokból később presetek készülnek. A beltéri pályák emelete még hiányzik (galéria a nagy terem fölött).
- **Többféle macska:** eltérő magassággal és képességekkel.

