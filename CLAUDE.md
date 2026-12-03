# Tithe: przewodnik dla Claude

Mroczny hack and slash 3D na wzór Diablo 2, co-op do 4 osób, Godot 4.7.2. Przed pracą przeczytaj też [projekt gry](docs/projekt-gry.md) (zdradza fabułę). Punkty oznaczone tam **(P)** to propozycje Claude, nie decyzje autora.

**Po każdym etapie zaktualizuj ten plik i status w projekcie gry.**

## Zasady pracy

- Do autora pisz po polsku. Kod, komentarze i commity po angielsku.
- Autor ma małe doświadczenie z Godotem: Claude pisze kod i sceny, autor decyduje i testuje w grze.
- Skończone i przetestowane zmiany commituj i wysyłaj bez pytania. Branche, gdy mają sens.
- **Release tylko po wyraźnej zgodzie.** Najpierw daj autorowi build do sprawdzenia.
- Przed pobraniem czegokolwiek zapytaj, podając plik, źródło i rozmiar. Assety muszą mieć licencję pozwalającą na publiczne repozytorium (najlepiej CC0) i trafić do [ASSETS.md](ASSETS.md).
- Repozytorium jest publiczne: żadnych danych prywatnych.

## Stan (2026-12-03)

Wersja 0.1 w budowie. Pełna lista etapów: rozdział 15 projektu gry.

| Krok | Stan |
|---|---|
| 1. Ruch, unik, sieć | Gotowe, autor sprawdził lokalnie w 4 osoby |
| 2. Walka i pierwsi wrogowie | Działa, poprawione po uwagach autora. Balans nieoceniony |
| Modele, las, obóz, tekstury | Działa. Jasność w lesie zaakceptowana. Mocniejszy ogień czeka na ocenę |
| 3. Łup, ekwipunek, skrzynka, zapis | Działa, czeka na ocenę autora |
| **4. Poziomy, statystyki, pierwsze umiejętności** | **Następny krok** |

Działa: menu, solo, host i dołączanie po IP, wojownik i łotrzyca (po 2 ataki), zbój, nożownik, kusznik, fale wrogów, mikstura, powrót do obozu po śmierci, rozczłonkowanie z wyłącznikiem, tłumaczenia z plików, postacie zapisywane u gracza, losowy łup, ekwipunek widoczny na postaci, wspólna skrzynka, złoto, darmowa identyfikacja u mnicha.

### Przy kroku 4 pamiętaj

- Karta postaci (`K`) jest osobnym oknem w `item_windows.gd`: tam trafią poziom i punkty statystyk. Każde nowe okno ma się dać przesuwać i pamiętać położenie (`Settings.windows`).
- Punkty statystyk: siła, zręczność, żywotność, energia. Drzewko 3 x 3 na klasę, w wersji 0.1 po 3 umiejętności.
- Umiejętności na `LPM PPM Q E R Z X C`, te klawisze są wolne.
- Zręczność daje krytyk i szybkość ataku, bo nie ma celności. Poziom bez limitu.
- Wymagany poziom postaci dla przedmiotów (na razie go nie ma).
- Doświadczenie i punkty dopisz do zapisu postaci w `save.gd`.

### Znane niedoróbki

- Fale wrogów i polana są testowe, docelowo losowe mapy z modułów (krok 5).
- Wyposażenie obozu to dekoracje, poza skrzynką. Mnich ma okno rozmowy z identyfikacją i trzema tematami, zadań jeszcze nie ma.
- Złoto zbiera się i traci po śmierci (10%), ale nie ma go na co wydać. Wspólnego depozytu złota nie ma.
- Nie ma usuwania postaci, filtra nazw na ziemi ani handlarza.
- Długie włosy wystają przez tył hełmu.
- Ekwipunek gracza nie jest zabezpieczony przed oszukiwaniem, host tylko obcina absurdalne wartości.
- Umiejętności na `Q E R Z X C` jeszcze nie istnieją, klawisze są tylko zarezerwowane.
- Włosy łotrzycy są sztywne i mogą przenikać przez plecy.
- Brak animacji biegu bokiem i tyłem: nogi się obracają, a bieg do tyłu jest odtwarzany wstecz. Skręt tułowia ogranicza `CHEST_LIMIT` w `character_model.gd`, w ataku limit nie działa.
- Wrogowie omijają pojedyncze przeszkody promieniami, nie mają pełnego szukania drogi.
- Liście, trawa i drewno są nadal stylizowane.
- Brak dźwięku. Nie ma jeszcze eksportu gry do EXE.
- Nie sprawdzono gry między dwoma komputerami ani przy dużym pingu.

## Budowa kodu

