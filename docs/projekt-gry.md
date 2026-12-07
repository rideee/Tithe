# Tithe: dokument projektowy

Stan na 2026-12-07. Etap: wersja 0.1 w budowie, kroki 1–4 działają (przebudowa interfejsu, poziomy i umiejętności oraz dźwięki i muzyka (dev24–dev28) zatwierdzone przez autora 2026-12-06, balans jeszcze się zmieni, tak samo poprawki po testach autora dev15–dev23); trwa krok 5: las z losowych części z grupami wrogów (dev29), wioska z ludźmi, handlarzem i kowalem oraz las jako ścieżka na północ z odnogami (dev30); większy las z grotą, wilkami i niedźwiedziami, zadanie mnicha z pierścieniem, punkty podróży, mapa regionu i mgła wojny na minimapie (dev31); poprawki po uwagach: usuwanie postaci w menu, mnich zagaduje przy wyjściu z wioski, bez przypomnień o punktach nad paskiem (dev32); zwierzęta z gładkimi bryłami i sierścią, krowy w łaty (dev33); niedźwiedzica atakuje i gubi pierścień tam, gdzie padnie, trafienia sztyletem dają skupienie, kamienie podróży świecą dopiero po odnalezieniu, przesuwany cel zadania, gładsze kępy na mapie (dev34); muzyka na zmianę: Medieval: Exploration i Dark Forest Theme (dev35); faktura na własnych modelach przedmiotów legendarnych (rysy na metalu, słoje drewna, skóra, kość) (dev36); w narzędziach testowych przedmioty legendarne wybiera się pojedynczo z listy (dev37); legendarne części stroju na postaci bez pomarańczowej poświaty i z widoczną fakturą skóry (dev38); prawdziwe tekstury skóry, stali, drewna i płótna na przedmiotach legendarnych i biżuterii (dev39); skrzynie w lesie to modele Kimiego: omszałe bliżej wioski, okute żelazem głębiej, z otwieranym wiekiem (dev40); przycisk dziennika zadań na pasku, wrogowie pojawiają się dalej od bohatera, okrzyki o bohaterce w rodzaju żeńskim, przesuwane ikony efektów z opisem, w grocie skrzynia z pierścieniem otwierana po śmierci niedźwiedzicy, która nie odchodzi od groty, i kamień podróży przy grocie (dev41); sztylety jak w dev40, dialogi zwracają się do bohaterki w rodzaju żeńskim, legendarne modele z własnymi teksturami (buty Grabarza) nie są już białe (dev42); sztylety widziane z góry pokazują krawędź ostrza, (dev44); sztylety w chwycie jak wcześniej, legendarne też krawędzią do góry, a w biegu całe odchylają się na boki od ciała (dev45); Siostry Zarazy obrócone świecącą cięciwą do góry (dev46); klawisz F12 przywraca domyślne położenie okien i elementów interfejsu (dev47); na monitorach szerszych niż 16:9 domyślne miejsca interfejsu liczą się względem środkowego pasa 16:9 (dev48); ławki przy ognisku zwrócone do ognia, domy we wsi ustawione mniej równo, myśliwa grzeje się przy ognisku (dev49); myśliwa siedzi na ławce przy ognisku (animacja siedzenia z paczki Quaternius) (dev50); układ wioski (domy, mieszkańcy, przedmioty, zagrody, światła) to scena `scenes/village.tscn` do przesuwania w edytorze Godota (dev51); ognisko też jest w scenie i można je przesuwać, bohaterowie i portale pojawiają się przy nim, myśliwa siedzi na środku ławki (dev52); zamiast małego klasztoru akt zostaje rozbudowany według planu w rozdziale 7, najpierw generator szerokich obszarów i nowy las; las jest już szerokim obszarem jak w D2 (około 240 × 240 m, nierówny brzeg, otwarte wnętrze z liniami drzew, koniec drogi i grota do odszukania) (dev53); las ciągnie się dalej w jedną stronę (wąski, kręty pas około 150 × 380 m z kieszeniami na boki), od bramy do końca drogi prowadzi wydeptana ścieżka widoczna na ziemi i delikatnie na mapach, a mapy pokazują już tylko brzeg lasu i ważne miejsca bez pojedynczych drzew i skał (dev54); wrogowie daleko od wszystkich bohaterów (ponad 70 m) zasypiają i nie zabierają mocy komputera, budzą się, gdy ktoś podejdzie bliżej niż 60 m (dev55); wrogowie pojawiają się na mapach dopiero, gdy bohater ich widzi (do 24 m, nie za drzewami), na pasku dziennik zadań stoi przed umiejętnościami, Poborca jest trzymany za rękojeść, a nie za jelec (dev56); dopracowane modele legendarne Kimiego mają w grze właściwe kolory zamiast prawie czarnych (dev57); miecze i topory jednoręczne leżą w zaciśniętej pięści w obu dłoniach (lewa dłoń z drugą bronią też się zaciska), legendarne rękawice mają drobną fakturę skóry, która nie „pływa” w ruchu, Kaptur Pokutnika jest z jasnoszarego lnu, a kamera deweloperska (End) porusza się klawiszami WASD, spacją i Ctrl (dev58); upadające przedmioty brzmią cicho według materiału (broń metalem, biżuteria dzwoneczkiem, mikstury szkłem), a legendarny odzywa się niskim dzwonem z narastającym połyskiem (dev59); dźwięki upadku są z prawdziwych nagrań CC0: broń i biżuteria z paczki metalowych odgłosów, a legendarny przedmiot to ciężkie uderzenie w gong z niskim dudnieniem, jak alarm filtra łupów w PoE (dev60); gong słychać przy każdym znalezionym przedmiocie legendarnym (także z narzędzi testowych) i trwa krócej, poniżej 2 sekund, a dołączający gracz nie słyszy naraz wszystkich leżących przedmiotów (dev61); początek gry: nowa postać najpierw ogląda pięć malowanych plansz z tekstem (można pominąć klawiszem Esc i obejrzeć ponownie przyciskiem „Wstęp” w menu), potem sołtys sam podchodzi do ogniska i opowiada o wsi, skrzyni, portalach i mnichu, a mnich nie zaczepia już przy bramie (dev62); po polsku mieszkańcy wsi i plansze wstępu mówią głosem z syntezy mowy (Piper, głosy darkman i gosia na licencji CC0; mężczyźni różnią się wysokością głosu) (dev63); sołtys nie podchodzi już do bohatera, tylko czeka przy ognisku (miejsce ElderWelcome w scenie wioski) i na swoje stałe miejsce przenosi się, gdy bohater wyjdzie z wioski; w jednej rozmowie każda kwestia jest czytana tylko raz, więc powrót do powitania go nie powtarza (dev64); powitanie i każda kwestia są czytane tylko raz w trakcie gry, także w kolejnych rozmowach, uderzenia w wroga nie mają już dźwięku (nagranie brzmiało źle), a mnożniki wybrane suwakami są teraz wartościami gry: złoto wypada z szansą 15%, mikstury życia 15%, zwoje 5%, wrogowie mają 4 razy więcej życia i zadają 3 razy większe obrażenia (dev65); okrzyk wojownika to krótkie „Hoo!” zamiast długiego krzyku z odgłosów bólu (dev66); za końcem leśnej ścieżki zaczynają się pola, drugi obszar aktu: otwarte pola ze zbożem i pastwiska podzielone płotami z przejściami, spalone zagrody (zwęglone ściany bez dachu, żar i dym), zdziczałe psy, grupy zbójów i na końcu, w ostatnim rzędzie, stodoła dziesięcinna, przed którą czeka Poborca z eskortą (mini-boss, zostawia kilka razy więcej łupów); poziom wrogów 3–5, kamień podróży przy wejściu na pola, pola na mapie regionu i w rogu ekranu; piwnica pod stodołą przyjdzie z podziemiami (dev67); nocne niebo widoczne z kamery zza pleców: gwiazdy, księżyc w stronę, z której pada jego światło, chmury rozświetlone przy księżycu i ciemna linia dalekiego lasu na horyzoncie zamiast pustej mgły; niebo daje też część światła otoczenia i odbicia, a widok z góry wygląda jak dotąd (dev68); gra w sieci nie rozłącza już gracza, którego komputer przez kilka sekund buduje świat po dołączeniu (dev69); zadanie sołtysa „Poborca danin” trafia do dziennika po rozmowie o poborcy, po jego śmierci każe wrócić do sołtysa, a sołtys płaci złotem i daje rodowy Miecz Sołtysów (zabity wróg oddaje 8% życia); poborca jest większy, stoi w żarzącym się kręgu, a walka z nim ma własny pasek „Mini-boss” u góry ekranu; po jego śmierci rozlega się gong i napis; mnich znowu zagaduje przy pierwszym wyjściu z wioski (dev70). Sołtys wita bohatera tuż obok niego i odwraca się do niego twarzą, okno rozmowy stoi nad głową rozmówcy; gra ma własny, większy kursor (brązowy, czerwony nad wrogiem, złoty nad osobą lub rzeczą do użycia); wejście do wioski, lasu lub na pola pokazuje nazwę obszaru i poziom wrogów; na polach walczą pachołkowie poborcy z mieczem i tarczą oraz wściekłe byki, a pola mają poziom 4–6 (dev71). Plansze wstępu mają najwyżej proporcje 16:9 z czarnymi pasami i w ich trakcie nie słychać ogniska, mnich odzywa się dopiero przy samej bramie, a blok tarczą zatrzymuje cały cios; gra i każda nowa postać zaczynają w widoku z góry (dev72). Córka sołtysa jest zadaniem w dzienniku (zostaje otwarte do części z porwanymi), nazwa obszaru stoi na środku przy górnej krawędzi, nieco mniejsza, przedmioty wypadają z szansą 15%, a nowa cecha „szansa na lepsze przedmioty” (magic find) z przedmiotów zwiększa szansę na magiczne, rzadkie i legendarne; suwaki narzędzi pokazują prawdziwe procenty, jest suwak rzadkości i przycisk odblokowania wszystkich punktów podróży; ciosy i krzyki są ciszej; poborca nie ma już kółka ani napisu, wyróżnia go wzrost i legendarny miecz Poborca Dziesięciny w ręku, który wypada z niego z dodatkową szansą 8% (dev73). Wrogowie całego obszaru losują poziom z jego zakresu (las 1–3, pola 4–6), zamiast rosnąć w głąb, a w rogu ekranu widać samą nazwę obszaru bez numeru (dev74). Poborca walczy sam, bez eskorty (jego ludzie krążą po polach), krzyczy o dziesięcinie dla zakonu i dogaduje w walce, otacza go ognista aura, która parzy z bliska (tarcza jej nie zatrzymuje), i co kilka sekund wiruje jak wojownik w cyklonie (dev75). Pod stodołą jest już losowana z ziarna piwnica z 5–6 połączonych sal, strażnikami i księgą danin; wejście przy stodole i drabina powrotna działają przez F, a znalezienie księgi zapisuje poszlakę i zmienia cel zadania (dev76). Księgę można przeczytać przed walką z poborcą albo po niej — nie cofa to zadania; w sali z księgą stoi skrzynia z osobną nagrodą dla każdego bohatera, a łupy nie zasłaniają drzwi ani drabiny (dev78, czeka na testy autora). Szczegóły: [CLAUDE.md](../CLAUDE.md).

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

