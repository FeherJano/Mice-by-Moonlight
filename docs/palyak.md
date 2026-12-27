# Pályák

Hogyan épül fel egy pálya, és milyen szabályokat kell betartania.

## Átlós falak

A grid minden cellája egy faltípust és egy DIAGONAL jelzőt tárol. Az átlós cella egy 45 fokban elforgatott kis négyzet, és minden átlós szomszédja felé, amelyik szintén átlós fal, egy "kar" nyúlik, így az átlós vonalak sarokról sarokra összeérnek. Ugyanezek az elforgatott dobozok adják a rajzot, az ütközést és a látást (az alacsony falak árnyékát is). Az átlós ablakon 45 fokban, merőlegesen lehet átugrani.

## Faltípusok

Minden faltípusnak három tulajdonsága van: átjárható-e, átlátszó-e, és milyen magas (1 alacsony, 2 közepes, 3 magas). Minden fal olyan vastag, amilyen az anyagához illik (`WallKind.THICKNESS`, pixelben; egy cella 16): tégla, gerenda, sövény és búza 16, belső fal 10, deszkakerítés és függöny 8, kiteregetett ruha 7, üveg, léckerítés és korlát 6. A vékony fal a cellája közepén áll, a vége pedig odaér ahhoz, amibe belefut; a hozzá támasztott szekrény, láda, kampó is odacsúszik. A fal színe a kategóriáját mutatja: szürke/barna/vörös a tömör, zöld az átjárható, kék az átlátszó, de nem átjárható, sárga a vaultolható.

## Átjárható falak (`SoftWalls`)

A sövényen, búzán, kiteregetett ruhán, függönyön és bokron át lehet menni, de átlátni alig: a tiszta látás az első ilyen falnál véget ér, és mögötte fix távolságig, 4 celláig (`SoftWalls.SEE_THROUGH`) csak apró foszlányok látszanak, hátrafelé egyre kevesebb (a terület 30, 17, majd 8%-a). Egy második ilyen fal mögött már semmi. A foszlányok helye a pályán rögzített (minden gépen ugyanaz). Aki ilyen fal mögött van, abból csak a foszlányokba eső rész látszik (a köd alá rajzolódik); a `Sight.can_see()` ugyanezekből számol, és akkor látja, ha legalább 8%-a kilátszik (`SoftWalls.LEAST_SHARE`). Aki a falban vagy a bokorban áll, mindkét oldalra tisztán kilát. A nézőnél alacsonyabb ilyen fal fölött át lehet nézni, mint bármelyik alacsony fal fölött.

## Átlátszó, de tömör falak

Üveg és léckerítés csak röviden szerepel: egy fal kisebb részén, épületszintenként legfeljebb két helyen üveg, és egyben legfeljebb kb. 5 cella. (Kivétel a beltéri börtönpálya: ott minden cella eleje rövid rács.)

## Túl szűk rések (`TightGaps`)

Két fal vagy tárgy között vagy átfér egy karakter (12,8 pixel széles), vagy nincs köztük átjárónak látszó rés. A pályaépítők a ferde és szabálytalan dolgok körül egy cellát szabadon hagynak (`MapCanvas.keep_ring()`), semmit nem tesznek ferde fal mellé félútra, és belső fal nem végződik ajtónyílásban. A `TightGaps.find()` megkeresi egy kész pályán, ami mégis maradt. Teszt: `tests/tight_gaps_test.gd` (a rövid átlátszó falakat is nézi).

## Mozgás

Ahol valaki átmegy egy áthatolható falon vagy bokron, az a járás irányába hajlik, utána visszaleng (`SoftSway`, shaderrel). Csak látvány, és csak annál, akit az adott gép lát: a rejtőzőt nem árulja el.

## Élővilág és apróságok

