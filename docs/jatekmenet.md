# Játékmenet

A szabályok és mechanikák részletesen, a kód neveivel. A játékosoknak szóló, rövidebb változat a játékban olvasható: Tutorial > Read the rules (`scripts/ui/rule_book.gd`).

## Menük és módok

### Menü

a főmenüben Play, Tutorial, Settings és Exit van; a jobb alsó sarokban a Dev Test és a Map Editor (a kiadott változatban is). A Play alatt a név, Host Lobby, Join Lobby (a host kódjával vagy IP-címmel; a kód helyét a játék üresen hagyja, semmit nem ír be magától) és Training választható. A Training offline: egy ember és botok, 1v4 meccs, 1v1 chase vagy Infection Tag. Az Esc mindenhol visszalép.

### Lobby

(hostolt játéknál és Trainingben ugyanaz): bal oldalon a macska és az egerek névsora, emberek és botok. Mindenki kérheti a másik oldalt ("Play as cat"): ha ott nincs hely, egy bot cserél vele, ember csak akkor, ha ő is cserélni szeretne. A host mindkét oldalra tehet botot ("+ Bot"), és botonként állítja a nehézséget és a stratégiát. Jobb oldalon a meccs beállításai (`MatchSetup`): mód (Match, Chase, Infection Tag), pálya (preset vagy Random), Sandbox, és "Advanced settings" alatt a javítandó generátorok száma, véletlen pályánál a méret, a helyszín (vegyes, kültéri, beltéri), a raklapok, dombok és ládák mennyisége. Szokásosan 1 macska és 1-4 egér játszhat (chase: 1-1); Sandboxban bármilyen felállás, összesen legfeljebb 8 fő, akár csak az egyik oldalon. A host akkor indíthat, ha a felállás jó és minden más ember Ready. Meccs közben az Esc menüjéből lehet kilépni (Trainingben ez meg is állítja a játékot), a host onnan mindenkit visszavihet a lobbyba.

### Kódok

A host a lobby tetején két kódot lát. A négyjegyű a saját hálózaton való (`LanFinder`). A "Copy the code for friends" gomb egy `MICE-` kezdetű kódot másol: azzal bárhonnan lehet csatlakozni, port továbbítás nélkül (`OnlineFinder`). Ha nincs net, vagy a közvetítő szerver nem elérhető, csak a négyjegyű él; a játék 20 mp-enként újra próbálja.

### Perkek és tárgy

csak a Match módban. A lobby alján mindenki annak az oldalnak a perkjei közül választ, amelyiken van; aki egér, az egy common tárgyat is hozhat magával (`Perks`, `LoadoutPicker`). A játék megjegyzi. A névsorban a saját oldal játékosainál ott a perk és a tárgy képe; a másik oldalét a szerver el sem küldi (`Network.loadout_seen()`). A botok a stílusuk perkjét kapják, tárgyat nem hoznak. A számok: `Rules.PERK_*`; szintek nincsenek, a DBD-ből vett perkek a legerősebb szintjük számait kapták.

| Perk | Stílus | Mit tud |
|---|---|---|
| Self-care | egér, kiegyensúlyozott | medkit nélkül is gyógyíthatja magát (E, ahol nincs más használható), fele olyan gyorsan, mint ahogy más gyógyítaná: 22 mp |
| Teamwork | egér, generátorok | ha többen javítanak egy generátort, és egyiküknél ott van, nem lassítják egymást, hanem társanként 5%-kal gyorsabbak: ketten 2,1-szer, hárman 3,3-szor olyan gyorsak, mint egy |
| Kindred | egér, segítő | amíg egy egér kampón lóg: a perk gazdája látja az összes társát, és minden egér látja a macskát, ha az 40 cellán (16 m) belül van a kampóhoz. Ha maga a gazdája lóg, minden egér látja egymást |
| Sprint burst | egér, üldözött | futás kezdetén 3 mp-ig 50%-kal gyorsabb (15 cella/mp, a macska 11,5), aztán 40 mp pihenő, ami csak akkor telik, amikor nem fut |
| Sharp claws | macska, kiegyensúlyozott | ütés és mellényúlás után 15%-kal rövidebb lassulás |
| Heavy paws | macska, generátorőrző | a rúgás 12%-ot vesz el 5% helyett, és kétszer gyorsabban fejlődik vissza |
| Bulldozer | macska, üldöző | raklaptörés és vault 25%-kal gyorsabb |
| Insidious | macska, leselkedő | 2 mp mozdulatlanság után nincs szívdobogás, piros fény, és falon át sem látszik, amíg meg nem mozdul |

Meccs közben a perk képe a jobb alsó sarokban van; ha pihen, a hátralévő mp-ekkel, ha éppen hat, arany kerettel.

### Statisztika