1. **Pola:** zabij poborcę danin. Naprawdę okradał opata.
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

### Początek gry (decyzje autora 2026-12-06)

Dziś postać pojawia się przy ognisku i nikt nic nie mówi. Gra potrzebuje wprowadzenia, które od razu wciąga w intrygę zakonu, ale niczego nie zdradza.

- **Bohater to wędrowiec:** obcy, który trafia do wsi w złym momencie i zostaje wciągnięty w jej sprawy.
- **Wstęp na planszach (P: 5–6 ilustracji z tekstem):**
  1. Dolina, wieś i klasztor na wzgórzu, który od pokoleń „opiekuje się” okolicą.
  2. Daniny rosną z roku na rok: najpierw zboże, potem bydło.
  3. Kto nie płaci, traci dom; nocą wozy jadą drogą pod górę, do klasztoru, i wiozą ludzi.
  4. Wędrowiec idzie drogą przez las i widzi dym nad spaloną zagrodą.
  5. Brama wsi, przy niej mnich opatruje rannych.
- **Krótki filmik w silniku (P: 30–45 s)** zamiast lub po planszach: noc na polach, zbrojni z herbem zakonu wywlekają chłopa z domu, zagroda płonie, wóz z ludźmi odjeżdża w stronę klasztoru. Bez imion i bez zdradzania roli mnicha.
- **Intryga od razu:** pierwsze sceny pokazują okrucieństwo zakonu, a mnich zjawia się jako ten, który pomaga. Przy drugim przejściu ta sama scena znaczy co innego.
- **Postać wprowadzająca (jak Warriv w D2): sołtys.** Gdy bohater pierwszy raz pojawi się we wsi, sołtys podchodzi do ogniska i sam zaczyna rozmowę: kim jest, co się dzieje we wsi, kto tu mieszka (kupiec, kowal, myśliwa, mnich), gdzie jest skrzynia i jak wrócić portalem. Na końcu wskazuje mnicha przy bramie i pierwsze zadanie. Mnich przestaje zaczepiać bohatera sam przy bramie, jeśli sołtys już go przedstawił (P).
- **Głosy:** po polsku postacie mówią głosem z syntezy mowy (TTS), po angielsku na razie same napisy. Narzędzie i głosy muszą mieć licencję pozwalającą na publiczne repozytorium i darmowe wydanie; przed pobraniem pytamy autora.
- **Ilustracje:** przygotowuje Claude: własne obrazy wygenerowane narzędziami albo gotowe zasoby z internetu na licencji pozwalającej na publiczne repo (wpis w ASSETS.md, pytanie przed pobraniem). Styl mroczny i realistyczny jak gra, bez stylu bajki.
- Wstęp można pominąć i obejrzeć ponownie z menu (P). Pokazuje się przy pierwszym wejściu do gry nową postacią.