A stílusok hangulatát a `MapLife` adja: tábortűz, égő hordó, gyertyák, lámpások, pislákoló neoncső, szikrázó vezeték, huzatban csapkodó spaletta, gőz és füst, forgó jelzőfény, ventilátor árnyéka, színes égősorok, körhinta, színpadi fények, a börtönudvar pásztázó fénye, hóesés, pelyva, konfetti, pernye. Mind csak látvány és halk hang: nincs teste, nem megy át a hálózaton, a botok és a szabályok nem tudnak róla. A helyüket a pálya adja (`ON_THINGS`: melyik nagy tárgyon mi van, `ON_WALLS`: mi lóg a falakon), vagy a téma kéri (`MapGenerator.decor`). Csak az kerülhet egy helyre, ami oda való: hideg fényű neoncső az épületpályákon van, elszakadt vezeték a raktárban, a garázsban és a roncstelepen. A farmon tyúkok, a barlangban denevérek is élnek (`Critter`); havas pályán nincs béka, tücsök, lepke.

Minden pályán élnek apróságok (`Ambience`, `Critter`): csipegető madarak, békák és vízgyűrűk a tónál, tücskök és szentjánosbogarak a sövénynél, hulló levelek és néha egy bagoly a fáknál, molyok az oszlopoknál, legyek a kampóknál, hangyák, bogarak, pókok és csöpögés a házakban, papírlapok az úton, időnként széllökés. Csak díszítés: nincs testük, nem takarnak, a botok és a szabályok nem tudnak róluk, a hálózaton nem mennek át. A köd alatt vannak (a bagoly szeme csak akkor látszik, ha a fája is), és csak attól ijednek meg, akit az adott gép lát, így rejtőzőt nem árulnak el. A hangjuk halk és csak közelről hallatszik; a Settings / World sounds kapcsolóval halkítható vagy kikapcsolható.

## A macska mozdulatai

Átugráskor feltámaszkodik, felpattan, egy pillanatra megül a párkányon, lenéz és átfolyik a túloldalra. Az ütés jobbról balra húz, karmolásnyomokkal; a hosszan nyomott támadás kétmancsos ugrás. Találat után a mancsát nyalja, mellé ütés után a fejét rázza (`PlayerCharacter.aftermath`), kábultan ülve szédül, a végén megrázza magát. Az idők és a hatótáv nem változtak.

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
| bokor, veteményes | igen | foszlányokban | 1 |
| függöny (ajtóban, szobában) | igen | foszlányokban | 3 |
| léckerítés | nem | igen | 1 |
| üveg (emeleti ablakok) | nem | igen | 3 |
| víz (medence, tó) | nem | igen | 1 |
| ablak, kerítésrés (vault) | nem, Space-szel átugorható | igen | 1 |

## A magasság jelzése (`WallHeights`)

Minden, ami takar vagy fal, árnyékot vet jobbra lefelé (a fény a sprite-okon is balról fentről jön): minél magasabb, annál hosszabbat és sötétebbet. A közepes és magas falak árnyékos oldalán sötétebb sáv a homlokzat, a magason szélesebb; az alacsony falnak ehelyett világos pereme van a fény felől. A sáv a falon belül van, így a fal továbbra is ott ütközik, ahol látszik. Az árnyék csak rajz, a rejtőzést a köd árnyékai mutatják. Az egész pálya árnyéka egyetlen kép, a pálya betöltésekor készül, játék közben nem lassít. Teszt: `tests/wall_heights_test.gd`.

## Dombok (`MapHill`)

Kicsi, füves, blokkokból álló emelkedő, 2 magas (mint egy álló karakter), egy feljáróval, vagy kettővel két szemközti oldalon (`ramps`; 4 cella széles, 3 hosszú, rönklépcsős földút, két oldalán kövekkel). Alulról a pereme szikla: csak a feljárón lehet felmenni (`WorldMap.CLIFF_LAYER`), fentről bárhol le lehet lépni (esés, lásd lent). A domb a talajról úgy takar, mint egy közepes fal. A tetejére alulról (és a feljáróról) nem látni: sötétszürke fátyol fedi (`MapHill.draw_veil()`), de ami rajta áll és fölé magasodik (generátor, kampó, láda, szikla, bokor, karakter), az a rendes színeivel látszik. Aki fent áll, egy szinttel magasabbról néz (átlát a közepes falak, fakerítések, sziklák fölött, a téglafalon nem). A dombon álló dolgok is egy szinttel magasabbnak számítanak (`MapHill.LIFT`), így egy szikla vagy bokor a tetején elvágja a rálátást, lentről is. A botok a feljárón mennek fel, lefelé csak akkor ugranak le, ha a megtántorodással együtt is gyorsabb. A dombok pályajelenetek (`maps/hills/`: `generator`, `hook`, `chest`, `two_ways_hook`, `two_ways_generator`), mindegyiken van valami; minden pályán van legalább egy.

