# Mice by Moonlight

Felülnézetes, aszimmetrikus többjátékos bújócska a Dead by Daylight nyomán: egy macska vadászik, az egerek generátorokat javítanak, és megpróbálnak elszökni. Godot 4.7-ben, GDScriptben készül, pixel art grafikával.

![Főmenü](docs/kepek/menu.png)

| Infection Tag | Lobby |
|---|---|
| ![Egy macska és egy egér, körülöttük a cincogás gyűrűi](docs/kepek/infection_tag.png) | ![A lobby a botokkal és a választható kinézetekkel](docs/kepek/lobby.png) |

## Mit tud

- **Match:** egy macska négy egér ellen, generátorokkal, kampókkal, kapukkal és tárgyakkal.
- **Chase:** egy az egy elleni üldözés kis pályán, időre.
- **Infection Tag:** akit elkapnak, az is macskává változik; az nyer, aki utoljára marad egér.
- Játék helyi hálózaton négyjegyű kóddal, interneten egy elküldött kóddal, vagy egyedül botok ellen.
- Mindenki egy képességet (perket) hoz a meccsre, az egerek egy tárgyat is.
- Hat kész pálya, véletlen pályák kint (kertváros, erdő, havas falu, farm) és ötféle épületben (raktár, kórház, labor, iskola, börtön), pályaszerkesztő, tutorial mindkét oldalhoz, átállítható gombok.

## Futtatás

Nyisd meg a mappát a Godot 4.7 szerkesztőben (Import, majd a `project.godot`), és nyomj F5-öt.

Kész, telepítés nélkül futó Windows változatot a `python tools/release.py` készít a projekt melletti `Game` mappába. A játékosoknak szóló leírás: [release/README.txt](release/README.txt).

## Mappák

| Mappa | Mi van benne |
|---|---|
| `scripts/` | a játék kódja, témák szerint |
| `scenes/` | a menük, a lobby, a meccs és a karakter jelenete |
| `maps/` | a pályák szerkeszthető darabjai |
| `assets/` | képek, hangok, betűk |
| `tests/` | egységtesztek |
| `tools/` | a képek és hangok generátorai, tesztfuttató, kiadás |
| `docs/` | részletes leírások |

## Dokumentáció

- [Fejlesztés](docs/fejlesztes.md): első lépések, szokások, tesztek, dev menü, pályaszerkesztő, kiadás. Új fejlesztőnek itt érdemes kezdeni.
- [Felépítés](docs/felepites.md): melyik fájl mire való, és hogyan működik a hálózat.
- [Játékmenet](docs/jatekmenet.md): a szabályok és mechanikák részletesen.
- [Pályakészítés](docs/palyakeszites.md): új pálya vagy stílus menete, szabályai, buktatói.
- [Pályák](docs/palyak.md), [Grafika és felület](docs/grafika.md), [Botok](docs/botok.md)
- [TODO](TODO.md): ami még hátravan.

## A játék múltja

A játék 2024-ben Infection Tag néven, C++-ban indult. Annak a változatnak a teljes története megmaradt az `old-cpp-prototype` és a `FreshStart` branchen.

## Mások munkái

A felvett hangok és a zene CC0 licencűek, a forrásaik: [assets/sounds/CREDITS.md](assets/sounds/CREDITS.md). A betűtípus a Raleway, a licence: [assets/fonts/OFL.txt](assets/fonts/OFL.txt).
