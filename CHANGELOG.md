# Co nowego

[In English](CHANGELOG.en.md)

## 1.2.1 (2 stycznia 2027)

- **Płatność pyta także wtedy, gdy przeglądarka jest na wierzchu.** Gdy była na wierzchu, zanim Pirx otworzył w niej stronę, Enter albo spacja na „Zapłać” mogły przejść bez pytania. Przeglądarka podawała wtedy pasek adresu jako miejsce kursora, choć klawisze szły do strony. Teraz Pirx sprawdza to na samej stronie, a gdy jest za długa, żeby zdążyć, pyta. Dziękuję u/apptierlist za wskazówkę.

## 1.2.0 (30 grudnia 2026)

**Nowe**
- **Zapisane polecenia z luką.** „Wystaw fakturę dla {klient}” zapisujesz raz, a potem mówisz „Faktura Nowak”. Gdy droga jest zapamiętana, następny klient albo plik nie wymaga pytania modelu.
- **Praca Claude Code i Codexa jako Twoje polecenie.** Poproś sesję, żeby zapisała to, co zrobiła. Polecenie trafia na listę i działa bez niej.
- **Więcej pór:** „w każdy poniedziałek o 9”, „w środy i piątki o 17”, „co godzinę”, „co 30 minut”, także po angielsku i w Konfiguracji.
- **„Patrz, jak to robię”.** Robisz coś raz, a Pirx zapamiętuje kroki i powtarza je dla następnego klienta albo pliku. Model nie bierze w tym udziału.
- **Claude Code i Codex robią Twoje zapisane polecenia.** Powiedz w rozmowie „Faktura Nowak”, a sesja jednym wywołaniem odda to Pirxowi, który zna drogę. Nowe narzędzie MCP: `saved`.
- **„Najpierw pokaż”.** Pirx tylko się rozgląda i podaje plan. Zaczyna dopiero, gdy klikniesz **Zrób to**.
- **Nowy plik w folderze uruchamia polecenie.** „Gdy w Pobranych pojawi się nowy PDF, dodaj go w portalu dostawcy”. Folder ustawisz też przy zapisanym poleceniu.
- **„Pokaż numery”.** Każdy przycisk w oknie dostaje numer, a Ty mówisz „siedem”. Działa też na ikonach bez nazwy, bez myszy i bez modelu.
- **Pokaz bez konta.** W pierwszym kroku i w O Pirxie przycisk **Pokaż pracę** otwiera próbny plik, dopisuje trzy wiersze i zapisuje. Żaden model nie bierze w tym udziału.
- **Praca pod filmem.** Gdy oglądasz film na pełnym ekranie, Pirx pracuje pod spodem, a film zostaje na wierzchu.
- **Usuwanie jednym przyciskiem.** O Pirxie › **Usuń…** mówi, co przepadnie, i dopiero po Twoim kliknięciu usuwa aplikację, dane i zgody macOS.
- **Link, który wypełnia pole.** `pirx://ask?text=…` z notatki albo skrótu wstawia polecenie do pola. Wysyłasz je sam.
- **Data i godzina w jednym kroku** w formularzach stron i w aplikacjach.
- **Co i do kogo wyszło z Maca, przy każdym zadaniu.** Rozwiń je w Start › Ostatnio zrobione: do kogo trafiła treść, z jakich programów i ile było obrazów okna. Przy zapamiętanej drodze jest tam „Żaden model nie dostał treści”.
- **Zużycie przy każdym zadaniu** w Start › Ostatnio zrobione, w tokenach.
- **Po 40 krokach Pirx pyta, czy iść dalej.** Liczbę zmienisz w Mózg › Długie zadania, możesz też wyłączyć pytanie.
- **Gdy modelowi skończy się limit, zadanie może dokończyć drugi.** Pirx tylko proponuje, bo treść okna trafi wtedy do innej firmy.

