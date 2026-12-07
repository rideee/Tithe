# Dialogi i głosy — zasady dla Claude i Kimiego

Te zasady obowiązują przy pisaniu i poprawianiu polskich kwestii przeznaczonych do odczytania. Najpierw piszemy **mowę postaci**, dopiero potem literacki opis. Zmiany znaczenia fabuły, informacji o zadaniu lub warunków rozmowy wymagają uzgodnienia z Michałem.

## Jak pisać kwestię

1. **Przeczytaj ją na głos przed zatwierdzeniem.** Jeśli nie da się jej powiedzieć jednym naturalnym oddechem albo trzeba wracać do początku zdania, podziel ją.
2. **Używaj naturalnego szyku.** Najpierw najważniejsza informacja, potem szczegóły. Nie odkładaj orzeczenia na koniec tylko po to, by tekst brzmiał dostojnie.
3. **Pisz krócej.** Jedno zdanie = jedna myśl. Usuwaj powtórzenia, zbędne przysłówki i formuły w rodzaju „Rzeczy, które ludzie przynoszą…”.
4. **Zdania niedookreślone są dozwolone, gdy postać naprawdę tak mówi.** „Sto par. Odmówiłem.” jest dobre u kowala; nie zamieniaj każdej wypowiedzi w urzędowy raport.
5. **Pauzę buduj interpunkcją.** Krótka myśl przed puentą może być osobnym zdaniem. Wielokropek stosuj do niedopowiedzenia lub zawahania, nie jako ozdobnik w co drugiej kwestii.
6. **Nie każda wypowiedź potrzebuje poetyckiego zakończenia.** Unikaj wyszukanych metafor, których nie użyłaby dana postać. Jedno mocne słowo jest lepsze niż trzy efektowne porównania.
7. **Zachowaj świat i informacje mechaniczne.** Nie zmieniaj kierunków, liczb, nazw, warunków zadania ani relacji między postaciami pod pozorem poprawy stylu.
8. **Pisz wariant `.f` świadomie.** Zmieniaj zwroty do bohaterki i formy gramatyczne, ale nie rób z niej innej postaci. Jeśli kwestia nie wymaga rodzaju, wspólna wersja jest lepsza.
9. **Nie wpisuj instrukcji aktorskich do tekstu gry.** Kwestia musi nieść emocję bez dopisków „smutno” czy „gniewnie”.
10. **Po redakcji porównaj starą i nową wersję.** Nowa ma być łatwiejsza do powiedzenia i bardziej charakterystyczna, nie tylko inna.

## Głosy postaci

- **Narrator:** może być bardziej literacki niż NPC; spokój, dystans i ponura opowieść, bez tonu reklamy.
- **Sołtys:** potoczna mowa, zmęczenie, waga faktów i niedopowiedzenia. Nie przesadzać z archaicznością ani „chłopską” gwarą.
- **Mnich:** powściągliwość, krótkie myśli, spokój i gorycz. Bez kaznodziejskiego patosu w każdej wypowiedzi.
- **Kupiec:** mówi bezpośrednio do rozmówcy, lekko konspiracyjnie i sprzedażowo. Może zachęcać, ale bez jarmarcznego krzyku.
- **Kowal:** mało słów, konkret, twarda logika i suchy sarkazm. Dobre są krótkie pytania retoryczne.
- **Myśliwa:** pewność siebie, konkretne obserwacje i suchy dowcip. Bez kokieterii i bez udawania tajemniczej wieszczki.
- **Poborca:** autorska interpretacja Michała, po obróbce niski, ciężki i agresywny głos. Groźba i władza nad ofiarą, krótkie twarde zdania i wyraźne puenta; bez teatralnego wrzasku i kaznodziejskiego patosu.

## Generowanie i zmiana głosów

Jedynym syntezowanym głosem jest narrator wprowadzenia: `tools/make_voices.py` używa lokalnego Supertonic 3, presetu M5 i tempa z sekcji `SPEAKERS`. Klucze pięciu plansz dostarcza `tools/voice_lines.tscn`. Dialogi NPC pozostają wyłącznie tekstowe i generator ich nie obejmuje; poborca ma osobny workflow autorskich nagrań opisany niżej.

Nagrania są stałą bazą do końca aktu pierwszego. **Przed każdym nowym generowaniem lub ponownym nagraniem trzeba zapytać Michała.** Po wybranej zmianie przypisania wystarczy uruchomić generator ponownie; nie trzeba zmieniać kodu odtwarzania. Obecny dobór obniża wszystkie głosy o 2 półtony z kompensacją tempa i używa 16 kroków syntezy.

Po zakończeniu generowania trzeba uruchomić `Godot --headless --editor --path . --import`, a następnie ponownie uruchomić grę. Bez tego Godot może odtwarzać poprzednie nagrania z cache.

Model i zależności są lokalne, w ignorowanym `packs/voice-comparison`; nie dodawać ich do repozytorium. Docelowe WAV należą do własnych assetów Tithe na CC BY-SA 4.0, a pochodzenie modelu i jego licencję dokumentuje `ASSETS.md`.

## Referencyjne nagrania interpretacji

Porównywarka głosów ma lokalny rejestrator dziewięciu kwestii poborcy. Przeglądarka prosi o mikrofon dopiero po kliknięciu nagrywania; wyłącza automatyczną regulację, redukcję szumów i echa. Każde nagranie można odsłuchać, powtórzyć i zapisać jako mono WAV z natywną częstotliwością mikrofonu. Pliki trafiają do ignorowanego `packs/voice-comparison/recordings/<klucz>.wav`; jeśli serwer działa jeszcze bez endpointu zapisu, rejestrator pobiera WAV przez standardowy mechanizm przeglądarki (zwykle do folderu Pobrane). Nagrania nie są publikowane ani automatycznie używane przez grę. Po ponownym uruchomieniu serwera porównywarki dostępny jest lokalny endpoint zapisu, ograniczony do kluczy poborcy i plików WAV do 25 MB.

`tools/process_collector_recordings.py` buduje kandydatów `collector-performance-heavy` z nagrań Michała: przycina ciszę, obniża ton o 2 półtony z zachowaniem tempa, wzmacnia niski fundament i pasmo ataku, dodaje lekkie nasycenie, wyrównuje aktywną głośność i ogranicza szczyty. Oryginałów nie nadpisuje; przetworzone pliki pozostają w `packs/voice-comparison` do akceptacji odsłuchowej.
