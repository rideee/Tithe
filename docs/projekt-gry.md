# Tithe: dokument projektowy

Stan na 2026-12-06. Etap: wersja 0.1 w budowie, kroki 1–4 działają (przebudowa interfejsu, poziomy i umiejętności oraz dźwięki i muzyka (dev24–dev28) zatwierdzone przez autora 2026-12-06, balans jeszcze się zmieni), poprawki po testach autora (dev15–dev23) czekają na sprawdzenie; trwa krok 5: las z losowych części z grupami wrogów (dev29), wioska z ludźmi, handlarzem i kowalem oraz las jako ścieżka na północ z odnogami (dev30); większy las z grotą, wilkami i niedźwiedziami, zadanie mnicha z pierścieniem, punkty podróży, mapa regionu i mgła wojny na minimapie (dev31); poprawki po uwagach: usuwanie postaci w menu, mnich zagaduje przy wyjściu z wioski, bez przypomnień o punktach nad paskiem (dev32); zwierzęta z gładkimi bryłami i sierścią, krowy w łaty (dev33); niedźwiedzica atakuje i gubi pierścień tam, gdzie padnie, trafienia sztyletem dają skupienie, kamienie podróży świecą dopiero po odnalezieniu, przesuwany cel zadania, gładsze kępy na mapie (dev34); muzyka na zmianę: Medieval: Exploration i Dark Forest Theme (dev35); faktura na własnych modelach przedmiotów legendarnych (rysy na metalu, słoje drewna, skóra, kość) (dev36); w narzędziach testowych przedmioty legendarne wybiera się pojedynczo z listy (dev37); legendarne części stroju na postaci bez pomarańczowej poświaty i z widoczną fakturą skóry (dev38); prawdziwe tekstury skóry, stali, drewna i płótna na przedmiotach legendarnych i biżuterii (dev39); skrzynie w lesie to modele Kimiego: omszałe bliżej wioski, okute żelazem głębiej, z otwieranym wiekiem (dev40); przycisk dziennika zadań na pasku, wrogowie pojawiają się dalej od bohatera, okrzyki o bohaterce w rodzaju żeńskim, przesuwane ikony efektów z opisem, w grocie skrzynia z pierścieniem otwierana po śmierci niedźwiedzicy, która nie odchodzi od groty, i kamień podróży przy grocie (dev41); sztylety jak w dev40, dialogi zwracają się do bohaterki w rodzaju żeńskim, legendarne modele z własnymi teksturami (buty Grabarza) nie są już białe (dev42); sztylety widziane z góry pokazują krawędź ostrza, (dev44); sztylety w chwycie jak wcześniej, legendarne też krawędzią do góry, a w biegu całe odchylają się na boki od ciała (dev45); Siostry Zarazy obrócone świecącą cięciwą do góry (dev46); klawisz F12 przywraca domyślne położenie okien i elementów interfejsu (dev47); na monitorach szerszych niż 16:9 domyślne miejsca interfejsu liczą się względem środkowego pasa 16:9 (dev48); ławki przy ognisku zwrócone do ognia, domy we wsi ustawione mniej równo, myśliwa grzeje się przy ognisku (dev49); myśliwa siedzi na ławce przy ognisku (animacja siedzenia z paczki Quaternius) (dev50); układ wioski (domy, mieszkańcy, przedmioty, zagrody, światła) to scena `scenes/village.tscn` do przesuwania w edytorze Godota (dev51); ognisko też jest w scenie i można je przesuwać, bohaterowie i portale pojawiają się przy nim, myśliwa siedzi na środku ławki (dev52); następny jest mały klasztor na końcu ścieżki. Szczegóły: [CLAUDE.md](../CLAUDE.md).

**Jak czytać:** punkty bez oznaczenia są ustalone. **(P)** oznacza propozycję, której nie zatwierdzono osobno i którą można swobodnie zmienić. Wszystkie liczby oznaczone (P) są punktem wyjścia do testów.