egyelőre nincs gombja a főmenüben (2026. december 25-én lekerült, később talán visszatér). A lapja megvan (`StatsPage`), és a játék csendben tovább gyűjti a számokat: minden gép a saját játékosáét (`PlayerStats`, `user://stats.cfg`), csak a végigjátszott meccsekből; a csalásos, a tutorial és a Dev Test nem számít.

### Kinézetek

a lobby alján mindenki annak az oldalnak a bundái közül választ, amelyiken van: egérnek Grey, Brown, Cream, Hooded, macskának Shadow, Ginger, Siamese, Calico. Infection Tagben mindkettő látszik, mert ott az egérből macska lehet. A játék megjegyzi. A botok azt kapják, amit a legkevesebben viselnek. Csak külső, minden bunda egyforma méretű (`Skins`, `LookPicker`; a képeket a `tools/skin_sprites.py` festi át az alap rajzokból).

### Infection Tag

egy macska kezd, a többiek egerek (legfeljebb 12-en), nincs generátor, kapu és hatch. A lobbyban mindenki egér; a kezdő macska véletlen (bot is lehet), de a host a "First cat" listából választhat, a csatlakozott játékosok pedig kérhetik ("Ask to be the cat"), és a host engedi. Az egerek 10 mp előnyt kapnak. Akit a macska kampóra akaszt (vagy elvérzik), az 3 mp alatt macskává változik, közben nem mozdulhat, aztán ő is vadászik. Az idő 3:00-ról fogy, minden elkapott egér hozzáad: 60, 45, 34, 25, 19, 14 mp és így tovább (`Rules.infection_bonus()`). 25 mp-enként minden egér cincog: a macskák hallják, és egy gyűrű mutatja, hol volt akkor (nem követi). Az nyer, aki az idő végén még egér; ha mindenkit elkaptak, az utoljára elkapott. Az egérként és macskaként szerzett pontok összeadódnak. Kód: `scripts/game/infection.gd`, teszt: `infection`.

### Tooltipek

a lobbyban a módok, a pályák, a botok nehézsége és stratégiája, a First cat, és a Training gombjai fölé állva rövid leírás jelenik meg (`scripts/ui/tips.gd`).

### Settings, Controls

minden művelethez két billentyű vagy egérgomb állítható (`KeyBinds`, `ControlsPage`). Ha egy gomb már foglalt ugyanannál a szerepnél, a kettő helyet cserél; a "Reset to defaults" mindent visszaállít. A hintek, a tutorial és a szabálykönyv a beállított gombokat írja.

### Szabálykönyv

a Tutorial oldalon a "Read the rules" majdnem teljes ablakban, fejezetenként írja le a szabályokat (`scripts/ui/rule_book.gd`); a számai a `Rules`-ból jönnek.

### Tutorial

a főmenü Tutorial gombja alatt választható az egér (33 lecke) vagy a macska (18 lecke). Saját pályán (`maps/tutorial/`, `TutorialTheme`), egymás után veszi végig a szerep minden lehetőségét: a bal felső panel leírja a teendőt (a beállított billentyűkkel), nyíl mutatja a helyét, és a lecke akkor kész, amikor tényleg megcsináltad. Enter a következő lecke, Backspace az előző; ha közben meghalsz, a lecke újrakezdődik. A többi szereplőt a leckék mozgatják (`Tutorial.go()`), az üldözésben könnyű bot játszik. A hosszú munkák gyorsabbak (`Rules.TUTORIAL_HURRY`: generátor hatszoros, kapu háromszoros, gyógyítás, láda és kapálózás két és félszeres). Új lecke: egy sor a `tutorial_mouse.gd`-ben vagy a `tutorial_cat.gd`-ben, és hogy mit csinál benne a próbajátékos, a `tests/tutorial_test.gd`-ben.

### Cheatek

a lobbyban a Sandbox mellett bekapcsolható a Cheats (csak a host állítja, a meccsben mindenkinek szól). A meccsben a jobb felső Cheats gomb vagy az F1 nyitja a panelt (`CheatPanel`, a szerveren `Cheats`): Tab egész pálya, F köd, középső egérgomb teleport, V ghost mód; bármelyik karakter állapota (healthy, injured, dying); tárgy bármilyen minőségben, kézbe vagy a földre; és a legközelebbi generátor, kapu, láda, raklap vagy hatch (3,5 cellán belül) kész vagy eredeti állapotba. A ghost másfélszer gyorsabb, mindenen átmegy, nem üthető és semmit nem használ; szintet csak a lépcsőn végigmenve vált, az emeletről lesétálva a földre esik. Kikapcsolva a falban a legközelebbi szabad helyre kerül. A dev menüben is van ghost kapcsoló.

### Nevek

egy lobbyban nincs két egyforma név: a második Player neve Player 1, a harmadiké Player 2 (`Network._free_name()`).

## A meccs


### Mozgás és látás

