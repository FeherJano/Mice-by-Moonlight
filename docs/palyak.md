# Pályák

Hogyan épül fel egy pálya, és milyen szabályokat kell betartania.

## Átlós falak

A grid minden cellája egy faltípust és egy DIAGONAL jelzőt tárol. Az átlós cella egy 45 fokban elforgatott kis négyzet, és minden átlós szomszédja felé, amelyik szintén átlós fal, egy "kar" nyúlik, így az átlós vonalak sarokról sarokra összeérnek. Ugyanezek az elforgatott dobozok adják a rajzot, az ütközést és a látást (az alacsony falak árnyékát is). Az átlós ablakon 45 fokban, merőlegesen lehet átugrani.

## Faltípusok

Minden faltípusnak három tulajdonsága van: átjárható-e, átlátszó-e, és milyen magas (1 alacsony, 2 közepes, 3 magas). Minden fal olyan vastag, amilyen az anyagához illik (`WallKind.THICKNESS`, pixelben; egy cella 16): tégla, gerenda, sövény és búza 16, belső fal 10, deszkakerítés és függöny 8, kiteregetett ruha 7, üveg, léckerítés és korlát 6. A vékony fal a cellája közepén áll, a vége pedig odaér ahhoz, amibe belefut; a hozzá támasztott szekrény, láda, kampó is odacsúszik. A fal színe a kategóriáját mutatja: szürke/barna/vörös a tömör, zöld az átjárható, kék az átlátszó, de nem átjárható, sárga a vaultolható.

## Átjárható falak (`SoftWalls`)

A sövényen, búzán, kiteregetett ruhán, függönyön és bokron át lehet menni, de átlátni alig: a tiszta látás az első ilyen falnál véget ér, és mögötte fix távolságig, 8 celláig (`SoftWalls.SEE_THROUGH`) csak apró foszlányok látszanak, hátrafelé egyre kevesebb (a terület 30, 17, majd 8%-a). Minden további ilyen fal csökkenti ezt a távolságot (`SoftWalls.FURTHER`): két-három sor búza mögött már semmi nem látszik. A foszlányok helye a pályán rögzített (minden gépen ugyanaz). Aki ilyen fal mögött van, abból csak a foszlányokba eső rész látszik (a köd alá rajzolódik); a `Sight.can_see()` ugyanezekből számol, és akkor látja, ha legalább 8%-a kilátszik (`SoftWalls.LEAST_SHARE`). Aki egy ilyen falban áll, mindkét oldalra tisztán kilát; a bokor közepéből viszont csak foszlányokban, ahogy befelé is: tisztán legfeljebb `SoftWalls.DEEP` (kb. egy cella) mélyen látni bele vagy benne, csak a legszéléről látni ki. A tüskés bozótos (`THICKET`) ugyanígy látszik át, de bemenni nem lehet. A nézőnél alacsonyabb ilyen fal fölött át lehet nézni, mint bármelyik alacsony fal fölött.

## Átlátszó, de tömör falak

Üveg és léckerítés csak röviden szerepel: egy fal kisebb részén, épületszintenként legfeljebb két helyen üveg, és egyben legfeljebb kb. 5 cella. (Kivétel a beltéri börtönpálya: ott minden cella eleje rövid rács.)

## Túl szűk rések (`TightGaps`)

Két fal vagy tárgy között vagy átfér egy karakter (12,8 pixel széles), vagy nincs köztük átjárónak látszó rés. A pályaépítők a ferde és szabálytalan dolgok körül egy cellát szabadon hagynak (`MapCanvas.keep_ring()`), semmit nem tesznek ferde fal mellé félútra, és belső fal nem végződik ajtónyílásban. A `TightGaps.find()` megkeresi egy kész pályán, ami mégis maradt. Teszt: `tests/tight_gaps_test.gd` (a rövid átlátszó falakat is nézi).

## Mozgás

Ahol valaki átmegy egy áthatolható falon vagy bokron, az a járás irányába hajlik, utána visszaleng (`SoftSway`, shaderrel). Csak látvány, és csak annál, akit az adott gép lát: a rejtőzőt nem árulja el.

## Élővilág és apróságok

A stílusok hangulatát a `MapLife` adja: tábortűz, égő hordó, gyertyák, lámpások, pislákoló neoncső, szikrázó vezeték, huzatban csapkodó spaletta, gőz és füst, forgó jelzőfény, ventilátor árnyéka, színes égősorok, körhinta, színpadi fények, a börtönudvar pásztázó fénye, hóesés, pelyva, konfetti, pernye. Mind csak látvány és halk hang: nincs teste, nem megy át a hálózaton, a botok és a szabályok nem tudnak róla. A helyüket a pálya adja (`ON_THINGS`: melyik nagy tárgyon mi van, `ON_WALLS`: mi lóg a falakon), vagy a téma kéri (`MapGenerator.decor`). A lámpák, a tűz és a kandalló fényt vetnek a földre, amit a falak elvágnak: a tűz szabálytalanul pulzál, a lámpa lehet stabil, vibráló vagy zárlatos. Csak az kerülhet egy helyre, ami oda való: hideg fényű neoncső az épületpályákon van, elszakadt vezeték a raktárban, a garázsban és a roncstelepen. A farmon tyúkok, a barlangban denevérek is élnek (`Critter`); havas pályán nincs béka, tücsök, lepke. Ami a (nem látható) plafonról lóg, vagyis a mennyezeti lámpa (`CEILING_LAMPS`), a ventilátor, a generátorral felgyújtott lámpa burája, az halovány (`FAINT`), és a karakterek fölé rajzolódik (`Thing.is_overhead()`, `FogOfWar.OVERHEAD`), ugyanígy a falon lógó táblák, de azok nem haloványak. Ami nem látszik, az a köd alatt marad. Scenario: `overhead`.

Minden pályán élnek apróságok (`Ambience`, `Critter`): csipegető madarak, békák és vízgyűrűk a tónál, tücskök és szentjánosbogarak a sövénynél, hulló levelek és néha egy bagoly a fáknál, molyok az oszlopoknál, legyek a kampóknál, hangyák, bogarak, pókok és csöpögés a házakban, papírlapok az úton, időnként széllökés, a tanyán kapirgáló tyúkok (el lehet őket terelni, de a tárgyakat és a falakat megkerülik). Csak díszítés: nincs testük, nem takarnak, a botok és a szabályok nem tudnak róluk, a hálózaton nem mennek át. A köd alatt vannak (a bagoly szeme csak akkor látszik, ha a fája is), és csak attól ijednek meg, akit az adott gép lát, így rejtőzőt nem árulnak el. A hangjuk halk és csak közelről hallatszik; a Settings / World sounds kapcsolóval halkítható vagy kikapcsolható.

## A macska mozdulatai

Átugráskor feltámaszkodik, felpattan, egy pillanatra megül a párkányon, lenéz és átfolyik a túloldalra. Az ütés jobbról balra húz, karmolásnyomokkal; a hosszan nyomott támadás kétmancsos ugrás. Találat után a mancsát nyalja, mellé ütés után a fejét rázza (`PlayerCharacter.aftermath`), kábultan ülve szédül, a végén megrázza magát. Az idők és a hatótáv nem változtak.

## A véletlen pályák alakja

A véletlen pályák többsége nem téglalap (`MapShape`, `map_shape.gd`): a befoglaló téglalapból sarkok, lépcsős sarkok és oldalak darabjai hiányoznak, így lesz belőle L, T, U, Z vagy cikcakos forma. Nagyjából minden hetedik marad téglalap (`PLAIN`). A játéktér ugyanakkora, mint a téglalap alakú pályáké (kb. 10% eltéréssel, ritkán többel), sehol nem keskenyebb 60 cellánál (raktárban és beltéren két tile-nál), egybefügg, és mind a négy oldalig kiér. A presetek a hozzájuk kitalált alakot tartják meg.