Sceny powstają głównie w kodzie, `scenes/main.tscn` tylko uruchamia `main.gd`.

| Plik | Rola |
|---|---|
| `scripts/settings.gd`, `lang.gd`, `net.gd` | Autoloady: ustawienia i klawisze, tłumaczenia, sesja sieciowa |
| `scripts/main.gd`, `main_menu.gd`, `hud.gd`, `health_overlay.gd` | Przełączanie ekranów i interfejs |
| `scripts/world.gd`, `scenery.gd` | Świat i gracze; wygląd mapy z ziarna hosta |
| `scripts/player.gd`, `enemy.gd`, `combat.gd` | Bohater, AI wroga, walka |
| `scripts/data.gd` | Balans postaci i wrogów, wygląd wrogów |
| `scripts/items.gd` | Przedmioty: bazy, cechy, unikaty, losowanie, sumowanie statystyk, wygląd z ekwipunku |
| `scripts/inventory.gd`, `save.gd` (autoload) | Plecak i założone rzeczy; zapis postaci i skrzynki, kopie, blokady |
| `scripts/loot.gd` | Przedmioty na ziemi: host losuje i przydziela, każdy gracz ma swoje |
| `scripts/item_windows.gd`, `loot_overlay.gd`, `item_icons.gd`, `item_model.gd` | Okna, nazwy na ziemi, ikony z modeli 3D |
| `scripts/dialogs.gd` | Treść rozmów: strony, opcje i akcje. Tu dojdą zadania |
| `scripts/fire_light.gd` | Światło ogniska, celowo bez odblasku (powodował świecące kropki na ubraniach) |
| `scripts/character_model.gd`, `pose_modifier.gd`, `weapon_mesh.gd` | Postać z części, korekty pozy, bronie |
| `scripts/interpolator.gd`, `step_smoother.gd`, `game_camera.gd` | Płynny ruch i kamera |
| `scripts/fx.gd`, `shaders/` | Efekty, podłoże i ubrania |
| `tools/prepare_assets.gd` | Przygotowuje assety z rozpakowanych paczek |

Ważne założenia:

- **Solo to lokalny host**, więc jest jedna ścieżka kodu.
- **Host decyduje** o trafieniach, wrogach i życiu. Gracz wysyła prośbę (`Net.send_request`), host ogłasza wynik (`Net.send_event`). Prośby graczy zawsze sprawdzaj.
- **Ruch i unik** liczy właściciel postaci, reszta widzi go wygładzonego.
- **Zapis:** pliki w `user://save` mają sumę kontrolną i kopię `.bak`. Przenoszenie ze skrzynki idzie przez dziennik. Testy używają własnego folderu i nie mogą dotykać zapisów gracza.
- **Nowy przedmiot lub cecha** to wpis w `items.gd` i teksty w obu plikach językowych. Testy sprawdzają, czy teksty istnieją.
- **Zmiana protokołu** wymaga podniesienia `config/version` w `project.godot`.
- **Każdy tekst** idzie do `lang/en.txt` i `lang/pl.txt`, nigdy do kodu.
- **Tekstury 3D muszą mieć mipmapy** (ustawione domyślnie w `project.godot`), inaczej migoczą.
- Widoczny model porusza się niezależnie od ciała fizycznego. Bez tego obraz drga.
- Rozmieszczenie mapy musi korzystać z przekazanego generatora losowego, inaczej gracze zobaczą różne mapy.

## Testowanie

Ścieżka do Godota zależy od komputera; tutaj jest zainstalowany przez winget (`GodotEngine.GodotEngine`).

```bash
GODOT=/sciezka/do/godot_console.exe bash tests/run_net_test.sh
```

To testy bez okna, razem z sesją 4 graczy. Testy z oknem uruchamia się pojedynczo:

```bash
godot_console --path . res://tests/net_test.tscn -- <rola> <folder na zrzuty>
```

| Rola | Co sprawdza |
|---|---|
| `smooth` | Drganie obrazu podczas biegu |
| `crowd` | Wydajność przy 30 wrogach |
| `shimmer`, `fireside` | Migotanie ubrań, postać przy ognisku |
| `twist` | Skręt ciała w 8 kierunkach biegu, z atakiem i bez |
| `feet` | Czy stopy dotykają ziemi |
| `windows` | Okna ekwipunku i skrzynki, prawdziwe kliknięcia, wygląd strojów |
| `look`, `shot`, `zoom` | Zrzuty z gry |
| `models`, `neck`, `trees` | Zbliżenia postaci i drzew |

Po zmianach wyglądu zawsze obejrzyj zrzuty. Mapy są losowe, więc testy walki powtórz kilka razy po zmianach w AI.
