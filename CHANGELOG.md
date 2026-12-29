# Co nowego

[In English](CHANGELOG.en.md)

## 1.1.2 (30 grudnia 2026)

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