> Uwaga: dokument zdradza zwrot akcji i oba finały.

## 1. Gra w skrócie

Tithe to mroczny hack and slash 3D na wzór Diablo 2, do gry solo i w co-opie do 4 osób. Mieszkańcy wsi walczą ze skorumpowanym zakonem. Dopiero w finale okazuje się, że za ludzką chciwością stoi piekło.

| | |
|---|---|
| Tytuł | Tithe, nietłumaczony w żadnym języku |
| Silnik | Godot 4 (używana wersja: 4.7.2) |
| Grafika | Mroczna i możliwie realistyczna: światło, gęsta mgła, cienie |
| Kamera | Z góry, kąt ustawia gracz. `F9`: widok zza pleców z celownikiem |
| Platforma | Windows (P), mocniejszy PC, klawiatura i mysz |
| Wydanie | Darmowe, np. itch.io lub GitHub |
| Języki na start | Polski i angielski |
| Assety | Darmowe paczki, głównie CC0 |
| Podział pracy | Claude pisze kod i sceny, autor decyduje i testuje |

Świat, nazwy i postacie są własne. Nie używamy elementów należących do Blizzarda.

## 2. Pętla gry

1. Obóz: zadanie, handel, skrzynka.
2. Wyprawa na losową mapę: walka, łup, doświadczenie.
3. Portal do obozu, identyfikacja i rozwój postaci.
4. Finał ostatniego dostępnego aktu.
5. NG+ z silniejszymi wrogami i lepszym łupem, bez końca.

## 3. Sterowanie i walka

- Ruch WASD, celowanie myszą.
- Trafienia są zręcznościowe: cios trafia wszystko w zasięgu zamachu, pocisk to, w co uderzy. Nie ma losowych pudeł.
- Unik z czasem odnowienia 0,8 s.
- Przed ciosem wroga ostrzega wyłącznie animacja, bez kolorowej poświaty na postaci.
- Drzewa zasłaniające bohaterów lub wrogów stają się przezroczyste.
- **Interfejs:** minimalistyczny pasek na dole: kula życia, mikstury, unik, umiejętności, przyciski obozu, ekwipunku, karty postaci i ustawień, kula zasobu. Okna zaokrąglone, lekko przezroczyste, czcionka Alegreya.
- W ustawieniach można ukryć hełm, jego statystyki nadal działają.
- **Portal (`T` lub przycisk):** po 1,5 s bez ruchu (P) otwiera przejście do obozu, a drugie w obozie. Każdy gracz ma własny, w swoim kolorze i z imieniem, i każdy może z niego korzystać. Zamyka się, gdy właściciel wróci nim z obozu.
- Każdą akcję można przypisać do dwóch klawiszy, głównego i alternatywnego. Karta postaci: `K` i `Shift+C`.
- Menu pod Esc: powrót do gry, opcje, kod, wyjście. Osobne okno opcji: liczby na kulach, licznik FPS, limit klatek, synchronizacja pionowa, ukrycie hełmu, widok, kamera, klawisze.
- Na górze ekranu nazwa i życie wroga, w którego celuje mysz (albo celownik).
- Przy największym zbliżeniu kamera schodzi na wysokość bohatera, żeby było widać całą postać i założony ekwipunek.
- W ruchu tułów skręca się względem nóg tylko w ograniczonym zakresie, więc postać nie zawsze patrzy dokładnie na kursor. Ataki zawsze idą w stronę kursora.
- Postać i jej imię nie mogą drgać na ekranie podczas ruchu.
- Wrogowie blokują przejście, unik pozwala przez nich przejść (P).
- Domyślne klawisze: `1` mikstura, `F` interakcja, spacja unik. Lewy i prawy przycisk myszy oraz `Q`, `E`, `R`, `Z`, `X`, `C` są przeznaczone na umiejętności.
- `I` oraz `V` otwierają ekwipunek, `K` osobną kartę postaci (klawisz `K` to propozycja). Okna można przesuwać, a gra pamięta ich położenie. Zaplanowane: `M` mapa główna, `Tab` nakładka mapy.
- Mikstury leczenia pod jednym przyciskiem. Wypadają z wrogów, nie zajmują plecaka i mają limit 5, który zwiększają cechy przedmiotów. Między łykami przerwa, 6 s (P). Tak samo działają osobne mikstury zasobu, klawisz `2` (P).
- Życie nie odnawia się samo. Regenerację oraz kradzież życia i zasobu dają tylko przedmioty i umiejętności.
- Solo menu Esc wstrzymuje grę.
- Każdą umiejętność i oba ataki można przypisać do dowolnego slotu, także do przycisków myszy (kliknięcie slotu).
- Wciśnięty środkowy przycisk myszy obraca kamerę. W ustawieniach jest przywracanie widoku i ustawień domyślnych.
- Mocna brutalność, z krwią i rozczłonkowaniem. Wyłącznik w opcjach (P).