- **Kertváros, erdő, farm:** fél tile-os (20 cellás) rácson vágja ki a pályatípus (`MapTheme.cut_out()`), miután tudja, mi hol lesz: az utcák teljes szélességükben maradnak, a farm udvara és a tó sosem vágódik el, az ösvények megkerülik a sarkokat (`MapShape.way()`). A maradékot `MapShape.parts()` osztja téglalapokra, ezeket tölti fel a típus.
- **Havas falu, roncstelep és a többi stílus, beltér, raktár:** tile-okból épül (`MapShape.rows()`), a hiányzó tile a sorokban `.`.
- Ami kimarad, az `MapGenerator.outside`: tömör, oda semmi nem kerül, a szélén a pálya fala áll (`MapEdge`). Kapu a belső éleken is lehet.
- Teszt: `map_shape`.

## Támasz

Átjárható fal és üveg semmihez nem lehet támasz: nem kerül hozzá szekrény, láda, kampó, lépcső, és nincs benne ablak, kerítésrés vagy raklap (`WallKind.is_support()`). A `tests/soft_walls_test.gd` ellenőrzi ezt a fix és több véletlen pályán, meg azt is, hogy 1-5 soron át mennyi látszik.

| Fal | Átjárható | Átlátszó | Magasság |
|---|---|---|---|
| téglafal (ház külső fala) | nem | nem | 3 |
| belső fal | nem | nem | 2 |
| fakerítés | nem | nem | 2 |
| fészer, polc | nem | nem | 2 |
| fa | nem | nem | 3 |
| autó, bútor, padok, ládák | nem | nem | 1 |
| domb (a pereme) | csak a feljáróján | nem (a tetejéről igen) | 2 |
| alacsony szikla, farakás | nem | nem | 1 |
| szikla | nem | nem | 2 |
| szekrény (locker), generátor | nem | nem | 3, 2 |
| sövény | igen | foszlányokban | 2 |
| magas sövény | igen | foszlányokban | 3 |
| búza | igen | foszlányokban | 2 |
| kiteregetett ruha | igen | foszlányokban | 2 |
| bokor | igen | foszlányokban | 2 |
| tüskés bozótos | nem | foszlányokban | 2 |
| függöny (ajtóban, szobában) | igen | foszlányokban | 3 |
| léckerítés | nem | igen | 1 |
| üveg (emeleti ablakok) | nem | igen | 3 |
| víz (medence, tó) | nem | igen | 1 |
| ablak, kerítésrés (vault) | nem, Space-szel átugorható | nem (átlátni fölötte) | 1 |

## A magasság jelzése (`WallHeights`)

Minden, ami takar vagy fal, árnyékot vet jobbra lefelé (a fény a sprite-okon is balról fentről jön): minél magasabb, annál hosszabbat és sötétebbet. A közepes és magas falak árnyékos oldalán sötétebb sáv a homlokzat, a magason szélesebb; az alacsony falnak ehelyett világos pereme van a fény felől. A sáv a falon belül van, így a fal továbbra is ott ütközik, ahol látszik. Az árnyék csak rajz, a rejtőzést a köd árnyékai mutatják. Az egész pálya árnyéka egyetlen kép, a pálya betöltésekor készül, játék közben nem lassít. Teszt: `tests/wall_heights_test.gd`.

## Dombok (`MapHill`)

Kicsi, füves, blokkokból álló emelkedő, 2 magas (mint egy álló karakter), egy feljáróval, vagy kettővel két szemközti oldalon (`ramps`; 4 cella széles, 3 hosszú, rönklépcsős földút, két oldalán kövekkel). Alulról a pereme szikla: csak a feljárón lehet felmenni (`WorldMap.CLIFF_LAYER`), fentről bárhol le lehet lépni (esés, lásd lent). A domb a talajról úgy takar, mint egy közepes fal. A tetejére alulról (és a feljáróról) nem látni: sötétszürke fátyol fedi (`MapHill.draw_veil()`), de ami rajta áll és fölé magasodik (generátor, kampó, láda, szikla, bokor, karakter), az a rendes színeivel látszik. Aki fent áll, egy szinttel magasabbról néz (átlát a közepes falak, fakerítések, sziklák fölött, a téglafalon nem). A dombon álló dolgok is egy szinttel magasabbnak számítanak (`MapHill.LIFT`), így egy szikla vagy bokor a tetején elvágja a rálátást, lentről is. A botok a feljárón mennek fel, lefelé csak akkor ugranak le, ha a megtántorodással együtt is gyorsabb. A dombok pályajelenetek (`maps/hills/`: `generator`, `hook`, `chest`, `two_ways_hook`, `two_ways_generator`), mindegyiken van valami; minden pályán van legalább egy.

## Esés (`Rules.fall_time()`)

Az emeletről a zuhanás `Rules.FALL_TIME` (0,6 másodperc) ideig tart, egyre gyorsulva. A karakter helye már ekkor a földszinten van, csak a rajza van fölötte (`PlayerCharacter._step_fall()`): kapálózik ("fall" póz), nagyobbnak látszik, és az árnyéka becsúszik alá; közben nem lehet megütni. Akinek a szemével nézzük, annál az elhagyott emelet képe megmarad (`LevelWindow._pass_by()`): a zuhanással együtt megnő, elhalad és elhalványul, a kamera pedig lassan a helyére úszik. Csak az látszik belőle, amit az emeleten is látott. Földet éréskor por száll fel, és megrázkódik a kép. Scenario: `plunge` (`--shot`-tal képsor), `falls`.

Aki leesik vagy leugrik valahonnan, a földet érés után megtántorodik, és addig nem mozoghat. Az idő a DBD értékeit követi (ott a túlélőknél 1,25 méternél 0,5 másodperc, onnan egyenletesen nő 5 méterig, ahol 2 másodperc a legtöbb; a gyilkosnál nincs ilyen): egy falmagasság 1,25 méter, a domb 2, az emelet 4 magas. Nálunk az egér ennek a felét kapja: dombról lelépve 0,5, emeletről leesve 1 másodpercig áll, a macska 0,1 és 0,2 másodpercig.

## Pályák: presetek

A pálya 16x16 méteres tile-okból áll (a sebességarányunkkal 40x40 cella). Hét preset van játékban (`MapLayouts.LAYOUTS`), mindegyik állandó hely: az utcák, házak, táborok, fák, vaultok és raklapok minden meccsen ugyanott vannak, így meg lehet tanulni őket. Csak a generátorok (a házakban és a stégen álló kivételével), a kampók, a ládák, a kapuk és a hatch helye változik (`MapTheme.place_by_match()`).

Egy presetet ugyanaz a téma épít, mint a stílusát, csak a "plan" kulcsa rögzíti, melyik az a hely. Másik helyet a `generate(1, 0, preset, {"plan": n})` hívással lehet nézegetni.

