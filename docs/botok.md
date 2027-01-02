# Botok

Az egér botok (`MouseBrain`) úgy játszanak, mint egy játékos: ugyanazt az inputot töltik ki (mozgás, futás, guggolás, Space, E, tárgy), és csak azt tudják, amit az egerük: a macskát csak akkor, ha látják (emlékeznek, hol látták utoljára), a csapattársak állapotát és helyét (mintha beszélnének egymással), a pálya tárgyait. Útkeresés: navmesh a pálya valódi alakjaiból (`NavGrid`, a ferde és íves falakat is pontosan követi), az ablakokon és ledöntött raklapokon át is (Space-szel ugranak), lépcsőkön át másik szintre; ahol szabad az út, levágják a kanyarokat, és ha elakadnak, kitérnek.

Ha a macska fenyegeti őket (látják és közel van, vagy üldözik őket), menekülnek: olyan pontot választanak, ahová előbb érnek oda, mint a macska, és lehetőleg egy raklap vagy ablak kerül közéjük; átugorják az ablakokat, és a raklapot akkor dobják le, amikor a macska a másik oldalon közeledik. Szekrénybe bújnak, ha a macska épp nem látja őket, és van 10 cellán belül olyan, ahová előbb érnek oda: hogy mekkora eséllyel, az függ a helyzettől, és nő, ha sebesültek, vagy ha már lerázták a macskát. Egyébként a legjobb pontszámú célt követik: generátor javítása, társ leakasztása, gyógyítása (a haldoklót is), kapunyitás, menekülés a kapun vagy a hatch-en, közeli láda, földön heverő jobb tárgy (cserélnek is), önmaguk gyógyítása, a macska elcsalása egy bajban lévő társtól, felfedezés. A pontszám a cél sürgősségéből, a távolságból (valódi útvonalhosszból) és a célok súlyaiból jön; a botok "lefoglalják", amire mennek, így nem ugyanazt a társat mentik és nem ugyanazt a generátort javítják mind. Zseblámpával azt a macskát vakítják, amelyik társat cipel (az ügyesebb macskabot ilyenkor elfordul). A terror radiusban óvatosabbak (sétálnak, guggolnak). Cipelve vergődnek, a földön először erőt gyűjtenek 95%-ig, aztán a társak felé kúsznak (a közeli macskától el), a kampón és javítás közben a skill checkeket ők maguk oldják meg (kb. 85% siker, az objective-nak több great).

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

## A macska bot és a szintek

Választható stratégia nincs: egyféle, mindent tudó bot van macskából és egérből is, és a helyzet dönti el, mit csinál. (Alfajok később erre épülhetnek: a célok súlyai a `MouseBrain.WEIGHTS`-ben, a macska értékei a `CatPlan`-ban vannak.)

A macska bot (`CatBrain`) is csak azt tudja, amit egy macska: az egereket csak akkor, ha a látókúpjában (vagy a rövid körkörös látásában) vannak; a hangos zajokat (gyors vault, raklap, elrontott skill check, szekrénybe rohanás), a varjakat, a karmolás- és vérnyomokat; hogy mely generátorok készek (HUD); és a közelben (32 cella) javított generátorok zúgását. Járőrözik a generátorok között (a megismert haladás, az utolsó látogatás óta eltelt idő és a távolság szerint), körbenéz, a zajokhoz, a varjakhoz, a hallott javításhoz és a friss nyomokhoz megy. Üldözéskor a futó egér elé céloz, közelről üt, messzebbről kitör (csak ha nincs fal közöttük), a ledöntött raklapot széttöri, és álló raklapnál néha kivár (a raklap-mindgame). Ha elveszíti az egeret, oda megy, amerre az tartott, aztán nyomról nyomra követi, amíg frissek (legfeljebb 30 mp), néha benéz a közeli szekrényekbe. A leütött egeret felveszi, és a legrövidebb úton elérhető kampóra viszi. Kapuk áram alatt: a kapcsolókat őrzi; nyitott hatch: bezárja.