## 4. Klasy

Każda klasa to konkretna, unikatowa postać o stałej płci. Kobiety mają długie włosy. Nie ma kreatora. W drużynie klasy mogą się powtarzać. Graczy odróżnia kolorowe imię nad głową, bez kółka pod postacią. Własnego imienia gracz nie widzi.

### Wojownik (mężczyzna)

- Mieszkaniec wsi, któremu zakon porwał bliskich.
- Walka wręcz, wytrzymały.
- **Furia** rośnie od zadawanych ciosów i spada poza walką.

| Broń | Okrzyki | Ruch |
|---|---|---|
| Rozpłatanie | Wzmocnienie drużyny | Skok |
| Cyklon | Osłabienie wrogów | Szarża |
| Potężny cios | Ogłuszenie | Szybkość (pasywna) |

- Lewy przycisk to ciężki cios, który buduje furię. Prawy to blok tarczą: trzymany zatrzymuje 70% ciosów z przodu i daje furię za każdy zablokowany cios. Bez tarczy bloku nie ma (decyzja autora).
- Okrzyk bojowy daje trochę furii zamiast ją zużywać, a odnawia się 2 s krócej, niż działa (decyzja autora).
- Cyklon nie ma czasu odnowienia, zużywa tylko furię. Trzymany klawisz kręci dalej, dopóki starcza furii (decyzja autora).
- Wojownik może nosić broń jednoręczną w drugiej ręce. Druga broń daje 50% swoich obrażeń, pozostałe cechy działają w pełni (decyzja autora).
- Wielki miecz i topór bojowy są dwuręczne i zajmują obie ręce (decyzja autora).
- Skok wydłuża się z każdym punktem, do 16 m (P co do liczb).
- Umiejętności kosztują dużo zasobu, a czasy odnowienia są krótkie. Wojownik ma je najkrótsze, bo jego furia sama opada (decyzja autora).

### Łotrzyca (kobieta)

- Kłusowniczka ze wsi. Zakon odebrał jej las i porwał brata. Jego los rozstrzyga się w kopalni (P).
- Dystans i szybkie ciosy z bliska, krucha.
- **Skupienie** szybko odnawia się samo, umiejętności je zużywają.

| Łuk | Sztylety | Trucizny (P) |
|---|---|---|
| Wielostrzał | Seria ciosów | Zatrute ostrza i groty |
| Strzała przebijająca | Doskok (P) | Trująca chmura |
| Deszcz strzał | Cios w plecy | Zaraza (pasywna), przenosi truciznę po śmierci wroga |

**Automatyczna zmiana broni.** Umiejętność sama wyciąga właściwą broń.