- Mozgás falütközéssel, követő kamera. Az egér alapból sétál (6 cella/mp), Shifttel fut (10), Ctrl-lal guggol (3,5, és alacsonyabb lesz). A macska mindig 11,5-tel megy. A futás a viszonyítási alap, a macska sebessége a Dead by Daylight legtöbb killerének aránya (115%). A botok is csak a billentyűk 8 irányában mozognak (`EightWays`), így nem érnek oda rövidebb úton, mint egy ember; nézni bármerre tudnak.
- Súrlódás a falakkal: a fallal párhuzamosan haladva teljes a sebesség, a falnak nekinyomva lassabb (átlósan kb. 50%, 22,5 fokban kb. 81%). Aki nem fut neki a falnak, gyorsabban halad. Erőssége: `Rules.WALL_FRICTION`. Ami legfeljebb 7 pixelnyit áll az útba (`Rules.LEDGE`: a raklap széle, az ablakpárkány, egy sarok), azt a kör alakú karakter lassulás nélkül kikerüli (`PlayerCharacter._round_ledge()`), de csak ha mögötte tovább tud menni; a nagyobb dolog és a másik karakter megállítja. Teszt: `tests/ledge_test.gd` és a `ledges` jelenet (a pálya igazi ablakai és raklapjai mellett).
- A pálya széle: magas, lépcsőzetes sziklafal mindenhol, ahol a játéktér véget ér (`MapEdge`, a pálya belső üres részeinél és a pincék körül is), 8 cella alatt fokozatosan beleolvad a feketébe. A kamera ennyivel túlmegy a pálya szélén. Az emeletek körül nincs, ott a levegő van.
- Köd és látóvonal: az egerek 20 cellán belül körben (360 fok), a macska 25 cellán belül csak maga előtt, 150 fokban lát, és körben csak nagyon közel (3 cella). A macska arra néz, amerre az egérkurzor van, és ettől függetlenül mozog a WASD-vel; a látókúpja a kurzort követi (a saját gépen késleltetés nélkül, a szerver a szinkronizált célzásból számol). A falak takarnak: a látott területen kívül köd van, a falak ott csak halványan látszanak, a többi karakter pedig rejtve marad.
- Magasság: az álló egér és a macska 2, a guggoló egér 1 magas. A nézőnél nem alacsonyabb nem átlátszó fal mindent eltakar mögötte. Az alacsonyabb fal fölött át lehet látni, de a közvetlenül mögötte lévő sávot még eltakarja, mint a valóságban: a fal teteje fölött húzott látóvonal a fal mögött egyre lejjebb ér, és aki a vonal alatt marad (legfeljebb `Rules.HIDE_MARGIN` magasságnyi látszik ki belőle), az rejtve van. Ez a sáv annál hosszabb, minél messzebb van a néző a faltól (`Rules.hidden_zone()`). Így a falhoz bújó, a fallal azonos magasságú egér rejtve van (2 magas macska és guggoló egér alacsony falnál, 3 magas macska és álló egér közepes falnál), de ha a macska is odaáll a fal mellé, átlát. A ködben ez a sáv világosabb árnyékként látszik az alacsony falak mögött (azt mutatja, hol tud elbújni egy guggoló egér), és közeledve egyre kisebb lesz. A köd és az árnyékok mindig csak a tárgy túlsó oldalától kezdődnek: amire rálátunk (fal, szikla, sövény, fa, szekrény, lépcső), annak a teteje a köd és az árnyékok fölé rajzolódik, a hozzá kapcsolódó falcellákkal együtt legfeljebb 5 cellányira (`WorldMap.add_seen_tops()`, `draw_tops()`); ugyanígy az alacsony falak, amik fölött átnézünk. Így egy tárgy árnyéka nem lóg rá saját magára, és egy alacsony tárgy árnyéka sem esik egy magasabb tetejére.

### Vault és üldözés

- Vault (Space): ablakokon és kerítésréseken lehet átugrani; közben a karakter nem irányítható, és üthető. Az idők a Dead by Daylightéból indulnak ki (gyors 0,5, közepes 0,9, lassú 1,5, az egereké a mi tempónkra x0,7), de jobban elválnak egymástól, hogy érezni lehessen, melyik volt: gyors 0,25 mp, közepes 0,55 mp, lassú 1,4 mp. A macskáé a DBD-é: 1,7 mp. Gyors vault: legalább 6,25 cellányi egyenes nekifutás futva, egyenesen az ablaknak (a DBD 2,5 métere 4 m/s mellett, azaz 0,625 mp futás); csak ez tartja meg a lendületet. Közepes: minden más, amikor a futás gomb le van nyomva, bármilyen szögből és bármilyen rövid nekifutással (akkor is, ha a fal lefékezte). Lassú: csak ha nem fut (séta, guggolás, állóhely). Az értékek a `Rules`-ban vannak.
- Üldözés: egy egér addig van üldözésben, amíg a macska látja, és utána még 5 mp-ig (a szerver számolja a közös látásszabályokkal). A HUD-on CHASE jelzi. Dev tesztben, ha nincs macska, az egér mindig üldözésben van, hogy az ablakblokkolót ki lehessen próbálni.
- Hangos zaj: a gyors és a közepes vault hangos, a lassú teljesen hangtalan. A macska 3 mp-ig látja a köd fölött, hol történt (sárga lüktető jel), bárhol is van a pályán.
- Ablakblokkoló: ha egy egér ugyanazt az ablakot (vagy kerítésrést; a két cellája egy ablaknak számít) egy üldözésen belül 3-szor átugorja, az ablak 30 mp-re lezárul neki (a macskának és a többi egérnek nem). Ha a feloldás utáni 30 mp-ben újra átugorja, egyetlen ugrás után újra lezárul. Üldözésen kívül az ugrások nem számítanak. A lezárt ablakot az egér piros X-szel látja.

