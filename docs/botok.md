# Botok

Az egér botok (`MouseBrain`) úgy játszanak, mint egy játékos: ugyanazt az inputot töltik ki (mozgás, futás, guggolás, Space, E, tárgy), és csak azt tudják, amit az egerük: a macskát csak akkor, ha látják (emlékeznek, hol látták utoljára), a csapattársak állapotát és helyét (mintha beszélnének egymással), a pálya tárgyait. Útkeresés: navmesh a pálya valódi alakjaiból (`NavGrid`, a ferde és íves falakat is pontosan követi), az ablakokon és ledöntött raklapokon át is (Space-szel ugranak), lépcsőkön át másik szintre; ahol szabad az út, levágják a kanyarokat, és ha elakadnak, kitérnek.

Ha a macska fenyegeti őket (látják és közel van, vagy üldözik őket), menekülnek: olyan pontot választanak, ahová előbb érnek oda, mint a macska, és lehetőleg egy raklap vagy ablak kerül közéjük; átugorják az ablakokat, és a raklapot akkor dobják le, amikor a macska a másik oldalon közeledik. Néha (stílustól függően) szekrénybe bújnak, ha a macska még nem látta őket. Egyébként a legjobb pontszámú célt követik: generátor javítása, társ leakasztása, gyógyítása (a haldoklót is), kapunyitás, menekülés a kapun vagy a hatch-en, láda, földön heverő tárgy, saját medkit, a macska elcsalása egy bajban lévő társtól, felfedezés. A pontszám a cél sürgősségéből, a távolságból (valódi útvonalhosszból) és a stílus súlyaiból jön; a botok "lefoglalják", amire mennek, így nem ugyanazt a társat mentik és nem ugyanazt a generátort javítják mind. Menekülés közben, ha a macska épp nem látja őket, használják a zoknit és a játékegeret; zseblámpával azt a macskát vakítják, amelyik társat cipel (az ügyesebb macskabot ilyenkor elfordul). A terror radiusban óvatosabbak (sétálnak, guggolnak, a stílustól függő határig). Cipelve vergődnek, a földön kúsznak (a macskától el, a társak felé), a kampón és javítás közben a skill checkeket ők maguk oldják meg (kb. 85% siker, az objective-nak több great).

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