- Zwykły atak to pchnięcie sztyletem w linii prostej, przebija najwyżej 3 wrogów. Doskok przebija wszystkich na drodze.
- Wielostrzał: 3 strzały, każdy stopień dodaje jedną, limit 12 (P).
- Łuk i para sztyletów są założone jednocześnie (P).
- Lewy przycisk myszy to sztylety, prawy to łuk (P).
- Obrażenia liczy się z użytej broni, pozostałe cechy działają z obu. Wymaga pilnowania balansu (P).
- Dobycie broni nie może opóźniać ciosu.

### Rozwój

- Punkty statystyk i drzewko umiejętności, jak w Diablo 2. Na start 9 umiejętności na klasę.
- Główna cecha daje 1% obrażeń za punkt: siła wojownikowi, zręczność łotrzycy (P). Siła dodaje też pancerz (P).
- Punkty statystyk i umiejętności można zresetować za darmo w każdej chwili, osobnymi przyciskami. Gra nie ogranicza eksperymentowania.
- 5 punktów statystyk i 1 punkt umiejętności na poziom (P). Przedmioty wymagają poziomu równego ok. 80% swojego poziomu (P).
- Zręczność: krytyk i szybkość ataku, bo nie ma celności (P).
- Żywotność: życie.
- Energia: limit zasobu oraz wolniejszy spadek furii lub szybsza odnowa skupienia (P).
- Poziom bez limitu, każdy kolejny wolniejszy. Dalsze ulepszanie umiejętności daje malejący zysk (P).

### Na przyszłość

- Czarodziejka (kobieta).
- Klasa wspierająca, jako jedyna z umiejętnością podnoszenia poległych.

## 5. Łup i przedmioty

- **Całkowicie losowy.** Klasa gracza ani skład drużyny nie wpływają na to, co wypada.
- Na jakość wpływają poziom lokacji, rodzaj wroga i poziom NG+ (P).
- W co-opie każdy gracz ma własny łup. Przedmioty można wymieniać lub wyrzucić dla kolegi.
- Rzadkości: zwykłe, magiczne, rzadkie i legendarne, z losowymi cechami.
- Przedmioty legendarne są rzadkie, ale mocne: lepsze obrażenia i pancerz niż zwykłe, mocniejsze cechy i własna moc. Moc zmienia umiejętność (np. więcej obrotów wiru) albo zwykły atak (np. fala, rzucane ostrza). Na ziemi świeci nad nimi słup światła.
- Identyfikacja zwojem (prawy przycisk na przedmiocie) albo u mnicha. Zwoje wypadają z wrogów i też są liczone poza plecakiem, limit 20 (P).
- Dwa miejsca na pierścienie. `Ctrl` + lewy przycisk wyrzuca przedmiot na ziemię, gdzie widzą go wszyscy gracze.
- Porównanie: założony przedmiot jest wyraźnie oznaczony i leży dalej od kursora.
- Plecak ma 10 x 8 pól.
- Plecak to siatka jak w D2: przedmioty zajmują różną liczbę pól.
- Przedmioty magiczne i lepsze wypadają niezidentyfikowane (P).
- Przedmioty wymagają punktów jednej statystyki, zależnie od rodzaju i poziomu przedmiotu. Bez nich przedmiot zostaje założony, ale nie działa (P).
- Filtr ukrywa nazwy zwykłych przedmiotów na ziemi, nie zmienia losowania (P).

### Skrzynka

- Nieograniczona i wspólna dla wszystkich postaci gracza, solo i na każdym serwerze.
- Skrzynki różnych graczy są osobne (P).
- Dowolna liczba stron po 72 miejsca, które można nazywać. Wyszukiwarka działa na wszystkich stronach, sortowanie jest w skrzynce i w plecaku.
- Przyjmuje też niezidentyfikowane przedmioty (P).
- Wspólny depozyt złota (P).

## 6. Obóz