### Raklapok, generátorok, kapuk

- Raklapok (pallet): a loop-tile-ok réseiben és két szikla között (pályánként kb. 11-19). Minden pallet egyforma: a rés mindenhol pontosan 3 cella (a pályagenerálás a hosszabb réseket befalazza, a rövidebbeket kiszélesíti, vastag sziklán át legfeljebb 2 cella mélyen kivágva), a ledöntött pallet 48 x 20 px. Állva a rés egyik végénél a falnak támasztva áll (ott ütközik, a résen át lehet menni mellette), ledöntve az egész rést kitölti faltól falig. Az egér Space-szel ledönti (0,3 mp); ha a macska a rés hosszában, a pallet középvonalától legfeljebb 2 cellára áll, 2 mp-re kábult (közben a látása 3 cellás körre szűkül, 1 mp múlva kezd visszajönni, 2,4 mp alatt, négy lüktetéssel: `Rules.dazed_sight()`) lesz, átkerül a túloldalra, a cipelt egeret pedig elejti. A ledöntött palletet az egér átugorhatja (a vault szabályai szerint; a játék a pallet közepére rántja az ugráshoz), a macska nem, csak széttörheti (Space, 2,6 mp).
- Generátorok: 7 van a pályán, ebből annyit kell megjavítani, ahány egér van + 1 (legalább 2, legfeljebb 5, mint a DBD-ben 4 túlélővel 5). Javítás E-t nyomva tartva, egyedül 63 mp. Többen útban vannak egymásnak: ketten 1,5-szer, hárman 1,95-szor, négyen 2,28-szor olyan gyorsak, mint egy (`Rules.REPAIR_TOGETHER`; a Teamwork perk ezt megfordítja).
- Generátor rúgása: a macska Space-szel belerúghat egy elkezdett, de nem kész generátorba, annak egyik használható oldaláról (1,4 mp, közben nem mozoghat; a DBD 2 mp-e x0,7). Ez azonnal elveszi a teljes munka 5%-át, és a generátor visszafejlődik: szikrázik, serceg, a haladás íve piros, és másodpercenként a teljes 0,3%-át veszti (DBD: 0,28%), amíg egy egér hozzá nem ér (egy pillanatnyi javítás elég), vagy el nem fogy. Ami már visszafejlődik, azt nem lehet újra megrúgni, amíg egér nem nyúlt hozzá. A macska bot is rúg, ha elég közel jár hozzá (`CatBrain.KICK_RANGE`).
- Kijárati kapuk: kettő a pálya szélén, egymástól messze. Ha kész a szükséges generátor, áramot kapnak; a kapcsolónál E-t tartva 14 mp alatt nyílnak. Az első kapu kinyitásakor indul az összeomlás (84 mp), a végén minden bent maradt egér meghal. A nyitott kapun átlépő egér kijutott.

### Kampók, cipelés, gyógyítás