**Działa pewniej**
- **Sesja Claude Code lub Codexa ma jedno własne okno przeglądarki** na wszystkie strony. Zamyka je po skończeniu, a Twoje karty i okna zostają nietknięte. Klika, pisze i przewija w nim także wtedy, gdy jesteś w innym oknie tej samej przeglądarki.
- **Na stronach klika i pisze jak przy klawiaturze.** Klik trafia w przycisk myszą tej strony, a tekst wchodzi litera po literze, więc działają podpowiedzi, kody po cyfrze i pola z formatem. Między stronami tej samej witryny Pirx zachowuje spokojne tempo.
- **Test „nie jestem robotem” zostaje dla Ciebie.** Pirx go rozpoznaje, zatrzymuje się i mówi, gdzie na Ciebie czeka. Gdy strona prosi, żeby zwolnić, każe modelowi przerwać.
- **Listy, które strona rysuje sama,** przyjmują wybór tak jak zwykłe. Przycisk schowany w przewijanym panelu Pirx najpierw przewija do widoku.
- **Praca w tle jest spokojniejsza.** Kolejne strony w Chrome, a na nich te same listy wyboru, nie wyciągają go już na wierzch, gdy piszesz gdzie indziej.
- **Seria szybkich kroków trafia także wtedy, gdy strona się przesuwa.** Pirx czeka, aż się uspokoi.
- **Polecenia o stałej porze i znane drogi nie usypiają swojej strony,** gdy inne okna ją zasłaniają.
- **Pierwsza strona sesji nie czeka już, aż przeglądarka opisze stronę od nowa.**
- **To samo na wielu stronach w jednym wywołaniu.** `steps` umie teraz otwierać strony i wybierać plik, a `scroll` przewija długą listę, aż pojawi się szukany tekst.
- **Prośba strony o powiadomienia albo lokalizację nie zasłania jej Pirxowi.** Pracuje dalej, a odpowiedź zostawia Tobie.
- **Kilka rzeczy w jednym spojrzeniu:** `look` z `find: "cena | dostawa"` szuka obu i mówi, czego nie ma. Słowa z paska adresu i kart podaje osobno, bo to nie treść strony.
- **Nagłówek „Ile zapłacisz” to nie płatność**, więc Pirx o niego nie pyta.
- **Okno o cookies nie zjada kliknięć po cichu.** Gdy leży na tekście, który ma być kliknięty, Pirx mówi, co zasłania i co z tym zrobić. Listy złożone ze zwykłych tekstów wybiera teraz jednym krokiem.
- **Dwie sesje naraz w jednej przeglądarce** czekają na siebie przy każdym kroku, więc litery jednej nie trafiają na stronę drugiej.
- **Zapamiętana droga naprawia się sama.** Gdy strona zmieni przycisk, model dokańcza zadanie i poprawia drogę na następny raz. Jedno potknięcie nie kasuje jej, a tego, co pokazałeś sam, Pirx nie zmienia ani nie wyrzuca.
- **Przyciski niżej na stronie widać od razu**, bez przewijania, a otwarcie strony od razu oddaje jej treść. Praca na wielu podobnych stronach, na przykład zmiana cen w ogłoszeniach, potrzebuje dzięki temu wyraźnie mniej kroków.
- **Długi tekst wchodzi cały i we właściwej kolejności.** Gdy edytor strony cofnie kursor albo zgubi słowa, Pirx to widzi i wpisuje tekst jeszcze raz, kawałek po kawałku.
- Strona zawsze dowiaduje się o wpisanym tekście, także w pustym edytorze.
- **Załącznik wchodzi, gdy pracujesz w innej aplikacji.** Gdy okno wyboru pliku nie przyjmie go za pierwszym razem, Pirx ponawia.
- **Pirx czyta więcej ze stron:** ceny po przecenie i oceny, które strona podaje tylko w nazwie grupy, oraz przyciski w głęboko zagnieżdżonych komentarzach. Gdy szukanego słowa nie ma w tekście, sprawdza obraz okna.
- **„Zrobione” znaczy zrobione.** Gdy po kroku okno wygląda tak samo, Pirx to mówi. Długą pracę sprawdza przed zakończeniem.
- **Claude Code i Codex zużywają mniej:** opisy narzędzi i odczyty okien po krokach są krótsze. Całe okno nadal daje `look`.
- Gdy w formularzu nie ma pola, o które prosisz („shipping city”), Pirx pyta zamiast wpisać tekst w podobne („Billing City”).
- Przypadkowe kliknięcie podczas pracy w tle nie zatrzymuje jej na zawsze.
- **Mniej zbędnych pytań o zgodę.** Skrypt, który tylko czyta z programu (na przykład z Poczty albo Muzyki), nie pyta. Zamknięcie okna dokumentu też nie, bo o niezapisane zmiany pyta sam macOS. Kasowanie, wysyłanie i zmiany w Poczcie, Notatkach czy Kalendarzu pytają.
- **Zapisane polecenie przechodzi samo przez kilka programów i kolejne pliki**, na przykład: dopisz do dokumentu w TextEdit, zapisz i dodaj go w portalu.
- W trybie „działa bez pytania” ustawianie suwaków i zaznaczanie tekstu nie odsyła już do pytań o zgodę.
- Aplikacja, której proces macOS zgubił, daje jasny komunikat. Wcześniej Pirx mógł zamiast niej czytać okno z przodu.

**Bezpieczeństwo**
- Przyciski okna zgody macOS („Pozwól”) nie pojawiają się już wśród przycisków aplikacji czytanej w tle, a kliknięcie ich jest zablokowane.

## 1.1.2 (29 grudnia 2026)