### Plan aktu pierwszego (decyzje autora 2026-12-06)

Akt ma być długi i bogaty jak pierwszy akt Diablo 2: kilka dużych obszarów, podziemia, zadania wymagające szukania i drobne sprawy ludzi ze wsi. Pierwsze przejście ok. 2–3 godzin (P), kolejne krócej. Poborca nie jest bossem aktu, tylko mini-bossem pól.

**Obszary po kolei.** W każdym jest kamień podróży.

| # | Obszar | Charakter | Wrogowie (P) | Podziemie | Poziom wrogów (P) |
|---|---|---|---|---|---|
| 1 | Wioska | Stała scena (obóz) | – | – | – |
| 2 | Las | Szeroki, gęste kępy, polany, chata, wóz | Zbóje, nożownicy, wilki, niedźwiedzie | Grota niedźwiedzicy | 1–3 |
| 3 | Pola i spalone zagrody | Otwarte pola, płoty, zgliszcza gospodarstw, które nie zapłaciły danin, stodoła dziesięcinna | Pachołkowie poborcy (miecz i tarcza), zbóje, kusznicy, zdziczałe psy, wściekłe byki, poborca (sam, z ognistą aurą i cyklonem) | Piwnica pod stodołą dziesięcinną | 4–6 |
| 4 | Bagna | Mgła, kładki, wąskie groble, grząskie miejsca | Przemytnicy, kłusownicy, bagienni sekciarze, dziki | Zatopiona jaskinia przemytników | 5–7 |
| 5 | Obóz najemników | Palisada, wieże, namioty, plac; sam obóz to stała scena wewnątrz losowego terenu | Najemnicy, tarczownicy, kusznicy | Loch obozu z więźniami | 7–9 |
| 6 | Cmentarz przyklasztorny | Groby, kaplice, mur, drzewa | Rabusie grobów, kaznodzieje | Krypty (2 poziomy) | 9–11 |
| 7 | Klasztor | Mury i dziedziniec (stała scena), potem wnętrze: korytarze, cele, kapitularz (2 poziomy) | Straż zakonna, tarczownicy, kaznodzieje | Wnętrze klasztoru | 11–13 |
| 8 | Kopalnia | Chodniki, szyby, pomosty (3 poziomy) | Nadzorcy, straż, najemnicy | Kopalnia | 13–15 |
| 9 | Arena finału | Stała scena | Opat, potem Wierzyciel | – | 15 |