- Kampók és cipelés: a macska Space-szel felveszi a haldokló egeret (1,5 mp), sokkal lassabban viszi (70%, 8 cella/mp: egy futó egérnél lassabb), és egy szabad kampó mellett Space-szel felakasztja (1,2 mp). A kampóknak oldaluk van: a fal mellé kerülők csak a fallal szemközti oldalukon, a szabadon állók két szemközti oldalukon, a pince kampója mind a négy oldalán használható. Akasztani csak úgy lehet, ha a macska a kampó használható oldalán áll. A cipelt egér A/D váltogatásával 11 mp alatt kiszabadulhat (sebesülten, a macska 1,5 mp-re kábult lesz). A kampón két szakasz van (42-42 mp); a második szakaszban skill checkek jönnek, és a hibázás halál. A második akasztás már a második szakaszban kezdődik, a harmadik azonnal megöl. Egy másik egér E-vel 1 mp alatt leakasztja (sebesülten kerül le). Az első szakaszban az egér maga is megpróbálhat lejönni: E-t tartva 1,05 mp egy próba, 4% eséllyel, kampónként legfeljebb háromszor, és minden kudarc 14 mp-et vesz el a szakaszból.
- Rángatás: amíg a cipelt egér vergődik (A/D), a macskát 0,35-0,6 mp-ig egy véletlen irányba húzza, aztán 0,2-0,45 mp szünet jön (`Rules.WIGGLE_PULL*`). A húzás a macska sebességének 25%-a, és hozzáadódik ahhoz, amerre a játékos megy: oldalra eltéríti, szemből csak lassítja (75%), megállítani nem tudja. Álló macskát nem mozdít. A `carry` forgatókönyv ellenőrzi.
- Falon át látszó egerek (`Auras`): az egerek a ködön és falon át is látják a kampón lógó (piros) és a földre került (narancs) társukat, aki pedig kampón lóg, a földön fekszik vagy cipelik, az összes többit (zöld, a cipeltet is). Ha a társ nincs a képernyőn, a szélén nyíl mutat felé, az állapota ikonjával. Más szinten halványabb. A cipelt egeret a szabad társak nem látják, mert elárulná a macskát; a macska semmit sem lát ebből. Az `auras` forgatókönyv ellenőrzi.
- Kiáltás: akit a macska földre visz (vagy szekrényből kiránt), hosszan felkiált; ez 150 celláról is hallatszik, a többi hang 45-ről (`SoundBoard.FAR`).
- Kész generátor: mindenki hallja, bárhol van; az egerek együtt ujjonganak. Az idő alatt 6 mp-re megjelenik, hogy mennyi van hátra, és egy nyíl mutatja, merre van a befejezett generátor (`GeneratorNews`).
- Kezdőhelyek (`StartSpots`): meccs elején lehetőleg minden egér a macska terror rádiuszán (80 cella) kívül van; ha a pálya ehhez kicsi, amennyire telik. Az egerek közül néhányan véletlenül együtt, egymás látóterében is kezdhetnek (ketten gyakran, hárman ritkábban, négyen szinte soha). A chase módra ez nem vonatkozik.
- Nézelődés (`Spectator`): aki kijutott vagy meghalt, 2,5 mp múlva a még játékban lévő társait nézi, az ő szemükkel; A/D vagy kattintás vált. A macskát nem lehet nézni.
- Chat (`ChatBox`, `Network.chat`): a hostolt játék lobbyjában és a pontok mellett. Egy beszélgetés egy sessionhöz tartozik: megmarad a meccs alatt és utána, és mindenki ugyanazt látja, akár a pontoknál, akár már a lobbyban van. Aki később csatlakozik, megkapja az előzményt. Meccs közben nem lehet írni; Trainingben nincs chat.
- Gyógyítás: egy egér E-t tartva gyógyítja a sebesült vagy haldokló társát (11 mp egy szint). A felajánlott gomb mellett már előre látszik (sáv és százalék), mennyire van meggyógyítva. Akit gyógyítanak, az egy helyben áll és mást nem csinálhat (nem javít, nem gyógyít vissza), de a Shift lenyomásával azonnal kiszabadul és elfuthat; utána 0,8 mp-ig (`HEAL_BREAK_TIME`) nem fogható meg újra. Ami már kész, megmarad. A haldokló egér a földön kúszik (1,75 cella/mp, a futás 17,5%-a, mint a DBD 0,7 m/s-a; a kivérzési idő második felében fokozatosan 2,6 cella/mp-ig gyorsul), és elvérzik, ha összesen 168 mp-et tölt a földön (DBD: 240 mp x0,7). Ez az idő összeadódik: ha felgyógyítják vagy leveszik a kampóról, és újra leütik, onnan folytatódik, ahol abbamaradt. Cipelés és kampón lógás közben áll. A HUD mutatja, mennyi van hátra.
- Skill checkek: javítás és gyógyítás közben 4-12 mp-enként, és a kampó második szakaszában. Előtte egy "!" figyelmeztetés jelenik meg. Három minijáték van: **gyűrű** (egy mutató körbefut, Space a fehér ívben, az ív eleje "great"), **nyilak** (négy irány WASD-vel vagy nyilakkal, gyorsan és hiba nélkül), **csúszka** (oda-vissza mozgó jel, Space a zónában, a közepe "great"). Ha közben kész a munka, vagy az egér abbahagyja, a skill check eltűnik, és nem számít. A great +1% haladás, a hiba -10%, és hangos, mint a DBD-ben. Alapból mindig a gyűrű jön; a beállításokban választható a típus (Ring, Arrows, Slider, vagy Mixed: váltakozva mindhárom).

### Jelzések és nyomok