- **Mouser's Dwelling** (`WoodlandTheme`): erdészház, mellette rönkfalú shack a pincével, középen egy sor faház, mellette farakodó, keleten sátortábor egy tó partján stéggel; ösvények kötik össze őket, köztük erdő.
- **Pawdonfield** (`NeighborhoodTheme`): kereszteződés, az utcák mentén kilenc családi ház kertekkel, több emelettel, egy pincével, egy alagsorral, és a sarkon egy park játszótérrel.
- **Coldwhisker Farm** (`FarmTheme`): középen a nagy, fehér, emeletes farmház (`LOG_HOUSES["homestead"]`), a bejárata dél felé, az út felé néz. Van benne társalgó (egy nagy és két kisebb bőrkanapé a szőnyeg körül, kandalló, zongora), dolgozószoba, ebédlő, konyha, kamra, az emeleten négy nagy, egymástól különböző szoba: hálószoba baldachinos ággyal és káddal, biliárdszoba, festőműterem távcsővel, játszószoba kisvasúttal. Az emeletről sok helyen le lehet jutni: három lyuk (sosem a bejárat fölött), két kidőlt faldarab, ahol egyszerűen ki lehet lépni, és két átugorható ablak. Körben a szántók között áll a többi épület (`_outlying()`): pajták, istálló, karámok, fészer, silók; a nagyobb pajtákban és az istállóban raklap és ablak is van, a karámokon raklap és átugrató. Az egyik sarokban a shack, alatta a pincével. A presetben a `"farmhouse": "middle"` és a `"shack": "corner"` kéri ezt az elrendezést.
- **Gideon Mouse Plant** (`WarehouseTheme`): kétszintes, gyanús raktár, udvar nélkül. Szintenként 4x4 blokk, a Gideon Meat Plant alaprajza szerint: a `MeatPlant` (`meat_plant.gd`) blokkonként leírja, mi hol áll, ezért a berendezése, az öt lépcsője és a négy lyuka mindig ugyanott van (a rakatok fajtája, a ládák, szekrények, apróságok helye változik). Középen mindkét szinten nagy nyitott csarnok; nyugaton és keleten egy-egy garázs teherautókkal, mögötte egy nagyobb kiugró szobában a kijárat, délkeleten az iroda is kiugrik. Lent vegyszerek, drog labor, polcok, hűtő, gépterem falakkal, hús, a sarokban a zuhanyzó, annak is a pálya közepe felé eső sarkában a pincelejárat (`MeatPlant.BASEMENT`); fent kazánok, elektronika, csomagoló, porta, műhely, irodák.
- **Purry's Memorial Institute** (`HospitalTheme`): elhagyott elmegyógyintézet, a Lery's Memorial (Treatment Theatre) alaprajza szerint: egy szint, körben széles folyosó, három oszlopnyi szoba. Középen a nyolcszögű csarnok egy nagy villanyszékkel, körülötte műtő, labor, röntgen, zuhanyzó, konyha (itt a pincelejárat), kezelő, kórtermek; alul középen a kárpitozott rész: a könyvtár, körülötte gyógyszertár, hullakamra, iroda, dolgozószoba. A két kijárat jobbra fent és balra lent van, mindkettő előtt váróterem.
- **Mousewich Elementary School** (`SchoolTheme`): elhagyott iskola két szinten, középen nyitott udvarral óratoronnyal, sövényekkel, száraz szökőkúttal; az udvar fölött nincs emelet. Lent északnyugaton a fordulós lépcső, a tövéből indul tovább lefelé a pincelépcső, mellette a tanári és a raktár; északkeleten az aula, a beszakadt mennyezetén fel lehet sétálni a fenti könyvtárba; délnyugaton a mosdó, mellette kiugró lépcsőház; délkeleten a negyedik lépcső; nyugaton tanári és iroda, keleten két tanterem, délen porta és gyengélkedő. A két kijárat északon és délen, a bejárati csarnokok mögött van. Fent négy tanterem, kémialabor, könyvtár, zeneterem, öltöző; a déli bejárat fölött hiányzik a padló.
- **Pawkins National Laboratory** (`LaboratoryTheme`): titkos labor a föld alatt, az Underground Complex (Hawkins) alaprajza szerint: három oszlopnyi, levágott sarkú labor széles folyosókkal. Nyugaton vegyészet, gépterem, szerverek, keleten orvosi szoba, biológia, egérlabor, középen az irodák és a nagy víztartályos labor, itt a pincelejárat. Északon középen a megfigyelőszoba, két oldalán egy-egy fémlépcső a fenti kihallgatóhoz, kárpitozott cellához és irattárhoz. Délen a vezérlőn át a hasadék csarnoka: középen a keretbe fogott hasadék, a túlsó fal mentén galéria, saját lépcsővel. A két kijárat nyugaton és keleten kiugró kamrában van.

A pincék padlója mindenhol piszkos kő (`cellar_floor`, rajta por, nedves folt, repedés: `GroundCover`), állat nem él bennük. A lépcsők anyaga a házé: rönkházban sötét fa, téglaházban fa, a csarnokokban és a tűzlépcsőkön fém, középületben és a szabadban kő (`WorldMap._prepare_stairs_materials()`).

## Pályajelenetek (MapScene, a Godot szerkesztőjében)

Egy pálya része (épület, tile-szerkezet, akár egy egész kis pálya) Godot-jelenetként is elkészíthető, ASCII-rajz helyett. A jelenet gyökere egy `MapScene` (mérete cellában, a beltéri padló téglalapja), a gyerekei pixelben, a bal felső saroktól (16 px egy cella; a szerkesztő rácsillesztését érdemes 8 vagy 16 px-re állítani):
- `MapWall`: fal egy vonal mentén (Line2D: a pontjai a szerkesztőben húzhatók), bármilyen szögben, a fajtájához tartozó vastagsággal (a `width` magától beáll). A szerkesztőben a fajtája mintájával látszik. Ha cellák közepén fut, egyenesen vagy 45 fokban, falcellák lesznek belőle (így az ablakok és raklapok működnek benne); minden más szabad fal lesz.
- `MapPiece`: tárgy (generátor, szekrény, láda, kampó, négyágú kampó, oszlop, ablak, kerítésrés, raklap, kapukapcsoló, hatch). Cella közepén (a generátor a négy cellája közös sarkán), elforgatás nélkül cellák szerint kerül le, és a pálya dönti el, merre néz (a szabad padló felé). Bárhol máshol, bármilyen szögben elforgatva, vagy az `exact` bekapcsolva pontosan ott és úgy áll, ahogy a jelenetben (0 fok = a képernyő alja felé néz). Ablak, kerítésrés és raklap cellák szerint egy falcellára, illetve a rés minden cellájára kerül; szabadon (elforgatva vagy a cellákról kimozdítva) egyetlen csomópont a teljes nyílás (ablak és kerítésrés két, raklap három cella hosszú): egy cellányi távolságon belül ráigazodik a fal vonalára és szögére, és a fal helyet hagy neki. A kapcsoló és a hatch mindig cellák szerint megy.
- `MapArea`: tereptömb (szikla, alacsony szikla, víz, bokor, farakás, fészer, bútor, autó, fa, domb, kijárati kapu) a bal felső sarkától, `size` cellányi. Cellasarkon, elforgatás nélkül cellák lesznek belőle; máshol vagy elforgatva szabadon áll (például egy ferdén parkoló autó). A domb feljárója a csomópont alsó oldalán van (`ramps` 2: a szemközti oldalon is), negyedfordulatokkal forgatható; ami a jelenetben utána jön és rajta áll, az a tetejére kerül.
- `MapTerrain`: terep saját körvonallal (Polygon2D: a pontjai a szerkesztőben húzhatók): szabálytalan szikla, tó, bokros. Ott állít meg és ott takar, ahol látszik.
- `MapStairs`: egyenes lépcső, a pozíciója az alsó végének közepe, 0 fokban felfelé megy (`length` cella; `leads_to`: emelet vagy pince). Körben hagyni kell egy szabad cellát a korlátnak (fal mellett a falhoz csúszik). Elforgatva vagy a cellákról elmozdítva pontosan ott és úgy épül meg, ahogy áll (`MapCanvas.free_stairs()`), falhoz csúszás nélkül.
- `MapMarker`: hely, ahol generátor vagy kampó lehet; egy meccs ezek közül csak néhányat használ, véletlenül, de a pályán elosztva. Cella szerint vagy szabadon, mint a `MapPiece`.
- Egy gyerek `MapScene`, `level` = upper: a fölötte lévő emelet, ugyanazokkal a koordinátákkal (a szerkesztőben bekapcsolva látszik).

