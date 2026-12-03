# Tithe

Mroczny hack and slash 3D w Godot 4, do gry solo i w co-opie do 4 osób.

**Status:** wczesna wersja 0.1 w budowie. Działają: ruch, unik, walka wojownikiem i łotrzycą, trzy typy wrogów, losowy łup, ekwipunek, wspólna skrzynka, zapis postaci oraz tworzenie serwera i dołączanie po IP. Postacie, las i obóz korzystają z modeli CC0.

Projekt gry: [docs/projekt-gry.md](docs/projekt-gry.md). **Uwaga: zdradza fabułę i oba finały.**

Stan prac, budowa kodu i zasady: [CLAUDE.md](CLAUDE.md).

## Uruchomienie

Potrzebny jest Godot 4.7.2. Zaimportuj `project.godot` w Godocie i naciśnij F5.

## Gra przez sieć

Host wybiera „Utwórz serwer”, a reszta wpisuje jego adres IP. Domyślny port to UDP 24565. Przez internet host zwykle musi przekierować ten port albo użyć VPN.

## Tłumaczenia

Skopiuj `lang/en.txt`, zmień nazwę (np. `de.txt`) i przetłumacz prawą stronę. Język sam pojawi się w menu.

## Assety

Źródła i licencje: [ASSETS.md](ASSETS.md).

## Testy

    GODOT=/sciezka/do/godot_console.exe bash tests/run_net_test.sh