- Terror radius: a macska 80 cellás körzetében (a DBD 32 métere) az egér képernyőjének széle pirosan, szívverés-ütemre (dupla dobbanás) pulzál, lent középen egy szív dobog, és hallatszik a szívverés; már a körzet szélén is jól észrevehető (kb. 7 mp-cel azelőtt, hogy a macska odaérne), és minél közelebb a macska, annál erősebb és gyorsabb. A nyugodt zene közben lehalkul, hogy a szívverés hallatsszon. A falak nem árnyékolják, a macska a sajátját nem látja.
- Red stain (`RedStain`): a macska előtt, arra, amerre néz, 9 cella hosszú, 60 fokos piros fény esik a földre. A falaknál és sövényeknél megáll, de egy sarkon már akkor túlnyúlik, amikor a macska maga még nem látszik: ez figyelmezteti az egeret. A macska nem látja, elkábítva kialszik, és csak a látott területen rajzolódik ki. A szerver akkor is elküldi a macska helyét egy kliensnek, ha csak a fényéből látszik valami (`RedStain.visible_to()`). Az egér botok is észreveszik. Hossza és szöge: `Rules.RED_STAIN_LENGTH`, `RED_STAIN_ANGLE`.
- Visszaszámlálás (`PlayerCharacter.start_wait`, `StartCountdown`): a meccs elején 3 másodpercig senki sem mozoghat (`Rules.START_COUNTDOWN`), a macska ezalatt körülnézhet. Chase pályán a macska még 3 másodperccel később indul (`Rules.CHASE_HEAD_START`), az egér látja, mennyi van hátra. Az idő akkor indul, amikor az első karakter mozoghat. Dev tesztben csak a chase pályákon van.
- Karmolásnyomok: a futó egér (a futósebesség legalább 80%-ával) után 0,15 mp-enként karmolásnyom marad, ami 7 mp alatt halványul el. A nyomok szétszórtan jelennek meg: az útvonal körül 1,6 cellán belül (kicsit mögötte vagy előtte), és 30%-uk messzebb, bármely irányba elkóborol (legfeljebb 3,2 cellára), mindig nyílt talajon, ahová az egér egyenesen eljuthatott volna, a saját szintjén. Így egy elágazásnál a nyomokból nem látszik elsőre, merre fordult az egér; a macskának néha rossz irányba kell elindulnia, hogy rájöjjön. Csak a macska látja, a köd alatt, vagyis ott, ahová ellát. Sétálva és guggolva nincs nyom.
- Bloodlust: minél tovább tart egy üldözés, annál gyorsabb a macska: 15, 25 és 35 mp után +0,5, +1 és +1,5 cella/mp (a DBD +0,2/+0,4/+0,6 m/s-a átváltva). Találat, kábulás, raklaptörés vagy az üldözés elvesztése (5 mp-ig nem látja az egeret) nullázza.
- Vérnyomok: a sérült, haldokló vagy cipelt egér 0,6 mp-enként vércseppet hagy (állva is), ami 7 mp alatt halványul el. Csak a macska látja, a köd alatt.
- Varjak: ha egy egér 30 mp-ig egy helyben áll, és nem csinál semmit, 4 mp-enként varjak röppennek fel körülötte; mindenki látja.

### Hatch, szekrények, ládák, tárgyak

- Hatch: egy rejtett menekülőnyílás a pályán. Akkor nyílik ki, ha már csak egy egér van játékban (és a meccsen több egér volt, vagy kész egy generátor). Az egér Space-szel beugrik és kijut; a macska Space-szel bezárhatja, ettől a kapuk áramot kapnak, és indul az összeomlás. A nyitott hatch-et az egerek a köd fölött is látják.
- Szekrények (lockerek): a főépületben (2), a shackben (1) és a tile-ok kb. 30%-án. Egy szekrény két cella széles, a hátával a falnak (a pályagenerálás utolsó lépése, `MapGenerator.pair_lockers()`, párba rendezi őket a fal mentén, vagy a szomszéd szabad cellával egészíti ki; ahol nincs hely kettőnek, ott elmarad). Csak az ajtajuk felől használhatók (a nyitott oldal felé néznek). Az egér Space-szel bebújik (1,2 mp, csendben), Space-szel kijön oda, ahonnan bement (1,5 mp, csendben, előbb kikukucskál); a futás gombot tartva mindkettő egyetlen ugrás (0,2 mp), de hangos. Bent láthatatlan, nem üthető, nem vérzik, de a terror radiust érzi, és körben, 360 fokban kilát: a saját szekrénye nem takar előle (külön látástestje van, `WorldMap.bodies_under()`), a falak igen. A macska Space-szel kinyitja és átnézi (1,2 mp); ha bent talál egeret, amint az ajtó kinyílt (kb. 0,5 mp), megragadja, kihúzza és a vállára veszi (1,4 mp). Ha az egeret bebújás vagy kimászás közben ütik meg, a szekrény elé esik vissza.
- Ládák: pályánként 3 láda, mindig egy fal mellé téve (zárral a szabad oldal felé); csak ha sehol nincs hely fal mellett, akkor a nyílt terepre. Az egér E-t nyomva tartva 7 mp alatt kinyitja, csak elölről (a zár felől) (a DBD 10 mp-e x0,7). A talált tárgy a ládán marad, amíg valaki fel nem veszi.
- Tárgyak a földön (`GroundItems`): az E egy új lenyomásával lehet felvenni egy tárgyat (a felirat írja a minőségét és hogy hány százalékos), G-vel letenni; akinél már van, az kicseréli. Egynél több egér is használhatja így ugyanazt, a töltete megmarad. A lemerült tárgy nem tűnik el, 0%-kal megmarad. A földön és a ládán csak az ikonja látszik; a ritkasága színe és a százaléka akkor jelenik meg, amikor az egér ott áll, ahonnan felveheti. A kézben lévőé a jobb alsó sarokban van. A Test map bal felső részén minden tárgy minden minőségben ott van egymás mellett.
- Tárgyak: a jobb egérgombot nyomva tartva használja az egér. Négy minőség van (`Rules.Quality`): common (barna), uncommon (zöld), rare (kék), epic (piros), a ládából 45 / 30 / 18 / 7% eséllyel. A számok saját értékek:

| Tárgy | Common | Uncommon | Rare | Epic |
|---|---|---|---|---|
| Medkit: gyógyítás sebessége; hány gyógyításra elég | x1,1; 1 | x1,25; 1,5 | x1,4; 2 | x1,6; 3 |
| Toolbox: javítás sebessége; meddig tart | +40%; 16 mp | +50%; 18 mp | +60%; 21 mp | +75%; 24 mp |
| Térkép: rádiusz; meddig tart | 100 cella; 3,5 mp | 125 cella; 4,5 mp | 160 cella; 5,5 mp | egész pálya; 7 mp |
| Játékegér: meddig fut | 32 cella | 40 cella | 48 cella | 60 cella |
| Puha zokni: töltet (futás mp-ben) | 8 | 10 | 13 | 16 |
| Zseblámpa: meddig világít; hatótáv; vakítás ideje | 10 mp; 11 cella; 1,7 mp | 11,5 mp; 12 cella; 1,5 mp | 13 mp; 13 cella; 1,35 mp | 15 mp; 14 cella; 1,2 mp |

- Medkit: helyben állva gyógyítja magát (pontosan annyi teljes gyógyításra elég, amennyi a táblázatban van: a skill checkek ezen nem változtatnak). Toolbox: javítás közben. Térkép: használat közben mutatja a nem kész generátorokat, a kapukat, a még ki nem nyitott ládákat, és ha már nyitva van, a hatch-et: a képernyőn a köd fölött karikával, azon kívül a képernyő szélén ikonos nyíllal (közelebb nagyobb).
- Felhúzós játékegér (`ToyMice`): egyszer indítható. Arra indul, amerre az egér néz, egyenesen, futósebességgel, és ugyanolyan karmolásnyomokat hagy, mint egy futó egér. Ha akadályba ér vagy lejár, felborul és ott marad. Ha a macska megüti (menet közben vagy már fekve), darabokra esik, a darabjai a földön maradnak.
- Puha zokni: futás közben használva egyáltalán nem marad karmolásnyom, és a lépések nem hallatszanak. A vaultot nem halkítja: a gyors és a közepes ugyanolyan hangos, mint nélküle.
- Zseblámpa (`Flashlights`): katt-katt hanggal kapcsol be, közben csak sétálni lehet, és az egér a kurzor felé néz. A hatótáv a látható fénysugár hossza: amelyik macskához odaér a vége, azt már vakítja. Ha a fény olyan macskát ér, amelyik felé néz, a macska feje körül egy vándorló fénypont jelenik meg: a kurzort azon tartva telik a vakítás. A nyaláb egyre szűkül, a végén egy pillanatra vonallá, aztán felvillan. A macska képernyője közben egyre fehérebb (`DazzleOverlay`), a vakítás után 1,6 mp-ig teljesen fehér, és elejti a cipelt egeret. A pont mellett világítva a vakítás megáll, fény nélkül vagy elfordulva mp-enként 35%-ot csökken. Akárhányszor megismételhető.

### Hangok és jelzések