**Nehézség (`BotSkill`).** A lobbyban és a dev menüben botonként, indításkor `--bot-level=` kapcsolóval állítható. Egy szint egy sor szám (`TRAITS`): milyen gyakran cselez, tanul-e, mennyit késik, tétovázik-e, hány ütést ront el, mennyire üt mellé, milyen gyakran ugrik rossz sebességgel, tér ki az ütés elől, ront el vagy talál el tökéletesen egy skill checket, és gondol a társaira. Mindegyik ugyanúgy gondolkodik, csak rosszabbul.
- **Easy**: rendesen játszik, de néha megáll egy pillanatra döntés előtt, alig cselez, sok ütést túl korán vagy túl későn indít. Az egér néha lassan ugrik át az ablakon, vagy csattanva bújik a szekrénybe.
- **Normal**: sosem tétovázik, próbál cselezni, nagyon ritkán hibázik.
- **Hard** (alap): a legrövidebb úton megy, pontosan üt, sokat cselez, és megtanulja, melyik csel kin működik.
- **Cheater** (csak macska): mindig tudja, hol vannak az egerek, és az emberek nagyobb ütési távolságával üt (`PlayerCharacter.hits_like_a_person()`).

**A macska cselei (`CatBrain._tricks_here()`, `TrickBook`).**
- *wait*: megáll a raklap előtt, hogy a semmire dobják le.
- *fake_pallet*: nekiindul, mintha alá menne, és az utolsó pillanatban visszalép.
- *round_pallet*: megkerüli a raklapot, ha az legfeljebb 9 cellával hosszabb út.
- *turn_back*: elindul az egyik irányba, és visszafordul.
- *cut_back*: a túloldalról vág elé annak, aki csak fut körbe.
- *hide_stain*: elfordulva fut, hogy a red stain ne árulja el. Ilyenkor ő sem lát előre, ezért csak akkor teszi, ha biztosan tudja, hol az egér.
- *false_stain*: másfelé néz, mint amerre megy.

Minden csel után felírja, mennyit hozott az adott egér ellen: közelebb került-e, talált-e. A többi egérnél is számít, de kevesebbet. Legközelebb azt választja, ami beválik, a bizonytalanokat néha újra kipróbálja. Aki sosem számít a visszafordulásra, az ellen egyre többször fordul vissza, akinél nem működik, annál felhagy vele. A tanultak a meccs végéig élnek.

**A macska időbeosztása (`CatPlan`).** Minden lehetőségnél azt nézi, mennyit ér, és hány másodpercbe kerül; azt teszi, ami másodpercenként a legtöbbet hozza.
- *Kit üldözzön*: az első kampó 0,3, a második 0,42, a harmadik (a halál) 1 életet ér. Számít, hány ütés kell még, milyen messze van, hány raklap és ablak van körülötte, és hogy ez az egér eddig mennyi ideig bírta egy-egy ütésig. Aki generátort javít, az többet ér.
- *Meddig*: a hosszú üldözés egyre drágább. Abbahagyja, ha van könnyebb célpont, vagy ha egy hallott generátor többet ér; akit elengedett, azt 8 mp-ig békén hagyja.
- *Rúgás*: csak ha a visszavett munka többet ér, mint az idő. Ha közben egeret is lát, akkor az üldözés elvesztegetett másodperceit és az elszökés esélyét is levonja.
- *A kampónál maradás*: minél többen javíthatnak közben, annál rövidebb ideig éri meg.
- *Kereséskor*: ha egy generátornál az imént még dolgoztak, de nincs nyom, akkor az egér gyalog ment el. Körülnéz a közeli takarások mögött, néha a szekrényekben is.
- *Az egerek cselei ellen*: aki elől gyakran ellépnek, arra közelebbről tör ki; ha a zajok helyén sosem talál senkit, egyre kevesebbnek hisz; cipelés közben kerüli a raklapot, amelynél egér áll, és megüti, aki elé áll.