- **Wioska zamiast obozu (P, dev30):** ogrodzona wieś z bramą na północ, domy z modułów, ognisko pośrodku. Mieszkają w niej mnich, kupiec, kowal, sołtys i myśliwa. Sołtys i myśliwa zapowiadają pierwsze zadania (poborca, zaginieni, obóz zbójów na końcu drogi).
- Handlarz (kupiec: mikstury, zwoje, biżuteria, hazard) i kowal (broń i pancerze): kupno, sprzedaż i odkupienie sprzedanej rzeczy. Towar zmienia się co kilka minut i pasuje do poziomu postaci (P).
- Skrzynka.
- Portal do obozu i z powrotem, także dla drużyny, bez zużywania zwojów (P).
- Hazard: kupowanie niezidentyfikowanych przedmiotów w ciemno.
- Nad postaciami niezależnymi widać tylko imię, a gdy jest nieznane, określenie, np. „Mnich”.
- **Rozmowy:** każda ważna postać otwiera okno dialogu po kliknięciu lub pod `F`. W nim są powitanie, tematy rozmów, akcje i zadania. Okno pojawia się obok postaci, a przeczytane tematy są wyszarzone.
- Mnich: wskazówki, zadania i jedyna darmowa identyfikacja, wybierana w rozmowie. Handlarz identyfikuje za złoto (P).

**Śmierć postaci:** powrót do obozu i utrata części noszonego złota. Zwykły sojusznik nie może podnieść poległego. Będzie to umiejętność przyszłej klasy wspierającej.

## 7. Fabuła aktu pierwszego

Skorumpowany zakon ściąga daniny, przejmuje ziemię i porywa ludzi do pracy w kopalni pod klasztorem. Wynajmuje bandytów i najemników.

W obozie pomaga skromny mnich, rzekomy uciekinier z zakonu. Naprawdę jest opatem, który rękami gracza usuwa rywali.

### Zadania (P)

1. **Las:** zabij poborcę danin. Naprawdę okradał opata.
2. **Klasztor:** zabij dowódcę straży. Naprawdę chciał zerwać pakt.
3. **Kopalnia:** uwolnij porwanych i znajdź „opata”. Na miejscu czeka mnich.

W każdym zadaniu jest ukryta poszlaka. Komplet trzech odblokowuje możliwość ocalenia mnicha, bez niego można tylko walczyć (P).

### Dwa finały

| | Zabicie mnicha | Ocalenie mnicha |
|---|---|---|
| Boss | Opat: faza ludzka, potem demon | Wierzyciel: demon, z którym opat zawarł pakt, przychodzi odebrać dług |
| Identyfikacja | Tylko płatna | Nadal darmowa |
| Ludzie | Wdzięczni, normalne ceny (P) | Boją się gracza: chłodne dialogi, ceny ok. +25%, część odmawia rozmowy (szczegóły P) |

- Skutki wyboru trwają do rozpoczęcia następnego NG+.
- Dialogi mnicha są dwuznaczne i dobrze brzmią także przy kolejnym przejściu (P).
- Opisy gry, zrzuty ekranu i nazwy widoczne dla gracza nie zdradzają finału (P).
- Akt drugi przejmie wybór z bieżącego przejścia (P).

## 8. Wrogowie

Do finału gracz walczy wyłącznie z ludźmi.

| Wróg | Rola |
|---|---|
| Zbój | Podstawowa walka wręcz |
| Nożownik | Szybki, zagraża postaciom dystansowym |
| Kusznik | Atak z dystansu |
| Tarczownik | Blokuje, wymusza obejście |
| Kaznodzieja | Wzmacnia innych, cel priorytetowy |

Do tego wersje elitarne, 2 minibossowie (poborca i dowódca straży) oraz 2 bossowie (P). Wrogowie mają wspólny szkielet i animacje.

## 9. Mapy