A `MapCanvas.stamp_scene()` teszi rá a jelenetet az épülő pályára (visszaadja a lépcsőit a szintek kéréséhez). A meglévő ASCII-alaprajzok átalakíthatók: `godot --headless --path . --script tools/plan_to_scene.gd -- SCRIPT KONSTANS KI.tscn [--upper=KONSTANS] [--indoor=x,y,w,h] [--upper-indoor=x,y,w,h] [--stairs=upper|basement]`. A Test map már így készül (`maps/test/`: `ground.tscn` az egész földszint a két szabad fallal, `shack.tscn` a pincelépcsővel, `house.tscn` a lépcsővel és az emelettel), és cellára pontosan ugyanazt a pályát adja, mint az ASCII-változata.

## Test map

(`TestTheme`, `MapLayouts.TEST_LAYOUT`, `--map=test`): kicsi, kézzel rajzolt pálya (2x2 tile, 80x80 cella) minden elemből egy-egy példánnyal. Rajta van minden fal- és tereptípus (tégla, belső fal, gerendafal, ablak, deszka- és léckerítés átugorható réssel, sövény, magas sövény, bokor, függöny, üveg, víz, két autó, fészer, kis és nagy fa, bútor, szikla, alacsony szikla, farakás, oszlopok, átlós tégla- és deszkafal); raklap ajtóban, sziklák, alacsony sziklák és farakások között, kerítésben és téglafalban; négy sor búza, ruhaszárító és kétféle sövény egymás alatt; generátor házban, nyílt terepen (4 oldallal) és fal mellett; kampó tégla-, gerenda- és deszkafal mellett és szabadon állva (a pincében a négyágú); szekrények egyesével és egymás mellett; ládák; mindkét kijárati kapu és a hatch; egy kétszintes ház lépcsővel (fent üveg, függöny és kiugrásra való ablak) és egy fészer lépcsővel a pincébe; egy kis domb két feljáróval, rajta generátor és bokor. Szabadon, a rácstól függetlenül áll rajta: egy 45 fokban elforgatott generátor, a ferde téglafalhoz simulva egy szekrény, egy láda és egy kampó, egy ferdén parkoló autó, egy tó, egy szikla, alacsony sziklák és egy bokros; ablak a szabadon álló és a cellákból rakott átlós téglafalban, valamint egy ferde deszkakerítés kerítésréssel és raklappal.

## Nyolc irány

A pályaelemek szabadon, a cellarácstól függetlenül helyezhetők el, de látványban minden a 8 égtáj egyike felé áll: a falak, a terep élei, a tárgyak és a lépcsők iránya mindig 45 fok többszöröse. A rendszer más szöget is tudna, a pályákon nem használjuk. Ezt a `tests/eight_directions_test.gd` ellenőrzi a fix és néhány véletlen pályán (`godot --headless --path . --script tests/eight_directions_test.gd`).

## Kertváros

(`NeighborhoodTheme`; a menüben "Random" és a "Suburb" stílus.) Utcák járdával szelik át (egyenes, kanyar, elágazás, nagy pályán két párhuzamos; `MapLayouts.STREET_SHAPES`; az egész terv bármelyik irányba fordulhat, a kanyar egy darab íves út), mellettük telkek: előkert ösvénnyel és postaládával, családi ház, hátsó kert.

- **Házak:** kézzel rajzolt alaprajzok (`HOUSES`), tükrözve és az utca felé fordítva: terasz, előszoba, konyha, étkező, nappali, néhol mosókonyha hátsó ajtóval vagy garázs. Van emelet (`UPPER`: hálószobák, fürdő, néhol lyukas padló, ahol le lehet ugrani) vagy pince (polcok, dobozok, mosókonyha); ha nincs emelet, a földszinten van hálószoba. Generátor az emeletre és a pincébe is kerülhet. A lépcső és a korlátja a helyiség anyagából van (fa, kő, fém), a ház falai kívülről többféle színűek (`MapGenerator` "coats").
- **Kertek:** kutyaház, fészer, pavilon, játszótér, különálló garázs, amelytől felhajtó megy az útig; fehér kerítések, sövények, kis fák, letaposható virág- és zöldségágyások.
- **Burkolatok:** a járda pályánként kőlap vagy téglaminta (`PAVEMENTS`), a felhajtó házanként beton, foltozott aszfalt, tégla, kavics vagy macskakő (`DRIVES`), hogy a kettő sose legyen egyforma. A terasz padlója a korlátig és a korlát közeiben is végigér.
- **Lyukas emelet:** a lyuk bármelyik emeleti szobában lehet, nem csak a bejárat fölött, és egy házban több is, mindegyik másik szobában (`_with_holes()`: körben marad padló, távol az ajtóktól és a lépcsőtől, alatta szoba van, nem fal, és nem a bejárat előtti rész). A befalazott emeleti ablakok egyike néha kidőlt faldarab (`BROKEN_OUT`), ott ki lehet lépni a semmibe. A farmházak emelete mindig lyukas, a többi háznál esély van rá. Törött deszkaszél, repedések, sötét mélység, és a földszinten alatta törmelék (`_around_hole()`).
- **Parkok és loopok:** a telkek között uszoda, virágoskert, konyhakert, játszótér vagy szökőkút (a "landmark"), és a nagy loopok (lásd a Maze tile-okat). A hátsó kertekbe és ahol a nagy nem fér el, kis szabadon álló falak kerülnek vaulttal, raklappal (`GYMS`). A raklapok számát a végén `_top_up_pallets()` egészíti ki.
- **Kevés vault, több raklap:** egy ház egy szintjén egy ablakon lehet kiugrani, ritkán kettőn, többön soha (`_with_few_vaults()`: a többi ablakot befalazza); marad két-három sima kijárat, és egy-két belső ajtóban raklap áll (`_with_pallets()`). A pálya többi részén legfeljebb 0,65 vault jut egy raklapra (`_thin_vaults()`, `VAULTS_A_PALLET`).
- Mindez lehetőség, nem kötelező: hogy hol mi van, minden pályán újra eldől.
- A dobozokból, ládákból és hordókból több rajz van (`HEAPS` a `tools/suburb_sprites.py`-ban): a pálya csak annyit kér, hogy `cartons`, `carton` vagy `barrel`, a `MapGenerator.add_thing()` választ közülük, egymás után sosem kétszer ugyanazt.
- A tárgyak képei a `tools/suburb_sprites.py`-ban; új tárgy: egy sor ott, a helye a témában (`MapGenerator.add_thing()`).

## Maze tile-ok

(`MazeTiles`, `scripts/map/themes/maze_tiles.gd`; a kertvárosban és az erdőben.) A nagy loopok a DBD tile-jait követik, a felhasználó rajzai után; 2 méter ott 3 1/3 cella nálunk, a raklapok rése mindig három cella. Húsz van: Long és Short Wall Gym, ezek három Impostor változata, a két 4-Lane Walls, T-L Walls, Pallet Gym, Trash Pile Gym, a két Labyrinth (Wolfpack, Lone Wolf), a két Locker Gym, Double Window Gym, a két Variant Gym (Y és C), a két Small-Wall Gym és a Western Gym (az áttörhető fala itt rendes fal).

- Minden tile négyfelé fordulhat, tükröződhet, és 40% eséllyel (`SLANTED_GYMS`) 45 fokban áll. Falaik deszkából vagy téglából, az erdőben rönkből vannak. Egy fajta addig nem ismétlődik, amíg a többi sorra nem került.
- A rajzokon jelölt helyekre szekrény és hook mindig kerül, generátor csak néha (`GENERATORS_IN_LOOPS`: pályánként legfeljebb három).
- A kicsi kertvárosban nem mindig van hely nagy loopnak.

## Erdő

(`WoodlandTheme`; "Forest" stílus, index -35.) A kertváros eszközeire épül, de utcák helyett kitaposott ösvények kötnek össze tisztásokat, minden mást fák töltenek ki.