- **Kształt jak w D2:** obszary są szerokie i otwarte (ok. 150–250 m), z nieregularną granicą z gęstego lasu, skał lub wody. Wyjście do następnego obszaru i wejście do podziemia leżą w losowym miejscu, trzeba ich szukać. Las też przechodzi na ten układ.
- **Podziemia** (4–6 krótkich) i wnętrza klasztoru i kopalni to lochy z pokojów i korytarzy z modułów, losowane z ziarna.
- **Stałe miejsca** (wioska, obóz najemników, dziedziniec klasztoru, arena) to sceny edytowane w Godocie jak `scenes/village.tscn`. Losowy teren rośnie wokół nich.
- **Wrogowie:** do finału ludzie i zwierzęta. Sekciarze na bagnach i w kryptach mają dziwną, mroczną moc (czarny dym, szepty, bladoniebieski ogień), której gra nie tłumaczy. To zapowiedź piekła.
- **Mini-bossowie i nazwani wrogowie** (jak „superunikaty” w D2): poborca (pola), herszt przemytników (bagna), herszt najemników (obóz), opiekun krypt (cmentarz), dowódca straży (klasztor). Do tego w każdym obszarze 1–2 nazwane elity z imieniem i stałymi cechami (P).

**Zadania.** Każde ma kilka kroków i wymaga szukania (dłuższe niż pierwsza wersja pierścienia). Nagrody są stałe i znane z góry, nigdy losowe: gracz ma chcieć je zdobyć.