## Esés (`Rules.fall_time()`)

Aki leesik vagy leugrik valahonnan, a földet érés után megtántorodik, és addig nem mozoghat. Az idő a DBD értékeit követi (ott a túlélőknél 1,25 méternél 0,5 másodperc, onnan egyenletesen nő 5 méterig, ahol 2 másodperc a legtöbb; a gyilkosnál nincs ilyen): egy falmagasság 1,25 méter, a domb 2, az emelet 4 magas. Nálunk az egér ennek a felét kapja: dombról lelépve 0,5, emeletről leesve 1 másodpercig áll, a macska 0,1 és 0,2 másodpercig.

## Pályák: presetek

A pálya 16x16 méteres tile-okból áll (a sebességarányunkkal 40x40 cella). Két preset van játékban (`MapLayouts.LAYOUTS`), mindkettő állandó: aki betölti, mindig szinte ugyanazt a pályát kapja, és meg lehet tanulni, hol vannak a vaultok, a raklapok és a szekrények. Minden tile mindig ugyanolyan fajta darabot kap; meccsről meccsre csak az változik, hogy a fajtán belül melyik változat kerül oda és merre néz, plusz néhány fa és bokor körülötte. A generátorok és a kampók csak a darabokban megjelölt helyekre kerülhetnek (`%` és `^` a stampekben), véletlenül, de egyenletesen szétszórva (mindig a már kiválasztottaktól legtávolabbi néhány közül választ), így nincs több generátor egymás mellett. A ládák, a hatch és a kapuk helye véletlen.

- **Pine Hollow** (erdő, `ForestTheme`): sötétzöld erdő, a tile-okon kerítéses "jungle gym" (vault és raklap), farönk-sorok raklappal, sziklák raklappal, viskók (gerendafal, átugorható ablak, szekrény, raklap a ház mellett), sűrű fás részek, tisztások és egy kis domb. A főépület egy kétszintes gerendaház a pálya egyik végén (generátor a kandalló mellett, raklapos ajtó, négy ablak, lépcső fel a padlásszobákba, ahol üvegablakok néznek a tisztásra); a pálya másik végén a gerenda killer shack, a sarkában a lépcső a pincébe. A darabjai pályajelenetek (`maps/pine_hollow/`, a Godot szerkesztőjében átrajzolhatók): levágott sarkú kerítések, farönk-sorok, sziklák, tó. Minden tile közepére egy jelenet kerül, véletlenül forgatva és tükrözve (`MapCanvas.open_scene()`, `MapScene.turn()`), a gerendaház és a shack a preset szerint; köré véletlen fák és bokrok.
- **Sycamore Street** (utca, `StreetTheme`): egy kétsávos kertvárosi utca járdával és szaggatott felezővonallal, a seed szerint egyenesen átvágva a pályán vagy egy 90 fokos L kanyarral. Az út mentén házsorok: elöl kert léckerítéssel, sövénnyel, postaládával és autóval a beállón, hátul fakerítés vaulttal és raklappal, fészer vagy kerti tó; a legtöbb ház egyszintes, kettőnek van emelete (belső lépcső, üvegablakok az utcára), egynek a pincéje (a fix pince), egynek egy alagsora. Az út két oldalán egy-egy park (sövények, játszótér, padok, piknikasztal, kerítés raklappal). A kertek mögött erdősáv néhány loop-pal és kis dombokkal. Az úton kisebb-nagyobb autók (kisautó, szedán, kisbusz, teherautó). Itt nincs főépület és shack. A telkek, a park, a kertek mögötti loopok és az autók pályajelenetek (`maps/sycamore_street/`, a Godot szerkesztőjében átrajzolhatók): a telek az elejével délnek áll, a kétszintesben az `Upper` gyerek az emelet, a ház helyét a jelenet beltéri padlója (`indoor`) adja. Hogy melyik telek, park és autó hová kerül, azt a `StreetTheme.build()` írja le.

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