- Obóz (wioska) stały.
- **Las (P, dev30, dev31):** z bramy wioski prowadzi kręta ścieżka części 48 × 48 m na północ, do końca drogi (później brama klasztoru). Od niej odchodzą krótkie ślepe odnogi, czasem dwie sąsiednie części łączy dodatkowe szerokie przejście. Ściany lasu są nieregularne, w środku części stoją kępy drzew i skał, a między nimi otwarte polany. Wokół rośnie gęsty las, przez który nie da się przejść.
- **Życie lasu (P, dev31):** grupy stoją w kilku miejscach każdej części. Bywają zwykłe bandy, wataha wilków, dwóch rozmawiających zbójów i zasadzka, która wyskakuje z krzaków dopiero z bliska. Wróg, który zobaczy bohatera, krzyczy i budzi wszystkich w pobliżu; czasem zza krawędzi ekranu nadbiegają posiłki. W lesie można znaleźć chatę, porzucony wóz i skrzynię z łupem.
- **Pierwsze zadanie (P, dev31):** mnich czeka przy bramie. Gdy bohater pierwszy raz podejdzie, sam zagaduje, proponuje identyfikację i prosi o pierścień ukryty w grocie w odnodze lasu. Grotę pilnuje niedźwiedzica z dwójką młodych; pierścień wypada z niej tam, gdzie padnie. Pierścień Jutrzni można nosić: bohater jaśnieje, a aura światła powoli leczy jego i sojuszników do 10 m. Oddanie go mnichowi to test lojalności i kończy zadanie nagrodą; można go też zatrzymać. Dziennik zadań: J, cel śledzonego zadania widać po prawej (można go przesunąć).
- **Punkty podróży i mapa regionu (P, dev31):** kamienie z runami w wiosce, w połowie ścieżki i na jej końcu. Odkrywa się je, podchodząc; z każdego można przenieść się do innego odkrytego. M pokazuje mapę regionu w stylu starej mapy, z tym, co bohater już widział. Minimapa jak w Diablo 2: tylko odkryte miejsca, ściany i kępy jako nieregularne linie, ludzie z imionami.
- Las, klasztor i kopalnia układane losowo z modułów. Host wysyła graczom ziarno mapy.
- Areny finału stałe (P).
- Nowa sesja losuje mapy od nowa (P).

## 10. NG+

- Uruchamia się po ostatnim dostępnym akcie. Teraz po akcie 1, po dodaniu aktu 2 dopiero po nim.
- Skaluje się bez końca.
- Los mnicha rozstrzyga się w każdym NG+ od nowa. Mnich wraca do obozu, a ludzie przestają się bać.
- Po dodaniu nowego aktu postać zachowuje poziom NG+ i przechodzi na nim do tego aktu (P).

| Element | Zasada (P) |
|---|---|
| Zostaje | Poziom, umiejętności, sprzęt, złoto, skrzynka, odkryte poszlaki |
| Resetuje się | Zadania, los mnicha, reakcje ludzi, mapy |
| Wrogowie | Na start +50% życia i +25% obrażeń na każdy NG+ |
| Nagrody | Doświadczenie, złoto i wartości przedmiotów rosną bez końca |
| Limity | Krytyk, odporności, szybkość i odnowienia |
| Szybkość wrogów | Praktycznie stała, żeby uniki działały |
| NG+1 do NG+5 | Więcej elit, cechy elit, nowe ataki bossów, osobne unikaty |
| Wybór | Każdy odblokowany poziom można uruchomić ponownie |

## 11. Multiplayer

- Do 4 osób razem z hostem. Host tworzy serwer, inni dołączają przez IP lub LAN.
- Przez internet host zwykle potrzebuje przekierowania portu lub VPN. Kod pokoju lub Steam można dodać później.
- Dołączanie w trakcie gry, do obozu.
- Wyjście hosta kończy sesję (P).
- Świat ma postęp hosta. Ukończone zadania zaliczają się gościom na tym samym etapie.
- Los mnicha wybiera host. Gość może przyjąć wynik albo rozegrać finał u siebie (P).
- **Bez limitów dla postaci:** dołączyć można każdą postacią, o dowolnym poziomie i postępie. Wszyscy grają na etapie kampanii i NG+ hosta.
- Ta sama postać i skrzynka nie mogą być użyte w dwóch uruchomionych grach naraz, bo groziłoby to utratą lub powieleniem przedmiotów (P).
- Trudność i doświadczenie rosną z liczbą graczy. Brak PvP i ognia sojuszniczego.
- Postacie są zapisywane u gracza. Da się oszukiwać, co akceptujemy.

