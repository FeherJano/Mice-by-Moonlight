# Botok

Az egér botok (`MouseBrain`) úgy játszanak, mint egy játékos: ugyanazt az inputot töltik ki (mozgás, futás, guggolás, Space, E, tárgy), és csak azt tudják, amit az egerük: a macskát csak akkor, ha látják (emlékeznek, hol látták utoljára), a csapattársak állapotát és helyét (mintha beszélnének egymással), a pálya tárgyait. Útkeresés: navmesh a pálya valódi alakjaiból (`NavGrid`, a ferde és íves falakat is pontosan követi), az ablakokon és ledöntött raklapokon át is (Space-szel ugranak), lépcsőkön át másik szintre; ahol szabad az út, levágják a kanyarokat, és ha elakadnak, kitérnek.

Ha a macska fenyegeti őket (látják és közel van, vagy üldözik őket), menekülnek: olyan pontot választanak, ahová előbb érnek oda, mint a macska, és lehetőleg egy raklap vagy ablak kerül közéjük; átugorják az ablakokat, és a raklapot akkor dobják le, amikor a macska a másik oldalon közeledik. Szekrénybe bújnak, ha a macska épp nem látja őket, és van 10 cellán belül olyan, ahová előbb érnek oda: hogy mekkora eséllyel, az a stílustól függ, és nő, ha sebesültek, vagy ha már lerázták a macskát. Egyébként a legjobb pontszámú célt követik: generátor javítása, társ leakasztása, gyógyítása (a haldoklót is), kapunyitás, menekülés a kapun vagy a hatch-en, közeli láda, földön heverő jobb tárgy (cserélnek is), önmaguk gyógyítása, a macska elcsalása egy bajban lévő társtól, felfedezés. A pontszám a cél sürgősségéből, a távolságból (valódi útvonalhosszból) és a stílus súlyaiból jön; a botok "lefoglalják", amire mennek, így nem ugyanazt a társat mentik és nem ugyanazt a generátort javítják mind. Zseblámpával azt a macskát vakítják, amelyik társat cipel (az ügyesebb macskabot ilyenkor elfordul). A terror radiusban óvatosabbak (sétálnak, guggolnak, a stílustól függő határig). Cipelve vergődnek, a földön először erőt gyűjtenek 95%-ig, aztán a társak felé kúsznak (a közeli macskától el), a kampón és javítás közben a skill checkeket ők maguk oldják meg (kb. 85% siker, az objective-nak több great).

## Perkek, tárgyak, egyéniség

**Perkek és tárgyak (`BotHabits`).** Minden perknek és tárgynak egy kis osztálya van (`Habit`), amelyet a botok döntés közben megkérdeznek: mennyit ér egy cél (`weigh`, a csapat perkjeire `weigh_for_team`), van-e új lehetőség (`options`), mi legyen végül a billentyűkkel (`finish`), mennyit ér most a tárgy (`worth`), a macskánál pedig a számai (`tune`) és mit tegyen, ha nincs jobb dolga (`idle`). Az egerek a csapattársak perkjeit ismerik (a lobbyban is látszanak), a másik oldalét nem.
- **Self-care**: ha csend van, félrevonul és meggyógyítja magát; a többiek ritkábban mennek oda hozzá.
- **Teamwork**: ha a csapatban van ilyen, messziről is összeállnak egy generátornál, legfeljebb hárman.
- **Kindred**: ha a kampó közelében nem látszik a macska, szabad az út, bátrabban mennek menteni.
- **Sprint burst**: tartogatja. A macska elől sétálva hátrál, és csak az utolsó pillanatban lövell ki, amikor egy most induló kitörés még épp nem érné el (a távolság a szabályok sebességeiből és a bot reakcióidejéből jön ki). Macska nélkül akkor fut el vele, ha hosszú az út, vagy ahová megy, ott elég sokáig áll, hogy újra feltöltődjön. Menteni és kijutni mindig fut. Az easy bot nem tartogatja.
- **Sharp claws, Bulldozer**: tovább üldöz, a Bulldozer nem vár a raklapoknál. **Heavy paws**: messzebbről is odamegy rúgni. **Insidious**: a kampó vagy egy elkezdett generátor közelében, lehetőleg sarok mögött, mozdulatlanul lesben áll.
- **Tárgyak**: a medkit a sebesültnek ér többet, a toolbox addig, amíg van mit javítani; a játékegeret menekülés közben használják, amikor a macska nem látja őket; a távcsövet javítás közben, ha szívverést hallanak, de a macskát nem látják.

**Új perk vagy tárgy**: egy sor a `PERKS` vagy az `ITEMS` táblában, és egy osztály azzal, amit másképp csinálnak tőle a botok (ha semmit, akkor a sima `Habit`). A `habits` scenario hibát jelez, ha egy perknek vagy tárgynak nincs sora. A számokat a botok a `Rules`-ból és a szabályokból számolják (például `MatchRules.crew_speed()`: mennyit tesz hozzá még egy egér egy generátornál), ezért egy megváltozott számhoz maguktól alkalmazkodnak.

**Egyéniség.** Minden bot kap a meccs elején egy kis egyéniséget: mennyire engedi közel a macskát, mennyire kerüli a társait futás közben, és 20 mp-enként változó szeszélyt, ami legfeljebb 15%-kal tolja el a célok pontszámát. Így közel egyforma lehetőségek közül nem mind ugyanazt választják, de egy sokkal jobbat egyik sem hagy ki. Menekülésnél a 14 cellán belüli társak iránya levonást ér (`_crowd()`, `ChaseMap.escape()`), így a csoport szétszóródik, ha van több jó út. Infection Tagben nem mennek oda az üldözött társhoz, és felfedezéskor egymástól is távolabbi helyet keresnek. Hét fős bot-meccseken az az idő, amit egy egér 5 cellán belül töltött egy másiktól, 51%-ról 11-15%-ra csökkent, üldözés közben 32%-ról 3% alá.

