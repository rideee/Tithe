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
| Modele, las, obóz, tekstury | Działa. Ostatnia zmiana (tekstury ze zdjęć, długie włosy, stopy) czeka na ocenę autora |
| **3. Łup, ekwipunek, skrzynka, zapis** | **Następny krok** |

Działa: menu, solo, host i dołączanie po IP, wojownik i łotrzyca (po 2 ataki), zbój, nożownik, kusznik, fale wrogów, mikstura, powrót do obozu po śmierci, rozczłonkowanie z wyłącznikiem, tłumaczenia z plików.

### Przy kroku 3 pamiętaj

- Łup całkowicie losowy, niezależny od klasy, osobny dla każdego gracza.
- Plecak to siatka jak w D2. Skrzynka bez limitu, wspólna dla wszystkich postaci gracza.
- `I` oraz `V` otwierają ekwipunek. Później `M` mapa, `Tab` nakładka mapy.
- Założona broń i zbroja widoczne na postaci: części modelu są wymienne.
- Skrzynka w osobnym pliku z kopiami zapasowymi. Przeniesienie przedmiotu zapisuje skrzynkę i postać razem.
- Wzory przedmiotów od razu ze skalowaniem NG+.

### Znane niedoróbki

- Fale wrogów i polana są testowe, docelowo losowe mapy z modułów (krok 5).
- Wyposażenie obozu to dekoracje.
- Umiejętności na `Q E R Z X C` jeszcze nie istnieją, klawisze są tylko zarezerwowane.
- Włosy łotrzycy są sztywne i mogą przenikać przez plecy.
- Brak animacji biegu bokiem i tyłem: nogi się obracają, a bieg do tyłu jest odtwarzany wstecz.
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
| `scripts/data.gd` | Cały balans, wygląd postaci i wzory skalowania |
| `scripts/character_model.gd`, `pose_modifier.gd`, `weapon_mesh.gd` | Postać z części, korekty pozy, bronie |
| `scripts/interpolator.gd`, `step_smoother.gd`, `game_camera.gd` | Płynny ruch i kamera |
| `scripts/fx.gd`, `shaders/` | Efekty, podłoże i ubrania |
| `tools/prepare_assets.gd` | Przygotowuje assety z rozpakowanych paczek |

Ważne założenia:

- **Solo to lokalny host**, więc jest jedna ścieżka kodu.
- **Host decyduje** o trafieniach, wrogach i życiu. Gracz wysyła prośbę (`Net.send_request`), host ogłasza wynik (`Net.send_event`). Prośby graczy zawsze sprawdzaj.
- **Ruch i unik** liczy właściciel postaci, reszta widzi go wygładzonego.
- **Zmiana protokołu** wymaga podniesienia `config/version` w `project.godot`.
- **Każdy tekst** idzie do `lang/en.txt` i `lang/pl.txt`, nigdy do kodu.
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
| `feet` | Czy stopy dotykają ziemi |
| `look`, `shot`, `zoom` | Zrzuty z gry |
| `models`, `neck`, `trees` | Zbliżenia postaci i drzew |

Po zmianach wyglądu zawsze obejrzyj zrzuty. Mapy są losowe, więc testy walki powtórz kilka razy po zmianach w AI.