- Hangok (a többségüket a `tools/make_sounds.py` generálja az `assets/sounds/` mappába; bármelyik lecserélhető azonos nevű valódi felvételre): lépések a látható karakterektől (3 cellánként, futva hangosabban, guggolva nincs), vault, ütés, raklap ledöntése és törése, kampó, szekrény, varjak, kész generátor, a nyíló kapu, elrontott skill check durranása (ezek a szerverről mindenkihez eljutnak, és távolsággal halkulnak), a javítás alatt álló generátor zúgása (egyre hangosabb), a skill check figyelmeztetése és eredménye, valamint a terror radius szívverése (az egérnek, a közelséggel erősödik).
- Tárgyak a ködben: a használható tárgyaknak nincs kiemelő körvonaluk vagy ikonjuk, maguk a sprite-ok mutatják, mi az és melyik oldaláról lehet használni (lásd a pixel art részt). Az állapotuk (a javítás haladása) csak ott látszik, ahol a karakter lát. A macska a ködön át is halványan látja a generátorokat, kampókat, szekrényeket, álló raklapokat és a ki nem nyitott ládákat, a saját sprite-jukkal (a pálya része). Az egerek viszont, mint a DBD-ben az aurákat, csak rövid ideig: a meccs elején 5 mp-ig a generátorokat (a ködön át, a saját színükben izzva), a kapuk áram alá kerülésekor 5 mp-ig a kijárati kapukat (zöld derengés a kapu hosszában), képernyőszéli "G" és "E" nyilakkal; egyébként csak azt, amire a karakterük ránéz, a többire emlékezniük kell. A lépcsők megtartják a fokvonalaikat és a bejáratnál az UP vagy DOWN nyilat.
- Felvett hangok és zene (mind CC0, a forrásuk: `assets/sounds/CREDITS.md`): a lépések talaj szerint (fű, fapadló, beton; öt-öt változat), az ütés, a vault, a raklap, a nyíló kapu, a varjak, a generátor járása és rúgása, a szekrény és a láda ajtaja, a felkapás és a kampó; az egér felnyikkan, ha megütik; a macska nyávog, ha elkábul, és dorombol, ha felakasztott valakit; a pályán erdőzúgás és tücskök szólnak. Meccs közben halk zene megy (`MatchMusic`), üldözéskor átúszik egy feszültebbre. A Settings "Music" és "World sounds" pontjával halkíthatók vagy kikapcsolhatók.
- Képernyőszéli nyilak a macskának: a képernyőn kívüli, nem kész generátorok felé sárga "G", cipelés közben a 4 legközelebbi szabad kampó felé piros "H", friss hangos zaj felé villogó narancs "!", varjak felé "v". Minél közelebb van a cél, annál nagyobb a nyíl és rajta az ikon (14 cellán belül 1,7-szeres, 100-tól 0,75-szörös). A nyíl ott ül, ahol a képernyő közepéből a cél felé húzott vonal kilép a képből, és közelebbi célnál erősebb.
- A karmolásnyomokat és a vérnyomokat a szerver állítja elő, és csak a macska gépére küldi.
- Generátorok: a tetejükön négy dugattyú a haladással egyre több és egyre gyorsabban pumpál, a zakatolásuk egyre hangosabb. A kész generátor környékén felgyulladnak a lámpák: a ház lámpái, vagy a szabadban a sajátja és a közeli oszlopoké (`GeneratorLights`).

### Pontok és a meccs vége

- Pontok: a szerver négy kategóriában gyűjti, ki mit csinált (`MatchStats`; `Rules.SCORES`, kategóriánként `Rules.SCORE_CAP` a legtöbb). A meccs végén előbb az eredmény látszik, aztán a pontszámok (a Continue gombra vagy 8 mp után). Amikor már mindenki továbblépett, a host gépe mindenkit a lobbyba visz, ahol a pontszámok még nyitva vannak: onnan ki-ki maga lép a lobbyba vagy a főmenübe.
- Chase mód (1v1): a lobbyban a Chase mód. Két játékos kell (bármelyik lehet bot): egy egér és egy macska; Sandboxban több is lehet, ilyenkor akkor van vége, ha minden egér a földön van. A presetek mellett van véletlen chase pálya is (`MapLayouts.CHASE_RANDOM`), minden tile-on más akadállyal. Nincs generátor, kampó, láda, szekrény és kapu; a meccs addig tart, amíg az egér a földre nem kerül (két ütés). A végén az idő látszik, és az adott pályán ebben a munkamenetben futott üldözések listája, a leghosszabb elöl. A lobbyba visszatérve két ember szerepe felcserélődik. A pályák (`MapLayouts.CHASE_LAYOUTS`, `ChaseTheme`) 80 x 80 cellásak, a többi pálya szerkeszthető jeleneteiből állnak, és mindig pontosan ugyanolyanok, hogy az idők összehasonlíthatók legyenek.
- Meccs vége: ha már egyetlen egér sincs játékban (mind kijutott vagy meghalt). Több kijutott: az egerek nyernek; több halt meg: a macska; ugyanannyi: döntetlen. Ha a macska kilép, az egerek nyernek.
- A munkák idejét a DBD-ből arányosítottuk (x0,7: generátor 90, kapu 20, gyógyítás 16, kampószakasz 60, vergődés 16, összeomlás 120 mp a DBD-ben). Ami viszont egy üldözésben az egér előnyét adja (a macska ütés utáni lassulása, az eltalált egér gyorsulása, kábulás, raklaptörés, a macska vaultja, bloodlust), az a DBD teljes ideje: a sebességek is a DBD arányai, így rövidítve az egerek minden előnyük harmadát elvesztették. Botokkal mérve (hard a hard ellen) egy üldözés így átlag 25 mp, előtte 18 volt. A felvétel, akasztás, leakasztás és a cipelési lassítás saját érték. Mind a `Rules`-ban van.