## Véletlen pálya

("Random" a menüben és a dev menüben, `SuburbTheme`): a presetektől független kertváros. Az alakja öt közül véletlen (`SHELVED_LAYOUTS`), a többi mind újonnan készül. Az épületek (nagy családi ház emelettel, shack a pincelépcsővel, kisebb házak emelettel vagy pincével) véletlen méretűek, a szobáikat a generátor osztja fel, cellákon (néha függönnyel az ajtóban vagy a szoba közepén). Minden más pályajelenet (`maps/suburb/`, a Godot szerkesztőjében átrajzolható): kerítéses loopok vaulttal és raklappal (néha téglából), hosszú fal ablakkal, garázs, sövénysorok, búzamező, teregetős udvar (ruhák több sorban), kerti medence, játszótér, kis domb; pályánként egy nagy látványelem (szökőkutas tér, közösségi medence, nagy búzamező két tisztással, játszótér vagy farönktelep); és kis tárgyak (`props/`: pad, piknikasztal, autó, postaládák, oszlopok, kukák, buszmegálló), pályánként más keverékben. A generátor ezeket véletlenül tükrözi és a 8 égtáj egyike felé fordítva teszi le (átlósan: `MapScene.tilt()`; a beltéri padlósokat és a dombot csak negyedfordulatokkal). A ládahalmok, sziklák, bokrok és parkoló autók is egyenesen vagy átlósan állnak. A kampók, ládák és szekrények az átlós szabad falakhoz is odasimulnak (`MapCanvas.place_by_free_wall()`), az ablakok és raklapok előtt pedig mindig szabad hely marad (`keep_clear()`).

## Kültéri stílusok

(`StyleTheme`; a menüben "Random", "Setting: Outdoor" és a "Style" beállítás. "Any": bármelyik, a kertvárost is beleértve.) Az alakjuk és a tile-jaik kiosztása olyan, mint a kertvárosé, de mindnek saját földje, fái, falai, tárgyai, sziklafala és szerkezetei vannak. A szabályok ugyanazokat a falfajtákat látják: egy sátor vagy egy stand "shed", egy traktor "car". A pályák indexe -30-tól -34-ig (`MapLayouts.STYLED`), a dev menüben is ott vannak.

| Stílus | Ami csak ott van |
|---|---|
| Snowy village | rönkházak, jégkunyhók, hóerőd, befagyott tavak, hóemberek, szánok, hókotró, behavazott autók |
| Summer camp | faházak, sátrak, tábortűz ülőrönkökkel (minden táborban van), kenuk, piknikasztalok, barlang két teremmel |
| Farm | pajta, istálló bokszokkal, szántóföld kukoricasorokkal és madárijesztővel, tökföld, tyúkudvar, traktor, kombájn, szénásszekér |
| Fair | standok sorokban, színpad (domb) a padsorok előtt, körhinta, büfékocsi, lufik, zászlófüzérek |
| Junkyard | roncsok és bálázott autók sorai, daru, busz, gumi- és hulladékhalmok, égő olajoshordó |

- Minden kültéri pályán van beltéri rész is: a nagy épület, a shack a pincével, a kis házak, a barlang, az istálló.
- A tile-okat kitaposott utak kötik össze. Az összetettebb szerkezetek ASCII-rajzok a `PLANS`-ban (véletlenül tükrözve és negyedfordulatokkal).
- Új stílus: egy sor a `STYLES`-ban, a képei a `tools/outdoor_sprites.py`-ban, a neve a `MatchSetup.OPTIONS`-ban, a leírása a `Tips.STYLES`-ban, az apróságai a `MapLife` tábláiban.