- **Tábor:** sátrak vagy faházak a tábortűz körül, vagy faházak egy sorban, ülőrönkökkel és fáklyákkal. Ha a pálya szélén van, mellette tó lehet: a víz a pálya szélén túl is folytatódik, stég nyúlik be rajta (állhat rajta generátor), mellette csónakok, kenuk, sás és tavirózsa.
- **Erdészház**: egy vadász lakja. Nagy terem kandallóval, medvebőrrel, rönkasztallal, puskákkal és agancsokkal, egy műhely kifeszített bőrrel, egy szoba szőrmés ággyal, majdnem négyzet alaprajzon, tornáccal; konyha és modern holmi nincs benne.
- **Shack** rönkfallal (lásd a Szinteket), **maze tile-ok** a tisztásokon, **farakodó** egymás mellé halmozott rönkökkel, tüzifatárolóval és favágó tönkkel, **útjelző táblák**, dombok, sziklák, bozótos, kidőlt és feldarabolt fák, és ugyanazok a szabadon álló loopok, mint a kertvárosban.
- **Nyílt tisztások** (`MapGenerator.meadows`, `MEADOWS_A_TILE`, `MEADOW_SIZES`): 20-24 cella széles, lekerekített terek, ahol semmi nem állja el az utat vagy a kilátást, csak fű, avar és ösvény van; két tisztás között legalább 10 cella takarás marad. A többi hely sem zsúfolt: egy részen egy dolog áll (bozótos, loop, domb, kunyhó, sziklák vagy csak fák), a loop mellé csak néha kerül más. A kertvárosban egy ilyen gyep lehet, ahol marad hely, a pálya sarkain kívül; a csupasz sarkokba viszont fészer, pavilon, játszótér, virágágyás és hasonlók kerülnek (`_fill_corners()`). A shack az erdészházzal átellenben áll (`_far_from()`), a nagy maze tile-ok egymástól távol (`BETWEEN_MAZES`).
- **Üres foltok** (`_fill_wastes()`, `WASTE`): ahol a legközelebbi tárgy vagy fal 10,5 cellánál messzebb lenne, oda kerül valami (loop, raklap két szikla közt, kidőlt fa, szikla, fa), hogy sehol ne legyen üres a képernyő. A teszt 14 (kertvárosban, az utcák miatt 16,5) cellánál többet nem enged.
- **Fák:** tölgy, juhar, fűz, fenyő, nyír és kiszáradt fa, több méretben, fajtánként ligetekben. A kiszáradt fa ágai (és az utcai lámpa karja) a karakterek fölé rajzolódnak, alá lehet sétálni, csak a törzse áll útban. Ugyanígy a kampók gerendája alá is be lehet állni, minden pályán; amíg egy kampóra akasztanak, vagy lóg rajta valaki, addig ő látszik felül (`MatchObjects.hooks_in_use()`). **Bokrok:** ötféle, kicsik (2-4 cella), és nagyjából harmaduk áthatolhatatlan tüskés bozótos. A képeik a `tools/nature_sprites.py`-ban.

## Farm

(`FarmTheme`, `scripts/map/themes/farm_theme.gd`; index -32. Az erdő eszközeire épül.) A szántóföldek a lényeg: egy sáros út szeli át a pályát (tócsák, keréknyomok), és földutak, kisebb füves mezsgyék osztják parcellákra (`_divide()`, `_split()`).

- **Parcellák** (`PARCELS`): búza, kukorica, napraforgó, tarló, veteményes, legelő. Az első néhány minden pályán megvan (`ALWAYS`). A termés egy cella széles sorokban áll, köztük két cella járható, a sorokban rések (`CROPS`): át lehet menni rajta, és eltakar. A vetés utoljára történik (`_sow()`), mindent körbenő, ami addig odakerült; a búza egy része lehet már learatva. A növények felülnézeti képek (`SoftWalls._plants()`).
- **Tanya** az út mellett (`_farmyard()`): fehér deszkás farmház (`LOG_HOUSES["ranch"]`) széles tornáccal, vaskályhás konyhával, kandallós nappalival, foltvarrott takarós ágyakkal; mindig van emelete, a padlóján legalább egy lyukkal. Mellette piros pajta két nagy kapuval, istálló négy bokszal, silók, tyúkól, budi, kút, traktor.
- **A földeken:** madárijesztők, kombájnok, traktorok, ekék és más gépek több színben, kazlak és tízféle bála. A kis loopok és a maze tile-ok fala szénabálából, deszkából vagy terméskőből van, a parcellák szélén fa-, kő- és rövid drótkerítés áll, sokban raklappal; a legelőn karám.
- A fű mindenhol hosszú szálú és sárgás. Fa kevés van, csak a legelőkön és a tanyán.
- A pince a shack vagy a farmház alatt van, mint az erdőben.

## Talaj és víz

- **Talaj (`MapGround`):** fű, avar és föld foltokban keverve, az arányuk stílusonként más (`LOOKS`); az ösvények "trail" fajtájú padlók.
- **Aljnövényzet (`GroundCover`):** fűcsomók, levelek, ágak, virágok, kavicsok, gombák, páfrányok. Csak látvány.
- **Víz (`MapWater`):** a parton világos, beljebb sötét, mozgó hullámokkal és partmenti habbal.

## Többi kültéri stílus

(`StyleTheme`; a tile-jaik kiosztása még a régi kertvárosé, `SuburbTheme`.) Saját földjük, fáik, falaik, tárgyaik, sziklafaluk és szerkezeteik vannak. A szabályok ugyanazokat a falfajtákat látják: egy sátor vagy egy stand "shed", egy traktor "car". Az indexük -30-tól -35-ig (a farm és az erdő is köztük van) (`MapLayouts.STYLED`).

| Stílus | Ami csak ott van | A lobbyban |
|---|---|---|
| Snowy village | rönkházak, jégkunyhók, hóerőd, befagyott tavak, hóemberek, szánok, hókotró, behavazott autók | igen |
| Summer camp | faházak, sátrak, tábortűz ülőrönkökkel (minden táborban van), kenuk, piknikasztalok, barlang két teremmel | nem |
| Fair | standok sorokban, színpad (domb) a padsorok előtt, körhinta, büfékocsi, lufik, zászlófüzérek | nem |
| Junkyard | roncsok és bálázott autók sorai, daru, busz, gumi- és hulladékhalmok, égő olajoshordó | nem |

- A lobby választéka a `MapGenerator.OUTDOOR_STYLES` és `INDOOR_STYLES`; az "Any" is csak ezekből húz. A többi stílus a dev menüből indítható.
- Minden kültéri pályán van beltéri rész is.
- Új stílus: egy sor a `STYLES`-ban ("theme", ha saját pályaépítője van), a képei a `tools/outdoor_sprites.py`-ban, a neve az `OUTDOOR_STYLES`-ban és a `MatchSetup.OPTIONS`-ban, a leírása a `Tips.STYLES`-ban, az apróságai a `MapLife` tábláiban.

## Beltéri pályák

(`IndoorTheme`; a menüben "Random", "Setting: Indoor" és a "Style" beállítás; "Setting: Any" mellett a véletlen pályák 40%-a). A raktárnak, a kórháznak és az iskolának saját építője van (lásd lent), a többi közös: az egész pálya egyetlen épület belseje, egy udvarral (nagy pályán kettővel) a szabad ég alatt: ott fák, sövények, saját talaj és az épülethez illő tárgyak vannak (`YARDS`). Máshol nincs fű, fa, sövény, domb sehol; a pálya széle az épület külső fala belülről, enyhén felülről, perspektívában (`MapEdge`): ahogy a kamera mozog, a fal szélesebbnek vagy keskenyebbnek látszik, és az ablakok a képernyő közepétől kifelé dőlnek; a sarkokban a két fal egy élben találkozik, és az ablakok közül egyet sem vág el sarok; fölfelé sötétbe vész. Hétféle épület van, a lobbyban öt (raktár, kórház, labor, iskola, börtön: `MapGenerator.INDOOR_STYLES`) (`IndoorTheme.BUILDINGS`, a pályák indexe -20-tól -26-ig, `MapLayouts.INDOOR`):