| Zadanie | Kto daje | Przebieg (P) | Nagroda (P) |
|---|---|---|---|
| Pierścień Jutrzni (główne) | Mnich | Mnich odsyła do myśliwej. Ślady niedźwiedzicy w trzech miejscach lasu prowadzą do groty. Test lojalności jak dotąd | Pierścień albo nagroda mnicha |
| Poborca danin (główne) | Sołtys | Ocaleli ze spalonych zagród wskazują stodołę dziesięcinną, w piwnicy jest księga danin (poszlaka 1), potem poborca | Rodowy miecz sołtysa (stały przedmiot) |
| Dowódca straży (główne) | Mnich | Klasztor: wejście przez mury, klucze do wnętrza, dowódca (poszlaka 2) | Stały bonus (P) |
| Porwani i opat (główne) | Mnich | Kopalnia: uwolnienie porwanych na trzech poziomach, „opat” (poszlaka 3), finał | Finał |
| Zaginieni (poboczne) | Myśliwa | Ślady ludzi na bagnach w kilku miejscach, przemytnicy trzymają ich w zatopionej jaskini | +1 punkt umiejętności |
| Napadnięta karawana (poboczne) | Kupiec | Rozbity wóz na polach, skradzione skrzynie w trzech obozowiskach | Stała zniżka u kupca i lepszy hazard |
| Obóz najemników (poboczne) | Sołtys | Odbić więźniów z lochu, zabić herszta, spalić kontrakt z zakonem | +5 punktów atrybutów |
| Zbezczeszczone groby (poboczne) | Grabarz (nowy we wsi) | Rabusie i sekciarze w kryptach, odzyskać relikwię | Stała odporność lub życie (P) |
| Ruda dla kowala (poboczne) | Kowal | Rzadka ruda w kopalni | Kowal raz dodaje wybraną cechę magiczną do przedmiotu |

**Przyziemne sprawy ludzi** (krótsze, część zupełnie opcjonalna, też ze stałymi nagrodami):

- **Krzywda:** w lesie leży pobita i skrzywdzona kobieta, napadnięta przez ludzi poborcy. Bohater może ją odprowadzić lub zostawić. Później jest w wiosce i żąda zemsty na trzech sprawcach z imionami (pola i obóz najemników). Bez dosłownych scen, tylko rozmowy i skutki.
- **Zaginiony syn:** matka we wsi szuka syna, który poszedł do lasu po drewno. Ślady prowadzą do piwnicy na polach. Można go uratować albo przynieść tylko jego rzecz, jeśli bohater zwleka (P).
- **Dezerter:** młody najemnik ukrywa się na bagnach i prosi o schronienie we wsi. Można go wydać sołtysowi albo ukryć. Każdy wybór ma inną nagrodę i inne rozmowy.
- **Krowa za daninę:** rodzina oddała ostatnią krowę poborcy. Bohater może ją odzyskać ze stodoły dziesięcinnej, wtedy krowa wraca do zagrody we wsi.

**Kolejność budowy (P):**