## Beltéri pályák

(`IndoorTheme`; a menüben "Random", "Setting: Indoor" és a "Style" beállítás; "Setting: Any" mellett a véletlen pályák 40%-a). Az egész pálya egyetlen épület belseje, egy udvarral (nagy pályán kettővel) a szabad ég alatt: ott fák, sövények, saját talaj és az épülethez illő tárgyak vannak (`YARDS`). Máshol nincs fű, fa, sövény, domb sehol; a pálya széle az épület külső fala (`MapEdge`), mögötte sötétség. Hatféle épület van (`IndoorTheme.BUILDINGS`, a pályák indexe -20-tól -25-ig, `MapLayouts.INDOOR`):

| Épület | Helyiségek | Nagy terem |
|---|---|---|
| Warehouse (raktár) | polcsorok, lerakodó konténerekkel, raktárszobák, irodák | polcsorok vagy lerakodó |
| Parking garage (mélygarázs) | parkolóhelyek, műhely, raktárszobák, irodák | parkoló |
| Laboratory (labor) | laborasztalok, szerverterem, szkennerszoba, megfigyelőcellák, irodák | izzó tartályok egy medence körül |
| Apartment house (társasház) | lakások (nappali, háló, konyha, fürdő), mosókonyha, társalgó | előcsarnok |
| School (iskola) | tantermek, könyvtár, ebédlő, tanári, zuhanyzó | tornaterem |
| Prison (börtön) | cellasorok, ebédlő, zuhanyzó, raktár, őrszobák | cellák négy sorban, a középsők egymásnak háttal |

- **Alaprajz:** a pálya alakja méret szerint néhány közül véletlen (`MapLayouts.INDOOR_SHAPES`); egy tile egy helyiségtömb (`t`), a négy `M` együtt a nagy terem, az `S` tömbben van a pincelépcső, az `o` egy kiszélesedő tér. A tömbök között folyosók futnak, de egy részük kiér a külső falig, vagy közös fala van a szomszédjával.
- **Sorrend:** előbb minden fal, aztán az ajtók (3 cella: üres, raklap, vagy ritkán függöny, műanyag csíkfüggöny) és az ablakok, végül a berendezés, így semmi nem áll ajtóban. A folyosókon néhol raklapos fal van keresztben. Raklap áll a polcsorok végei között és a bútorsorokban (`_loop()`) is.
- **Kinézet:** a szabályok ugyanazokat a faltípusokat látják, mint kint, csak a képük más (`SpriteBank.skinned()`): a polc, a szerver és a könyvespolc "shed" (közepes magas), az iskolapad és a doboz "furniture" (alacsony), a konténer, az ágy és a pingpongasztal "car". A padló helyiségenként más (`MapGenerator.floors`), a festett vonalak `floor_marks`.
- **Rács:** a börtöncellák eleje 3 cellányi rács (átlátszó, tömör fal); a börtön az egyetlen hely, ahol sok ilyen van.
- Dombok nincsenek, a "Hills" beállítás beltéren nem látszik. Új épület: egy sor a `BUILDINGS`-ben, egy a `tools/indoor_sprites.py` `BUILDINGS` és `BIG` táblájában, egy udvar a `YARDS`-ban, és egy leírás a `Tips.STYLES`-ban.

## Lépcsők a rajzokban

Ha egy alaprajzban a lépcső egy cellányira fut egy faltól, a játék a falhoz csúsztatja (`MapCanvas.place_stairs()`): ott a fal a korlátja, a korlát csak a szabad oldalán van. A korlát a saját vonalában (a lépcső mentén és a lezárt végén) eléri a falat, oldalra viszont nem nyúlik bele, és a fal sem nyúlik a korlát felé. Lépcső nem kerülhet raklaprés mellé (a helye kitakarítása elvágná a rés végét). A tartalék pincelépcső (ha egyik épület sem kapott pincét) lent mindig kap helyet a vége előtt, nem ér egyenesen a pince falába.