- **Wpisana wartość naprawdę jest w polu.** Gdy Pirx pracował w tle i otwierał kolejną stronę, przeglądarka potrafiła nie wpisać liter. Pirx mówił „zrobione” i zapisywał formularz ze starą wartością, na przykład ze starą ceną. Teraz budzi stronę przed pisaniem, a gdy pole się nie zmieniło, mówi o tym i nie klika dalej.
- **Skrypt, który zmienia notatkę albo przypomnienie, zawsze pyta o zgodę.** W aplikacji, w której Pirx może już działać, zapis typu „w tej notatce ustaw treść” mógł przejść bez pytania. Kasowanie i wysyłanie pytały także wcześniej. Zmiany w Finderze i w dokumentach (Numbers, Pages, Keynote, TextEdit, Excel, Word, PowerPoint) nadal nie pytają, bo da się je cofnąć. Bez pytania pracują też sesje Claude Code i Codexa, którym ustawisz „Działają same”.

## 1.1.1 (27 grudnia 2026)

- **Angielskie „No” i „Wait” nie psują polecenia.** „Open an account in this shop. No offers.” zostawało skrócone do „Open offers.”. Teraz Pirx bierze całe polecenie, a „Open Mail, no, Notes” nadal rozumie jako poprawkę.
- W angielskim oknie zgody na skrypt nie ma już polskiego słowa „skrypt”.
- Angielskie README ma angielskie nagrania.

## 1.1.0 (27 grudnia 2026)

- **Załączniki i „Zapisz jako” w tle.** Pirx wskazuje plik w oknie wyboru i zapisuje pod podaną nazwą, a Ty zostajesz w swojej aplikacji. Nowe narzędzie MCP: `choose_file`.
- **Widać, co AI zrobiło na Twoim Macu.** „Ostatnio zrobione” pokazuje też pracę Claude Code i Codexa, a strzałka rozwija kroki.
- **Historia poleceń pod kontrolą.** Domyślnie 30 dni, w Zgodach wybierzesz inaczej, a **Wyczyść** usuwa ją od razu.
- **Strony w tle nie zasypiają.** Pirx pracuje też na stronach, które doładowują się przy przewijaniu, i robi zrzut okna, gdy masz inną aplikację na pełnym ekranie.
- **Rysowanie w tle.** Kreski, mapy i suwaki działają, gdy jesteś w innej aplikacji, także na płótnie, którego macOS nie opisuje.
- **Źle słyszane słowa.** W zakładce Głos wpiszesz nazwy, które dyktowanie przekręca.
- **Pierwsze polecenie po instalacji nie czeka** na model tekstu, który macOS przygotowuje w tle.
- **Ostrzeżenie o tekście, który wydaje polecenia AI.** Gdy jest na stronie, Pirx go nie słucha i mówi o nim.
- Codex sam prosi o zgodę na zapis swoich ustawień, gdy podłączasz go wklejonym tekstem.
- Logowanie działa też na stronie, którą budujesz na tym Macu (`localhost`).
- `wait` widzi całą długą stronę i to, co leży pod okienkiem zgody. `find` zwraca krótsze odpowiedzi. Sesja po długiej przerwie rusza od nowa bez błędu.
- Sprawdzone uruchomienie na macOS 15, 26 i 27.

## 1.0.0 (26 grudnia 2026)

Pierwsze publiczne wydanie.

- **Klika i pisze w aplikacjach na Macu** z pola u góry ekranu, głosem albo na zlecenie Claude Code, Codexa i aplikacji Claude.
- **Twoje AI podłącza się samo.** Klikasz „Skopiuj dla AI”, wklejasz do Claude Code albo Codexa i od nowej sesji klikają na Twoim Macu w trakcie rozmowy. Działa też przycisk „Połącz”, także przy aplikacji Claude. Wybierasz, na ile im pozwalasz.
- **Ty wybierasz model:** Claude i Codex na Twoim abonamencie, model Pirxa na tym Macu (Gemma 4 E2B od Kamila Pycia, macOS 27) albo własny pod adresem zgodnym z OpenAI, także Ollama i LM Studio.
- **Praca w tle.** Ty piszesz w jednej aplikacji, Pirx klika w drugiej. Trzyma się swojego okna i swojej karty.
- **Sejf na konta.** Pirx ma własny, zaszyfrowany pęk kluczy i sam wpisuje z niego hasła. Zakłada konta, generuje hasła (także przyciskiem w oknie) i wkleja kody z maila albo z aplikacji 2FA.
- **Mowa bez internetu.** Parakeet i Whisper działają na tym Macu.
- **Pierwsze uruchomienie krok po kroku** z podglądem, co już działa. Na początku prosi tylko o Dostępność. O obraz ekranu prosi przy pierwszym użyciu i podsuwa ikonę do przeciągnięcia na listę.
- **Aktualizacje z aplikacji** ze sprawdzeniem podpisu.
- **Po polsku i po angielsku.** Język aplikacji, stałe pory i polecenia od ręki.
- **Miejsca.** Twoje zasady dla aplikacji i stron, mapy i wskazówki po trudniejszych zadaniach.
- **Zapisane polecenia, pilnowanie i pytania o fragment ekranu.**