1. Generator szerokich obszarów i przebudowa lasu (z grotą).
2. Przejścia między obszarami, kamień podróży w każdym, mapa regionu z wieloma obszarami.
3. Początek gry: plansze, sołtys wprowadzający (dev62) i polskie głosy (dev63) są; został filmik.
4. Pola i spalone zagrody: poborca, karawana, krzywda, krowa.
5. Generator lochów z modułów: piwnica stodoły.
6. Bagna: zaginieni, dezerter, zaginiony syn.
7. Obóz najemników (stała scena) i jego loch.
8. Cmentarz i krypty, grabarz.
9. Klasztor: dziedziniec (scena) i wnętrze.
10. Kopalnia, finał, opat i Wierzyciel, NG+.
11. Wydanie 0.1 po ukończeniu całego aktu.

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
- **Las (P, dev30, dev31; zostanie przebudowany na szeroki obszar według planu w rozdziale 7):** z bramy wioski prowadzi kręta ścieżka części 48 × 48 m na północ, do końca drogi (później brama klasztoru). Od niej odchodzą krótkie ślepe odnogi, czasem dwie sąsiednie części łączy dodatkowe szerokie przejście. Ściany lasu są nieregularne, w środku części stoją kępy drzew i skał, a między nimi otwarte polany. Wokół rośnie gęsty las, przez który nie da się przejść.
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
| Lokacje | Wioska, las, pola, bagna, obóz najemników, cmentarz, klasztor, kopalnia, arena finału (plan niżej w rozdziale 7) |
| Moduły map | Szerokie obszary z generatora plus moduły lochów |
| Zadania | 4 główne, 5 pobocznych, 4 sprawy ludzi, 3 poszlaki, 2 finały |
| Postacie w obozie | ok. 8 (z grabarzem, skrzywdzoną kobietą, matką i ewentualnie dezerterem) |
| Wrogowie | 5 typów i elity, 2 minibossowie, 2 bossowie |
| Umiejętności | 18 |
| Przedmioty | ok. 35–40 bazowych, 30 losowych cech, 12–14 unikatów |
| Teksty | ok. 500–750 wpisów na język |
| Poziom na koniec aktu | ok. 12–15 |
| Pierwsze przejście | jak pierwszy akt D2, ok. 2–3 godzin |
| Kolejne przejścia | ok. 30–60 minut |

## 15. Etapy (P)

### Wersja 0.1: pełny akt pierwszy (decyzja autora 2026-12-06)

Pierwsze wydanie dopiero po całym akcie pierwszym (plan i kolejność budowy w rozdziale 7), akt drugi to 0.2 i tak dalej. Kroki 1–5 poniżej to sprawdzenie podstaw, które już działa: Łup, ekwipunek, wspólna skrzynka z prostym sortowaniem, zapis i co-op.

1. Ruch, unik i dwóch graczy na jednej mapie (zrobione, sprawdzone lokalnie w 4 osoby)
2. Walka obu klas i pierwsi wrogowie (działa, poprawione po uwagach autora, balans do oceny)
3. Łup, ekwipunek, skrzynka i zapis (działa, czeka na ocenę autora)
4. Poziomy, statystyki i pierwsze umiejętności (działa, czeka na ocenę autora)
5. Losowe mapy, obóz i handlarz (w toku: wioska z ludźmi, handlarzem i kowalem; las jako ścieżka części 24 × 24 m na północ z odnogami i grupami wrogów silniejszymi w głębi)
6. Dalej według planu aktu w rozdziale 7: szerokie obszary, pola z poborcą, lochy, bagna, obóz najemników, cmentarz, klasztor, kopalnia, finał

Narzędzia testowe (poziomy, punkty, nieśmiertelność i inne) odblokowuje wpisanie /marvin na czacie, potem otwiera je klawisz Home. W gotowej grze ich nie będzie.

Interfejs (decyzje autora): czat dla wszystkich pod Enterem, wiadomości z imieniem autora, można je przesunąć myszą. Minimapa w rogu, którą można przesuwać, a przy otwartym ekwipunku staje przy nim i bledsza. Pod Tab duża mapa nałożona na grę albo w oknie, z wrogami i sojusznikami. Alt przełącza napisy przedmiotów albo (w ustawieniach) pokazuje je tylko trzymany. Menu pod Esc otwiera okna: ogólne (pola wyboru), kamera, ekran i grafika, mapa i klawisze; liczby ustawia się suwakami, tryby przyciskami obok siebie. Tryby ekranu: w oknie, pełny ekran bez ramek i obraz na środku (pełny ekran, obraz 3D w wybranej rozdzielczości, czarne pasy po bokach, dla słabszej grafiki). Limit klatek: włącznik, suwak 30–240 co 10 albo wpisana wartość. Domyślny widok: z góry (zmiana autora 2026-12-07; wcześniej postać na środku), nowa postać zawsze zaczyna w nim. Widoki: z góry, przez ramię (F9), postać na środku z celownikiem nad głową (F10), reset kamery (F11); każdy widok zza pleców ma własną wysokość celownika i kąt.

Tłumaczenia z plików działają od pierwszego ekranu z tekstem.

### Później w akcie pierwszym

Pełne drzewka, zdrada, finał z opatem, potem Wierzyciel, NG+, pełne filtry skrzynki i hazard należą do wydania 0.1.

### Później

**Menu główne do całkowitej przebudowy** (decyzja autora 2026-12-06): wygląd, układ i to, co w nim jest, zaplanujemy z autorem później.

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