## Szintek: pince és emeletek

Minden pályán pontosan egy pince van: a shack egyik sarka közelében, a fal mentén egy lépcső vezet le (ha a shack nem fér el, egy nyílt tile-on egy egyenes). A pince elrendezése mindig ugyanaz: középen egy négyágú kampó (mind a négy oldala szabad), a két hosszú fal mellett 2-2 szekrény, az egyik végén egy láda, a sarokban a lépcső felfelé. A többi szintet a pályatípus kéri (`MapCanvas.request_level()`, `MapTheme.build_floor()`): a kertvárosban a főépületnek van emelete, a házak többségének emelete és/vagy pincéje (cellar); más pályatípus lehet egyetlen nagy épület sok lépcsővel, vagy teljesen sík a pincén kívül. A szintek ugyanabban a gridben vannak, a földszinttől jobbra, egymástól 30 cella üres sávval elválasztva (`MapGenerator.levels`), és cellára pontosan tükrözik az épületet: a lépcső mindkét szinten ugyanott van.

## Lelátás és kiesés az emeletről

Az emeletek a gridben továbbra is a pálya mellett vannak (dev módban így látszik az egész, és oda lehet teleportálni), de a játékban úgy viselkednek, mintha az épület fölött lennének. Az emelet körül "levegő" van (`WallKind.AIR`: átlátszó), alatta pedig élőben látszik a földszint: egy második viewport köd nélkül, valós időben filmezi az alatta lévő földszintet a karakter körül, ameddig ellátni (karakterek, raklapok, nyomok, minden, ami történik), és kicsit sötétebben az emelet alá vetíti (`LevelWindow`; csak akkor fut, ha a saját karakter azon az emeleten van). Az emeleti ablakokon, üvegeken és a falon lévő lyukakon át a köd és a látás lenyúlik a földszintre: aki odaáll és kinéz, látja a lent mozgó karaktereket, a szerver is így küldi a pozíciókat (`Sight.can_see()`, `MapGenerator.view_position()`), és a botok is így látnak. Az emeleteken van néhány lyuk a falban (ki lehet nézni, és ki is lehet esni) és ablak, amin ki lehet ugrani (vault): aki kilép a levegőbe, leesik a földszintre, a legközelebbi szabad helyre, és megtántorodik (lásd Esés). Ami az épület padlója alatt van, az fentről nem látszik, és lentről sem lehet fellátni.

## Lépcsők

Egyenesek: 2 cella széles, 6 (kis épületben 5 vagy 4) cella hosszú sávok, szabadon vagy egy fal mentén, akár a sarok közelében; L alakú sarok-lépcső csak ott van, ahol egyenes nem fér el. Mindkét végük előtt, mindkét szinten legalább 4 cella szabad hely van (`MapCanvas.LANDING`), oda semmi nem kerül; ezt a `tests/stairs_room_test.gd` minden pályán ellenőrzi. A két oldalukon korlát van, közvetlenül a lépcsőfokok mellett (alacsony, át lehet látni felette, de átmenni nem), így csak egy irányból lehet rájuk menni: a földszinten az aljuknál (vagy pincénél a tetejüknél), a másik szinten a másik végüknél; a túlsó végük le van zárva. Aki végigmegy rajtuk, a lépcső közepén (az L-nél a fordulóban) átkerül a másik szintre, pontosan ugyanarra a helyre, és onnan megy tovább; visszafelé ugyanígy. A lépcső az épület színét veszi fel (a körülötte lévő falak színe, világosítva), és minden szinten a felfelé vezető vége világosabb, a lefelé vezető vége sötétebb, mint a szint padlója. A lépcsőn nem lehet átlátni: ami mögötte van, azt eltakarja. Aki viszont rajta áll, az kilát róla, és őt is látni (minden lépcsőnek saját látás-teste van, `WorldMap.stairs_body()`, ezt a rajta állók és a rájuk nézők kihagyják). A házak egy részénél (40%) az emeletre tűzlépcső visz: az épület oldalán kívül, a falnál fut fel, és fent egy korláttal körbevett pihenőről egy ajtó vezet be. A főépület és a többi ház lépcsője belül van, a szobák falai helyet adnak neki. A botok útkeresése a lépcsőkön át is működik. A kamera a szint határain belül marad, a HUD kiírja a szint nevét. A terror radius és a képernyőszéli nyilak a szinteken át is a földszinti helyzetet nézik (a fenti macska közel van), a falak és a látás viszont szintenként külön van.