| Épület | Helyiségek | Nagy terem |
|---|---|---|
| Parking garage (mélygarázs) | parkolóhelyek, műhely, raktárszobák, irodák | parkoló |
| Apartment house (társasház) | lakások (nappali, háló, konyha, fürdő), mosókonyha, társalgó | előcsarnok |
| Prison (börtön) | cellasorok, ebédlő, zuhanyzó, raktár, őrszobák | cellák négy sorban, a középsők egymásnak háttal |

- **Alaprajz:** a pálya alakja véletlen (`MapShape`, lásd "A véletlen pályák alakja"), a nagysága a `MapLayouts.INDOOR_SHAPES` szerint; egy tile egy helyiségtömb (`t`), a négy `M` együtt a nagy terem, az `S` tömbben van a pincelépcső, az `o` egy kiszélesedő tér. A tömbök között folyosók futnak, de egy részük kiér a külső falig, vagy közös fala van a szomszédjával.
- **Sorrend:** előbb minden fal, aztán az ajtók (3 cella: üres, raklap, vagy ritkán függöny, műanyag csíkfüggöny) és az ablakok, végül a berendezés, így semmi nem áll ajtóban. A folyosókon néhol raklapos fal van keresztben. Raklap áll a polcsorok végei között és a bútorsorokban (`_loop()`) is.
- **Kinézet:** a szabályok ugyanazokat a faltípusokat látják, mint kint, csak a képük más (`SpriteBank.skinned()`): a polc, a szerver és a könyvespolc "shed" (közepes magas), az iskolapad és a doboz "furniture" (alacsony), a konténer, az ágy és a pingpongasztal "car". A padló helyiségenként más (`MapGenerator.floors`), a festett vonalak `floor_marks`.
- **Rács:** a börtöncellák eleje 3 cellányi rács (átlátszó, tömör fal); a börtön az egyetlen hely, ahol sok ilyen van.
- Dombok nincsenek, a "Hills" beállítás beltéren nem látszik. Új épület: egy sor a `BUILDINGS`-ben, egy a `tools/indoor_sprites.py` `BUILDINGS` és `BIG` táblájában, egy udvar a `YARDS`-ban, és egy leírás a `Tips.STYLES`-ban.

## Raktár

(`WarehouseTheme`; "Style: Warehouse", és a Gideon Mouse Plant preset.) Két teljes szint, egymás fölött, udvar nélkül, alattuk a pince. Blokkokból áll: a közepén mindkét szinten nagy nyitott csarnok, körülötte a blokkok. Egy blokk 30x30 cella (`SIDE`).

- **Blokkok (`KINDS`):** húsfeldolgozó, hűtőkamra, drog labor, vegyszerek, gépterem, zuhanyzó, műhely, csomagoló futószalaggal, elektronika, fegyverek, rejtett áru, irattár, porta, garázs. Mindnek saját padlója, fala, árui, foltjai és lámpái vannak; a berendezésük kész csoportokból áll (`SETS`, `LOOPS`). Az akadályok nagy része áru: láda, karton, hordó, raklapos szállítmány, mind több változatban.
- **Alacsony akadályok:** a legtöbb áru, asztal, pult és gép egy magas: a mozgást állja el, a látást nem, a csarnokon szinte végig át lehet látni. Magas csak néhány van (`TALL`, a csarnokban `TALL_MIDDLE`), meg a falak és az oszlopok.
- **Kapuk:** a két exit gate egy-egy kis szobában van, ami kiugrik az épületből (`_build_porch()`), a felső szint egy-egy garázsa mögött.
- **Görgős kapuk (`WallKind.ROLLER`):** a blokkok közti széles ajtók (20 cella, ahol nincs hely, 16 vagy 12: `DOORS`) legfeljebb nagyjából harmada (`SHUT`) zárva van, és ahhoz a generátorhoz tartozik, amelyik az ajtó egyik blokkjában áll (`MapGenerator.rollers`). Generátor csak a szélső blokkokban van, a középső csarnokban nincs; egy generátor legfeljebb két ajtót nyit (`DOORS_A_GENERATOR`), és minden blokknak marad nyitott nagy ajtaja. Aki ránéz, a lehúzott ajtót is teljes hosszában látja, a sötét fölött (`FogOfWar`, `draw_seen_rollers()`). Ha a generátor kész, az ajtó hanggal és villogó lámpával 3,2 mp alatt felgördül, és nyitva marad; félúttól (`Rules.ROLLER_PASSABLE`) már át lehet látni és menni alatta. Zárt ajtókkal is minden blokk elérhető a saját szintjén, néha csak kerülővel (`_all_reached()`). Infectionben mind nyitva van.
- **Áram:** ami egy generátor 28 cellás körében van (`MapLife.POWER_REACH`) (lámpa, kamera, monitor, jelzőfény), az a javításáig legfeljebb pislákol, utána rendesen működik (`MapLife.connect_mains()`); ez minden pályán így van. A távolabbi lámpák maguktól égnek, de köztük is van hibás.
- **Húsok:** a sínen lógó húsok között nem lehet átmenni, de foltokban át lehet látni, mint a függönyön: közvetlenül mögöttük elég jól, 8 cellával hátrébb már semmit (`SoftWalls.SCREENS`). Scenario: `screens`.
- **A padló:** tompa víz- és vegyszertócsák, amiken átlátszik a padló, rég felszáradt tócsák nyoma, régi kosz, többféle kábel, és a blokkhoz illő szemét (`GroundCover.RUBBISH`: papír, csavar, szilánk, karton, fólia, csikk, rongy), a falak és az áruk tövében több.
- **Szintek:** több lépcső, és lyukak a felső padlón, amiken le lehet nézni és ugrani. 4 generátor van lent, 3 fent.
- A véletlen raktár ugyanezt keveri: más alak (`MapShape`) és méret (`SHAPES`), más blokkok, ajtók, lépcsők, lyukak. Teszt: `warehouse`, scenario: `rollers`.

## Kórház