**Az egerek egymásért (`MouseHelp`).** A kockázatot a `MatchSense` méri: hányan élnek, ki hányadik kampójánál tart, hány generátor van hátra. Másképp dönt, aki utolsónak maradt. A csapat is számít: a kampón lógóért idejében elindul valaki, és nyitott kapunál sem hagynak ott senkit, akin még nagyobb eséllyel segítenek, mint amekkorával a saját életüket elvesztik (`worth_staying()`). Ha már csak ők halnának meg, kimennek.
- *flash*: zseblámpával elvakítja a cipelő vagy éppen felvevő macskát.
- *pallet save*: a macska útjába eső raklaphoz áll, és rádobja.
- *block*: a cipelő macska elé áll, ha az így nyert idővel a társ kiszabadulhat.
- *shield*: felfog egy ütést annak, aki az utolsó kampója előtt van.
- *noise*: messzebb becsap egy szekrényt, hogy elcsalja a macskát.
- *shadow*: tisztes távolságból követi az üldözést, hogy kéznél legyen.

**Raklapok (`PalletGame`).** Ha a raklap már ledőlt, a macska eldönti, hogy széttöri vagy megkerüli. A gyengét, amely körül nem lehet sokáig futni, otthagyja. A jót széttöri, kivéve ha az egér úgyis továbbfutott. Az egér megjátszhatja a ledobást: odalép, és ha a macska megtorpan, a raklapot állva hagyva továbbfut; ha a macska mégis jön, ráejti. Mindkét oldal azt tanulja, hogy a másik mire szokott bedőlni.

**Menekülés.** A nehéz egér olyan helyre tart, ahol sokáig lehet körbe futni (`PalletGame.loop_strength()`). Az egész kört pontozza, nem csak a raklapot. Túl rövid körnél elég egyszer-kétszer visszafordulni, és a macska elkapja: a fél körnek hosszabbnak kell lennie, mint egy kitörés és a reakcióidő alatt megtett út. Túl hosszú körön a gyorsabb macska egyszerű futással beéri, mert minden kör elvesz az előnyből. Az előnyt a körre eső ablakok és raklapok adják vissza. Gyenge helyre csak akkor megy, ha nincs más elérhető. Ha a macska szem elől vesztette, az egér háromféleképp tűnhet el: fut tovább, sétál (nem hagy karmolásnyomot), vagy szekrénybe bújik. Ezt is tanulja, melyik válik be a macska ellen. Ablak előtt nekifut egyenesen, ha a gyors ugrás többet hoz a kerülőnél. A kitörés elől az utolsó pillanatban oldalra lép, de nem mindig. Menekülés közben kerüli a társait, a kampón lógókat és a félkész generátorokat.

**Hangolás.** A `BotTuning` számait (mennyit ér egy csel, amíg nem tud róla többet, milyen messziről tér ki) a `python tools/tune_bots.py cat` (vagy `mouse`) keresi: a botok sok üldözést játszanak más-más számokkal, és csak az kerül a fájlba, ami a véletlennél biztosabban jobb.

**Mérések.** Egész meccsek botokkal (`python tools/bot_match.py --pairs hard:hard --maps 1 2 3 4 5 6 7 8 --matches 2`), 4 egérből ennyi hal meg átlagosan. A 2 körüli érték a kiegyenlített; 16 meccs átlaga még nagyjából 0,3-mal tévedhet.

| Macska : egerek | Meccs | Halott |
|---|---|---|
| Easy : Easy | 28 | 2,7 |
| Normal : Normal | 28 | 1,9 |
| Hard : Hard | 52 | 2,4 |
| Hard : Easy | 40 | 2,5 |
| Easy : Hard | 40 | 2,6 |
| Cheater : Hard | 12 | 4,0 |

Az egyensúlyt a Hard : Hard mutatja. Ha az billen el, a játék szabályain kell igazítani, nem a botok döntésein. A szintek közti különbség egész meccsen kicsi, üldözésben nagyobb (`python tools/duel.py`).

Dev módban a "Show what the bots think" kapcsoló mutatja a botok útvonalát és szándékát.