## 12. Tłumaczenia

Jeden język to jeden plik tekstowy w folderze `lang` obok gry. Gra sama wykrywa pliki i pokazuje języki w ustawieniach. Dodanie języka to skopiowanie `en.txt`, zmiana nazwy i przetłumaczenie prawej strony.

Format (P), zapis UTF-8:

```
language = Polski
author = ...

menu.graj = Graj
npc.mnich.powitanie = Pokój z tobą, {gracz}.
```

- Wszystkie teksty gry są w tym pliku, żaden nie jest wpisany w kod ani sceny.
- Brakujący tekst pojawia się po angielsku, a błędna linia jest pomijana (P).
- Host wysyła klucze, nie teksty, więc każdy gra w swoim języku (P).
- Nazwy przedmiotów unikają odmiany: „Miecz Płomieni”, nie „Płonący Miecz” (P).
- Czcionka obsługuje także inne alfabety, np. cyrylicę (P).

## 13. Założenia techniczne (P)

- **Jeden model gry.** Solo działa jak lokalny serwer z jednym graczem. Multiplayer jest od pierwszego etapu.
- **Host decyduje** o trafieniach, wrogach, truciznach i łupie. Ruch i unik reagują u gracza natychmiast.
- **Trucizny** kilku łotrzyc łączą się z limitem.
- **Zapis postaci** rozdziela bieżące przejście (zadania, los mnicha, reakcje) od trwałej historii (najwyższy NG+, poszlaki, pokonani bossowie).
- **Skrzynka** to osobny plik z kopiami zapasowymi i blokadą przed użyciem w dwóch uruchomionych grach. Przeniesienie przedmiotu zapisuje skrzynkę i postać razem.
- **Skalowanie NG+** jest we wzorach wrogów i przedmiotów od wersji 0.1.
- **Rozczłonkowanie:** ukrycie kończyny w modelu i wyrzucenie osobnego kawałka. Sprawdzone, działa na modelach Quaternius (głowa i ręce).
- **Postacie z części:** głowa, włosy, tułów, ręce, nogi, buty i dodatki mają wspólny szkielet. Założona zbroja będzie podmieniać część modelu, a broń podczepia się do dłoni.
- **Licencje:** lista w `ASSETS.md`, assety ze źródłem i licencją od pierwszego dnia.

## 14. Ilość treści w akcie pierwszym (szacunki, P)

| Element | Ilość |
|---|---|
| Lokacje | Obóz, las, klasztor, kopalnia, arena finału |
| Moduły map | ok. 30–36 |
| Zadania | 3 główne, 3 poszlaki, 2 finały |
| Postacie w obozie | 4–5 |
| Wrogowie | 5 typów i elity, 2 minibossowie, 2 bossowie |
| Umiejętności | 18 |
| Przedmioty | ok. 35–40 bazowych, 30 losowych cech, 12–14 unikatów |
| Teksty | ok. 500–750 wpisów na język |
| Poziom na koniec aktu | ok. 12–15 |
| Pierwsze przejście | ok. 1,5–2,5 godziny |
| Kolejne przejścia | ok. 30–60 minut |

## 15. Etapy (P)

### Wersja 0.1: sprawdzenie podstaw

Obie klasy po 3 umiejętności, obóz, las, mały klasztor i poborca jako tymczasowy boss. Łup, ekwipunek, wspólna skrzynka z prostym sortowaniem, zapis i co-op.