## Padlók

Kint a tile-ok három közeli, tompa földszín egyikét kapják; az épületek belseje (főépület, shack, házak, garázs, emeletek) meleg, fa tónusú padlót kap (a grid INDOOR jelzője); a pincék sötét kőpadlósak.

Új pályatípus (kórház, börtön, labor, erdő, szántó...) egy új `MapTheme` alosztály a `scripts/map/themes/` mappában (főépület, shack, landmark, tile-ok, elválasztó fal), felvéve a `MapGenerator.THEME_SCRIPTS`-be; az elrendezés-presetek közösek. Új preset egy új bejegyzés a `MapLayouts.LAYOUTS`-ban.
- Támadás: a macska bal egérgombbal (vagy Ctrl-lal) támad arra, amerre néz. Egy kattintás gyors csapás: a macska közben úgy megy tovább, ahogy ment, nem ugrik előre. Ha a gombot 0,16 mp-nél tovább nyomva tartod, kitörés lesz belőle 1,5-szeres sebességgel, a gomb elengedéséig, de legfeljebb 0,35 mp-ig; az első egér, ami 50 fokos ívben, egy cellányi távolságon belül elé kerül, megsérül. A találat csak 0,12 mp felütés után számít, így az utolsó pillanatban oldalra lépve ki lehet térni. Ha a macskát ember irányítja, könnyebben talál: 60 fokos ívben, 1,2 cellára, és elég az egér szélét érnie, ami ütéskor 0,6 cella sugarú (`Rules.PLAYER_ATTACK_*`, `MOUSE_HIT_RADIUS`; falon át ez a ráadás nem jár). A bot macskának az egér közepét kell eltalálnia a szűkebb ívben, és oda is céloz. A végigtartott, találat nélküli kitörés fáraszt: 0,3 mp-cel hosszabb a cooldownja (`Rules.FULL_LUNGE_FATIGUE`). Érintésre nincs sebzés. Támadás után a macska szinte megáll: találat után 2,7 mp a cooldown, ennek első felében 10%-os sebességgel megy (90% lassulás), aztán a végéig fokozatosan visszagyorsul; hibázás után 1,5 mp, 29%-ról indulva. Ha a kitörés falnak vagy más akadálynak ütközik, ott véget ér (tompa puffanással), a hibázás cooldownjával. A DBD-ben (wiki): a cooldown találat után 2,7 mp, hibázás és akadály után 1,5 mp, közben a killer a sebességének 14,4%-ával (találat) vagy 28,75%-ával (hibázás) mozog; a kitörés 0,5 mp nyitó és 0,3 mp ütő szakaszból áll 6,9 m/s-mal. A cooldownok nálunk is ennyik, a kitörést rövidebbre hagytuk. Az eltalált egér 1,8 mp-ig 65%-kal gyorsabb (mint a DBD-ben). Életállapotok: Healthy, Injured, Dying.
- Ütközés: a karakterek nem mennek át egymáson, így testtel blokkolni lehet; a földön fekvő, cipelt, kampón lógó (és halott vagy kijutott) egérnek nincs ütközése. Az éppen megütött egér 0,7 mp-ig (`Rules.HIT_PASS_TIME`, vagy amíg ki nem ér belőle) átfut a többi karakteren, így nem lehet egy szűk helyen testtel bezárni.
- A macska nyer, ha egyik egér sem tud már mozogni; az egerek nyernek, ha a macska kilép.
- Meccs vége képernyő, vissza a lobbyba vagy kilépés; kilépő játékos kezelése.