(`HospitalTheme`; "Style: Hospital", és a Purry's Memorial Institute preset.) Egy szint, alatta a pince. Egy szoba 24x24 cella (`SIDE`), köztük mindenhol 8 cella széles folyosó (`CORRIDOR`).

- **Szobák (`HospitalRooms`, `hospital_rooms.gd`):** váró, zuhanyzó vécével és öltözővel, műtő, labor, röntgen, konyha, kezelő, kórterem (egyes, hosszú és dupla), könyvtár a négy sarokszobával, és a csarnok. Mindegyik egy rajz: mi hol áll, hol van ajtó (`D`), raklap (`P`), ablak (`w`), fal (`i`, `#`, `g`). A szoba elforgatva is állhat. Új szoba: egy új sor itt.
- **Kijáratok (`_way_out()`):** kétszárnyú főbejárat, mögötte egy nagyon kicsi udvar a szabad ég alatt, annak a végén az exit gate. A bejárat előtti szoba mindig váró betegfelvétellel.
- **Folyosók (`_dress_corridors()`, `_barrier()`):** otthagyott ágyak, hordágyak, törmelék, szekrények, műszerek; néhol egy ágy és egy faldarab között raklap. A táblák (`_signs()`), a vér, a karmolások és a törött csempe csak díszek.
- **Üveg:** pályánként legfeljebb két üvegfal (`PANES`).
- A véletlen kórház ugyanezekből a szobákból áll, más alakban (`SHAPES`), a csarnok és a könyvtár máshol van. Teszt: `hospital`.

## Iskola

(`SchoolTheme`; "Style: School", és a Mousewich Elementary School preset.) Két szint egy nyitott udvar körül, alattuk a pince. Az udvar körül mindkét szinten 8 cella széles folyosó fut körbe, azon kívül vannak a termek, 22 cella mélyen.

- **A terv és a térkép:** minden úgy van megtervezve, mint a presetben (az aula északkeleten), és egyetlen `Frame` teszi a pályára. A véletlen iskola ezért bármerre elforgatva vagy tükrözve állhat, más méretű udvarral (`COURTS`), újra kiosztott termekkel; néha hiányzik egy sarka. Egy oldal kb. 18 cellás egységek sora (`_cuts()`), egy terem egy vagy két egység.
- **Termek (`SchoolRooms`, `school_rooms.gd`):** rajzok, mint a kórházban, de két új jellel: `B` áttört fal, `O` lyuk a padlón (`h` sövény). Szomszédos termek között mindig van átjárás a 9-12. sorban (`_ways_between()`): ajtónyílás, raklap, áttört fal, szintenként egyszer ablak. Itt a termek mindkét végén négy cella szabad.
- **Lépcsők:** a sarkokban kettő fordulós, egy a mosdó mellett a kiugró lépcsőházban, és az aulában a beszakadt mennyezet (`SLOPE`, "rubble" anyagú lépcső, a törmeléke: `WorldMap._fallen_ceiling()`).
- **Lyukak:** a könyvtárban a lépcső körül, a második bejárat fölött, és néhány teremben. Csak ott van lyuk, ahol lent egy termen belülre esik, és alatta a föld szabad. Az udvar felé néző fal fent több helyen hiányzik (`_breaches()`, `_court()`), és a két erkélyről is ki lehet lépni: aki kisétál, leesik az udvarra.
- **Udvar (`SchoolRooms.COURT`):** 17x17 cellás darabokból, mindegyik szélén két szabad sorral.
- 4 generátor van lent, 3 fent. Teszt: `school`.

## Laboratórium

(`LaboratoryTheme`; "Style: Laboratory", és a Pawkins National Laboratory preset.) Két szint és pince, udvar nélkül: minden a föld alatt van.

- **A terv:** a kórház rácsa (24 cellás szoba, 8 cellás folyosó), az iskola `Frame`-jével a pályára téve. A véletlen labor 3, 4 vagy 5 sor hosszú, a szobái újra vannak osztva (`_made_up()`), a kapui máshol vannak, és bármerre elforgatva vagy tükrözve állhat.
- **Szobák (`LaboratoryRooms`, `laboratory_rooms.gd`):** rajzok, mint a kórházban. A laborok sarka le van vágva (`CUT`, `_cut_corner()`): a saroktól számított első hét cellán nem áll semmi. Minden folyosóra néző oldalon van átjáró.
- **Emelet:** csak az északi blokk fölött és a hasadék csarnokának végében (galéria) van, két külön rész, saját lépcsőkkel. A korlátok négy résén (`_gaps()`) le lehet ugrani, alattuk szabad a föld (`_drops()`). A peremet sárga-fekete csíkos, letört szélű sáv jelzi (`drop_lip`), alatta a födém vastagsága és sötétedő mélység látszik (`drop_shaft`, `drop_side`; `_mark_edges()`).
- **A kiégett fél (`_burnt_from()`):** a hasadék felőli felén sötét, kormos a padló és a fal, hidegebb a fény, és hamu száll (`MapGenerator.decor` "ash", `MapLife.WEATHER`). Csápok nincsenek.
- **Kijáratok:** a nyugati és a keleti falban egy nyak és egy kamra, a végén a kapu.
- 5 generátor van lent, 2 fent (egy a cellában vagy mellette, egy a galérián). Teszt: `laboratory`.

## Lépcsők a rajzokban

Ha egy alaprajzban a lépcső egy cellányira fut egy faltól, a játék a falhoz csúsztatja (`MapCanvas.place_stairs()`): ott a fal a korlátja, a korlát csak a szabad oldalán van. A korlát a saját vonalában (a lépcső mentén és a lezárt végén) eléri a falat, oldalra viszont nem nyúlik bele, és a fal sem nyúlik a korlát felé. Lépcső nem kerülhet raklaprés mellé (a helye kitakarítása elvágná a rés végét). A tartalék pincelépcső (ha egyik épület sem kapott pincét) lent mindig kap helyet a vége előtt, nem ér egyenesen a pince falába.

## Elosztás

A generátorok és a kampók nagyjából egyenletesen kerülnek le (`MapTheme._scatter()`): mindegyik a már lerakottaktól legtávolabbi három hely egyikére. A sarokba kerülő kampó 45 fokban áll, a két fal közé fordulva (`MapGenerator._turn_corner_hooks()`). Raklap csak oda kerülhet, ahol a rés mindkét végén áll valami; a többit a játék elhagyja (`_drop_lone_pallets()`, teszt: `pallets`). Ez irányelv, nem szigorú szabály. A dombon vagy épületben álló is számít.

## Szintek: pince és emeletek

Minden pályán pontosan egy pince van: a shack egyik sarka közelében, a fal mentén egy lépcső vezet le (ha a shack nem fér el, egy nyílt tile-on egy egyenes). A kertvárosban és az erdőben is minden pályán áll egy shack (`NeighborhoodTheme._shack()`, alaprajza a felhasználó rajza szerint `MazeTiles.SHACK`: egy szoba két ajtóval, az egyikben raklap két dobozhalom között, egy ablak, két szekrény, az egyik a sarokban ferdén; a közepén generátor állhat); a pince nagyobb eséllyel (`SHACK_BASEMENT`, 60%) ez alatt van, különben a főépület (egy családi ház, az erdőben az erdészház) alatt. A pince elrendezése mindig ugyanaz, a felhasználó rajza szerint (`Basement`, `scripts/map/basement.gd`): középen egy négyágú kampó (mind a négy oldala szabad), négy szekrény állandó helyen (kettő a lépcsővel szemközti sarok beugrójában, kettő a lépcső alatti kis fal mellett), egy láda a két alsó zug valamelyikében, és a sarokban a lépcső felfelé, ez az egyetlen ki- és bejárat. Az egész a földszinti lépcső irányához fordul és tükröződik. A falak tövében repedések vannak, amelyeken lüktető vörös fény szűrődik be, és mögülük néha mély nyögés hallatszik (`MapLife` "crack"). A többi szintet a pályatípus kéri (`MapCanvas.request_level()`, `MapTheme.build_floor()`): a kertvárosban a főépületnek van emelete, a házak többségének emelete és/vagy pincéje (cellar); más pályatípus lehet egyetlen nagy épület sok lépcsővel, vagy teljesen sík a pincén kívül. A szintek ugyanabban a gridben vannak, a földszinttől jobbra, egymástól 30 cella üres sávval elválasztva (`MapGenerator.levels`), és cellára pontosan tükrözik az épületet: a lépcső mindkét szinten ugyanott van.

## Lelátás és kiesés az emeletről

Az emeletek a gridben továbbra is a pálya mellett vannak (dev módban így látszik az egész, és oda lehet teleportálni), de a játékban úgy viselkednek, mintha az épület fölött lennének. Az emelet körül "levegő" van (`WallKind.AIR`: átlátszó), alatta pedig élőben látszik a földszint: egy második viewport köd nélkül, valós időben filmezi az alatta lévő földszintet a karakter körül, ameddig ellátni (karakterek, raklapok, nyomok, minden, ami történik), és kicsit sötétebben az emelet alá vetíti (`LevelWindow`; csak akkor fut, ha a saját karakter azon az emeleten van). Az emeleti ablakokon, üvegeken és a falon lévő lyukakon át a köd és a látás lenyúlik a földszintre: aki odaáll és kinéz, látja a lent mozgó karaktereket, a szerver is így küldi a pozíciókat (`Sight.can_see()`, `MapGenerator.view_position()`), és a botok is így látnak. Az emeleteken van néhány lyuk a falban (ki lehet nézni, és ki is lehet esni) és ablak, amin ki lehet ugrani (vault): aki kilép a levegőbe, leesik a földszintre, a legközelebbi szabad helyre, és megtántorodik (lásd Esés). Ami az épület padlója alatt van, az fentről nem látszik, és lentről sem lehet fellátni.

## Lépcsők

- **Fajták** (`MapCanvas.STAIRS_KINDS`, az alakjuk: `StairShapes`): egyenes, sarkos (L), dupla kanyaros (U, a két ág egymás mellett) és csigalépcső (nyolcszög, középen oszloppal), 2, 3 vagy 4 cella szélesen, rövidebben vagy hosszabban. A raktárban széles, vaskosak vannak (`WarehouseTheme.FLIGHTS`), a véletlen raktárban csigalépcső is; a házakban az alaprajzuk szerinti egyenes, minden második korlát nélkül.
- **Emelkedő fokok:** minden fok egy kicsit magasabb az előzőnél. Az alsó negyed nem takar semmit, utána a fokok 1, 2, majd 3 magas falnak számítanak, és a legfelső már a következő szint (`StairShapes.bands()`). A felső szintről nézve a lépcső csak egy lyuk a padlón, nem takar semmit.
- **Korlát nélkül** (`shape["open"]`): alulról oldalról csak a legalsó fokokra lehet fellépni, a többi túl magas (`WorldMap.STAIR_FOOT_LAYER`). A fokokról oldalra bárhol le lehet lépni, és a felső szintről oldalról is be lehet ugrani a lépcsőre. Minél mélyebbre esik valaki, annál tovább tántorog. Visszamászni nem lehet (`STAIR_RIM_LAYER`). A botok csak a két végét használják, és azt a lépcsőt választják, amelyik a legkisebb kerülő (`NavGrid._stairs_toward()`).
- **Kinézet:** a korlát nélküli lépcső felső felét alulról nézve perem és oszlopok keretezik, a felső végén keresztben egy korlát áll (`WorldMap._stair_frame()`), így messziről látszik, hogy ott fel van zárva. Csak látvány.
- Scenario: `flights` (egy raktár minden fajtából eggyel).

A pincelépcső mindig egyszerű: 2 cella széles, 6 (kis épületben 5 vagy 4) cella hosszú, egy fal mentén, akár a sarok közelében; ahol ez nem fér el, ott L alakú. Mindkét végük előtt, mindkét szinten legalább 4 cella szabad hely van (`MapCanvas.LANDING`), oda semmi nem kerül; ezt a `tests/stairs_room_test.gd` minden pályán ellenőrzi. A korlátosak két oldalán korlát van, közvetlenül a lépcsőfokok mellett (alacsony, át lehet látni felette, de átmenni nem), így ezekre csak egy irányból lehet rámenni: a földszinten az aljuknál (vagy pincénél a tetejüknél), a másik szinten a másik végüknél; a túlsó végük le van zárva. Aki végigmegy rajtuk, a lépcső közepén (az L-nél a fordulóban) átkerül a másik szintre, pontosan ugyanarra a helyre, és onnan megy tovább; visszafelé ugyanígy. A fokok felfelé egyre világosabbak és egyre hosszabb az árnyékuk, a felső szintről nézve lefelé sötétednek. Aki rajta áll, az kilát róla, és őt is látni (minden lépcsőnek saját látás-testei vannak, `WorldMap.bodies_under()`, ezeket a rajta állók és a rájuk nézők kihagyják). A házak egy részénél (40%) az emeletre tűzlépcső visz: az épület oldalán kívül, a falnál fut fel, és fent egy korláttal körbevett pihenőről egy ajtó vezet be. A főépület és a többi ház lépcsője belül van, a szobák falai helyet adnak neki. A botok útkeresése a lépcsőkön át is működik. A kamera a szint határain belül marad, a HUD kiírja a szint nevét. A terror radius és a képernyőszéli nyilak a szinteken át is a földszinti helyzetet nézik (a fenti macska közel van), a falak és a látás viszont szintenként külön van.

## Padlók

Kint a tile-ok három közeli, tompa földszín egyikét kapják; az épületek belseje (főépület, shack, házak, garázs, emeletek) meleg, fa tónusú padlót kap (a grid INDOOR jelzője); a pincék sötét kőpadlósak.

Új pályatípus (kórház, börtön, labor, erdő, szántó...) egy új `MapTheme` alosztály a `scripts/map/themes/` mappában (főépület, shack, landmark, tile-ok, elválasztó fal), felvéve a `MapGenerator.THEME_SCRIPTS`-be; az elrendezés-presetek közösek. Új preset egy új bejegyzés a `MapLayouts.LAYOUTS`-ban.
- Támadás: a macska bal egérgombbal (vagy Ctrl-lal) támad arra, amerre néz. Egy kattintás gyors csapás: a macska közben úgy megy tovább, ahogy ment, nem ugrik előre. Ha a gombot 0,16 mp-nél tovább nyomva tartod, kitörés lesz belőle 1,5-szeres sebességgel, a gomb elengedéséig, de legfeljebb 0,35 mp-ig; az első egér, ami 50 fokos ívben, egy cellányi távolságon belül elé kerül, megsérül. A találat csak 0,12 mp felütés után számít, így az utolsó pillanatban oldalra lépve ki lehet térni. Ha a macskát ember irányítja, könnyebben talál: 60 fokos ívben, 1,2 cellára, és elég az egér szélét érnie, ami ütéskor 0,6 cella sugarú (`Rules.PLAYER_ATTACK_*`, `MOUSE_HIT_RADIUS`; falon át ez a ráadás nem jár). A bot macskának az egér közepét kell eltalálnia a szűkebb ívben, és oda is céloz. A végigtartott, találat nélküli kitörés fáraszt: 0,3 mp-cel hosszabb a cooldownja (`Rules.FULL_LUNGE_FATIGUE`). Érintésre nincs sebzés. Támadás után a macska szinte megáll: találat után 2,7 mp a cooldown, ennek első felében 10%-os sebességgel megy (90% lassulás), aztán a végéig fokozatosan visszagyorsul; hibázás után 1,5 mp, 29%-ról indulva. Ha a kitörés falnak vagy más akadálynak ütközik, ott véget ér (tompa puffanással), a hibázás cooldownjával. A DBD-ben (wiki): a cooldown találat után 2,7 mp, hibázás és akadály után 1,5 mp, közben a killer a sebességének 14,4%-ával (találat) vagy 28,75%-ával (hibázás) mozog; a kitörés 0,5 mp nyitó és 0,3 mp ütő szakaszból áll 6,9 m/s-mal. A cooldownok nálunk is ennyik, a kitörést rövidebbre hagytuk. Az eltalált egér 1,8 mp-ig 65%-kal gyorsabb (mint a DBD-ben). Életállapotok: Healthy, Injured, Dying.
- Ütközés: a karakterek nem mennek át egymáson, így testtel blokkolni lehet; a földön fekvő, cipelt, kampón lógó (és halott vagy kijutott) egérnek nincs ütközése. Az éppen megütött egér 0,7 mp-ig (`Rules.HIT_PASS_TIME`, vagy amíg ki nem ér belőle) átfut a többi karakteren, így nem lehet egy szűk helyen testtel bezárni.
- A macska nyer, ha egyik egér sem tud már mozogni; az egerek nyernek, ha a macska kilép.
- Meccs vége képernyő, vissza a lobbyba vagy kilépés; kilépő játékos kezelése.