1. Ruch, unik i dwóch graczy na jednej mapie (zrobione, sprawdzone lokalnie w 4 osoby)
2. Walka obu klas i pierwsi wrogowie (działa, poprawione po uwagach autora, balans do oceny)
3. Łup, ekwipunek, skrzynka i zapis (działa, czeka na ocenę autora)
4. Poziomy, statystyki i pierwsze umiejętności (działa, czeka na ocenę autora)
5. Losowe mapy, obóz i handlarz (w toku: wioska z ludźmi, handlarzem i kowalem; las jako ścieżka części 24 × 24 m na północ z odnogami i grupami wrogów silniejszymi w głębi)
6. Poborca, dźwięk i testy w 4 osoby

Narzędzia testowe (poziomy, punkty, nieśmiertelność i inne) odblokowuje wpisanie /marvin na czacie, potem otwiera je klawisz Home. W gotowej grze ich nie będzie.

Interfejs (decyzje autora): czat dla wszystkich pod Enterem, wiadomości z imieniem autora, można je przesunąć myszą. Minimapa w rogu, którą można przesuwać, a przy otwartym ekwipunku staje przy nim i bledsza. Pod Tab duża mapa nałożona na grę albo w oknie, z wrogami i sojusznikami. Alt przełącza napisy przedmiotów albo (w ustawieniach) pokazuje je tylko trzymany. Menu pod Esc otwiera okna: ogólne (pola wyboru), kamera, ekran i grafika, mapa i klawisze; liczby ustawia się suwakami, tryby przyciskami obok siebie. Tryby ekranu: w oknie, pełny ekran bez ramek i obraz na środku (pełny ekran, obraz 3D w wybranej rozdzielczości, czarne pasy po bokach, dla słabszej grafiki). Limit klatek: włącznik, suwak 30–240 co 10 albo wpisana wartość. Domyślny widok: postać na środku. Widoki: z góry, przez ramię (F9), postać na środku z celownikiem nad głową (F10), reset kamery (F11); każdy widok zza pleców ma własną wysokość celownika i kąt.

Tłumaczenia z plików działają od pierwszego ekranu z tekstem.

### Wersja 1.0: pełny akt pierwszy

Pełne drzewka, kopalnia, zdrada, finał z opatem, potem Wierzyciel, NG+, pełne filtry skrzynki i hazard.

### Później

Własne modele broni legendarnych i nowa animacja wybuchu ognia (notatki autora). Cechy elit i dodatkowe ataki bossów w NG+, akt drugi, czarodziejka, łatwiejsze łączenie przez internet, ewentualnie pad.

## 16. Ryzyka

- **Zakres:** dwie klasy i dwa finały to dużo animacji i balansu. Przed rozbudową wersja 0.1 musi dawać frajdę.
- **Opóźnienia sieci** w walce zręcznościowej. Testować od pierwszego etapu.
- **Wygląd:** gra nie może przypominać Minecrafta ani bajki. Podłoże, skały, kora i ubrania mają tekstury ze zdjęć, a kolory są przygaszone. Modele mają mieć ludzkie proporcje. Styl paczek Quaternius (CC0) jest zatwierdzony dla postaci, używamy ich też w lesie i obozie.
- **Spójność darmowych assetów,** szczególnie animacji łuku i sztyletów.
- **Losowy łup:** ma wypadać rzadko (decyzja po testach), ale nietrafione przedmioty nie mogą frustrować.
- **Darmowa identyfikacja przez inną postać** dzięki wspólnej skrzynce osłabia karę za zabicie mnicha. Akceptujemy to (P).

## 17. Otwarte sprawy

- Imiona postaci, dialogi i treść poszlak
- Konkretne paczki modeli, muzyka i dźwięki
- Balans: obrażenia, ceny, szanse na łup, skalowanie, czasy odnowienia
- Przebieg walki z opatem i Wierzycielem
- Dostępność nazwy Tithe, do sprawdzenia przed wydaniem
- Licencja kodu i miejsce publikacji