## Stílusok és szintek

Stílusok (a lobbyban és a dev menüben botonként állítható, hálózaton `--bot-style=`):
- **Balanced**: mindenből egy kicsit.
- **Objective**: a generátorok az elsők; a terror radiusban is javít tovább, inkább elbújik, mint fut, korán és biztonságosan dobja a raklapot; mást csak akkor ment, ha senki más.
- **Altruist**: leakaszt, gyógyít, felsegít; ha a macska a kampó mellett áll (camp), kivár.
- **Chaser**: a macska figyelmét keresi: odamegy, ahol egy társát üldözik, és minél tovább körbe vezeti a macskát raklapok és ablakok körül; a raklapot késve dobja (kábításra megy).

A macska bot (`CatBrain`) is csak azt tudja, amit egy macska: az egereket csak akkor, ha a látókúpjában (vagy a rövid körkörös látásában) vannak; a hangos zajokat (gyors vault, raklap, elrontott skill check, szekrénybe rohanás), a varjakat, a karmolás- és vérnyomokat; hogy mely generátorok készek (HUD); és a közelben (32 cella) javított generátorok zúgását. Járőrözik a generátorok között (a megismert haladás, az utolsó látogatás óta eltelt idő és a távolság szerint), körbenéz, a zajokhoz, a varjakhoz, a hallott javításhoz és a friss nyomokhoz megy. Üldözéskor a futó egér elé céloz, közelről üt, messzebbről kitör (csak ha nincs fal közöttük), a ledöntött raklapot széttöri, és álló raklapnál néha kivár (a raklap-mindgame). Ha elveszíti az egeret, oda megy, amerre az tartott, aztán nyomról nyomra követi, amíg frissek (legfeljebb 30 mp), néha benéz a közeli szekrényekbe. A leütött egeret felveszi, és a legrövidebb úton elérhető kampóra viszi. Kapuk áram alatt: a kapcsolókat őrzi; nyitott hatch: bezárja.

Macska stílusok:
- **Balanced**: mindenből egy kicsit; akasztás után továbbmegy, a hosszú üldözést (30 mp találat nélkül) feladja.
- **Patroller**: a legjobban haladó és egymáshoz közeli generátorokat őrzi szoros körben, hamarabb (22 mp) feladja az üldözést, hogy visszatérjen hozzájuk.
- **Hunter**: folyton mozog, kóborol, hosszan (60 mp) és agresszívan üldöz, korán tör ki, alig tiszteli a raklapot (többször kábul el), akasztás után azonnal továbbáll.
- **Camper**: a felakasztott egér közelében (kb. 9 cella) marad, a mentőre vadászik, utána a leakasztott egeret üldözi (tunnel); a pince kampóját szereti.

**Nehézség (`BotSkill`).** Három szint van, a lobbyban és a dev menüben botonként, indításkor `--bot-level=` kapcsolóval állítható. Egy szint négy szám: előre gondolkodik-e, milyen gyakran próbál cselt, mennyit késik a reakciója, és mennyire üt mellé. Új szint = egy új sor.
- **Hard** (alap): előre gondolkodik. A macska oda fut, ahol a két út találkozik, levágja a kanyart, ha látszik, merre tart az egér, a másik oldalról kerül egy akadálynál, ha az rövidebbre fogja az egeret, néha elindul az egyik irányba és visszafordul, a raklap mögött váró egérnél pedig megáll a raklap előtt, hogy a semmire dobják le. Az egér több lépésre előre megnézi, hová ér oda a macska előtt, akármerre jön is az (`ChaseMap.escape()`): így lesz egy kunyhóból kör, a szembejövő macskából visszafordulás; ha nem látszik, merről jön a macska, a sarkon kivár, raklap mögött megáll és a macskára dobja, a kitörés elől néha oldalra lép, és miután lerázta a macskát, még 7 mp-ig nem sétál vissza elé.
- **Normal**: ugyanez, de késve reagál, ritkábban cselez, néha mellé üt.
- **Easy**: csak az után fut, amit lát (vagy az elől), lassan vesz észre dolgokat, megtorpan, amikor irányt vált, és sokszor mellé üt.

A `python tools/duel.py` sok egy az egy elleni üldözést játszat le a botokkal, és kiírja, meddig bírja az egér (két találatig). Három pályán, páronként kb. 30 üldözésből, átlag másodpercben (a szórás miatt 2-3 mp eltérés még véletlen):

| | easy egér | normal egér | hard egér |
|---|---|---|---|
| easy macska | 23 | 21 | 26 |
| normal macska | 18 | 17 | 20 |
| hard macska | 12 | 15 | 16 |

A macska szintjei között nagy a különbség, az egeréi között kisebb. Emberi ellenféllel még nem mértük.

Néhány tesztmeccs eredménye (4 bot egér, a négy egér-stílus, 300 mp, két pályán): a patroller 2-4 generátornál megállította a javítást, a balanced és a hunter 2-4 egeret akasztott fel, a camper kevesebbet (miközben táboroz, elkészülnek a generátorok, mint a DBD-ben). Dev módban a "Show what the bots think" kapcsoló mutatja a botok útvonalát és szándékát. Az `aimatch` dev scenario négy bot egeret (mind a négy stílus) enged a bot macska ellen, és stílusonként kiírja, mit csináltak (javítás, gyógyítás, leakasztás, üldözésben töltött idő, találatok, raklapok, kábítások, akasztások).
