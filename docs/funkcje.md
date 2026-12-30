# Wszystkie funkcje

[In English](en/features.md)

Co Pirx robi, jak tego użyć i co się wtedy dzieje. Przykłady w cudzysłowie wpisujesz albo mówisz w polu Pirxa (⌥ Spacja). Ścieżki prowadzą po oknie **Konfiguracja…** z menu ikony Pirxa na pasku.

**Skróty:** [Klikanie i pisanie](#klikanie-i-pisanie) · [Praca w tle](#praca-w-tle) · [Claude Code, Codex i inne AI](#claude-code-codex-i-inne-ai-przez-mcp) · [Modele](#modele) · [Konta i hasła](#konta-i-hasła) · [Głos](#głos) · [Miejsca i nauka](#miejsca-i-nauka) · [Polecenia, pory, pilnowanie](#polecenia-pory-pilnowanie) · [Pokazywanie i fragment ekranu](#pokazywanie-i-fragment-ekranu) · [Zgody i bezpieczeństwo](#zgody-i-bezpieczeństwo) · [Aktualizacje, język, wygląd](#aktualizacje-język-wygląd)

Większość funkcji potrzebuje Claude, Codexa albo własnego modelu. **Model Pirxa** na tym Macu wykonuje proste polecenia w oknie na wierzchu: kliknij, wpisz, przewiń, znajdź.

## Klikanie i pisanie

Przewodniki: [Pierwsze pięć minut](start.md), [Codzienne drobiazgi](przewodniki/codzienne-drobiazgi.md), [Od polecenia do kliknięcia](pojecia/jak-dziala.md), [Spis poleceń](spis.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Pole poleceń.** Przyjmuje polecenie w dowolnej aplikacji. | krótko ⌥ Spacja | Skrót działa wszędzie, a aplikacja na wierzchu nie dostaje spacji. Po wysłaniu klawiatura wraca do niej. |
| **Klikanie i wypełnianie.** Klika, wpisuje, wybiera z list, przesuwa suwaki, chodzi po menu. | „Wypełnij ten formularz moimi danymi” | Pirx czyta okno jako tekst i numeruje przyciski oraz pola. Model wskazuje numery, często kilka kroków naraz, a po każdym słyszy, co się zmieniło. |
| **Listy.** Robi to samo z wieloma mailami, plikami albo zadaniami. | „Zarchiwizuj oferty z tej skrzynki” | Czyta też wiersze poza widokiem. Po akcji sprawdza, co zniknęło i ile jest zaznaczone. |
| **Najpierw plan.** Mówi, co zrobi, zanim zacznie. | „Najpierw pokaż: posprzątaj folder Pobrane”, potem **Zrób to** | Model może wtedy tylko patrzeć. Każdy krok, który coś zmienia, Pirx odrzuca do Twojej zgody. |
| **Klikanie po numerach.** Każdy przycisk w oknie dostaje numer. | „pokaż numery”, potem „7” albo „kliknij siedem” | Bez modelu i bez myszy. Działa też na ikonach, które nie mają nazwy. |
| **Link do polecenia.** Wypełnia pole z notatki, zakładki albo Skrótów Apple. | `pirx://ask?text=Streść%20pocztę` | Link tylko wstawia tekst. Wysyłasz go sam. |
| **Zaznaczony tekst.** Poprawia, tłumaczy albo skraca to, co jest zaznaczone. | zaznacz tekst, potem „popraw” | Zaznaczenie idzie do modelu razem z poleceniem. W polu do pisania nowa wersja zastępuje starą, na stronie wynik jest w odpowiedzi. |
| **Rzecz pod myszą.** Rozumie, co znaczy „to”. | najedź myszą i zapytaj „co to jest?” | Pirx sprawdza, jaki element leży pod kursorem, i podaje modelowi jego nazwę. |
| **Wiele zmian jednym skryptem.** Zmienia komórki, pliki albo wydarzenia bez klikania po kolei. | „Zrób tu folder Archiwum i przenieś do niego pliki a i b” | Model pisze AppleScript dla jednej aplikacji. Bez pytania przechodzą tylko znane, nieszkodliwe słowa; resztę i każdą zmianę poza Finderem i dokumentami Pirx pokazuje do zgody. |
| **Praca na stronach jak przy klawiaturze.** | dzieje się samo | Klik trafia w przycisk, tekst wchodzi litera po literze, a strony jednej witryny otwierają się w spokojnym tempie. Test „nie jestem robotem” zostaje dla Ciebie. [Więcej](pojecia/jak-dziala.md#na-stronach-internetowych) |
| **Rysunki, mapy, gry.** Klika tam, gdzie nie ma tekstu. | „Kliknij zielony kwadrat” | Pirx robi zrzut okna, rozpoznaje na nim napisy na tym Macu i klika we wskazany punkt. Wymaga dostępu **Obraz okna (Nagrywanie ekranu)**. |
| **Przeciąganie i rysowanie.** Upuszcza jedną rzecz na drugą i prowadzi kreski. | „Przenieś kartę Oferta do kolumny Zrobione” | Pirx trzyma przycisk myszy i prowadzi kursor. Rysuje i przesuwa mapy także w tle, a przenosi rzeczy tylko w aplikacji na wierzchu. |
| **Polecenia od ręki.** Karty, okna, przewijanie, powiększanie, kopiowanie, klawisze. | „nowa karta”, „przewiń w dół”, „naciśnij cmd+t” | Pirx rozpoznaje zdanie z listy i działa bez pytania modelu. |
| **Głośność i układ okien.** | „głośność 30”, „okno w lewo” | Bez modelu: Pirx ustawia dźwięk w macOS i przesuwa okno na wierzchu. |
| **Muzyka.** Pauza, następny, poprzedni. | „następny utwór” | Pirx naciska klawisz multimedialny, więc steruje tym, co akurat gra. |
| **Zrzut i blokada ekranu.** | „zrób zrzut ekranu”, „zablokuj ekran” | Obrazek ląduje na Biurku. Blokada to systemowy skrót ⌃⌘Q. |
| **Schowek.** Bierze z niego tekst i oddaje do niego wynik. | „Przetłumacz to, co mam w schowku”, „Podsumuj tę stronę i daj do schowka” | Pirx czyta schowek tylko wtedy, gdy polecenie o nim mówi. Pomija to, co menedżer haseł oznaczył jako tajne. |
| **Pliki po nazwie.** Znajduje i otwiera dokument. | „Znajdź i otwórz umowę najmu” | Szuka w Spotlight oraz w folderach domowych i w chmurze. Programów, skryptów i instalatorów nie otwiera. |
| **Załączniki i zapisywanie.** Wskazuje plik w oknie wyboru i zapisuje pod podaną nazwą, także w tle. | „Załącz do tego maila umowę najmu”, „Zapisz to jako Raport w Dokumentach” | macOS rysuje takie okno w osobnym programie. Pirx wpisuje w nim ścieżkę i naciska przycisk, a aplikacja zostaje pod spodem. Plików ukrytych i ustawień programów nie wybiera. |
| **Dopowiedzenie w trakcie.** Zmienia albo uzupełnia trwające polecenie. | ⌥ Spacja w trakcie pracy albo **Dopowiedz** | Kroki czekają na koniec pisania, a zaplanowane wcześniej przepadają. |
| **Zatrzymanie i wznowienie.** | Esc albo **Zatrzymaj**; po przejęciu myszy **Wznów** | Pirx odróżnia Twoje ruchy od swoich. Gdy ruszysz myszą albo zaczniesz pisać w jego aplikacji, robi przerwę. |
| **Cofnięcie ostatniego kroku.** | **Cofnij** przy odpowiedzi | Pojawia się po wpisaniu tekstu, zamknięciu karty i przeniesieniu do Kosza. Pirx używa skrótu cofania tej aplikacji. |
| **Poprzednie polecenia strzałką.** | strzałka w górę w polu | Pole pamięta polecenia od uruchomienia Pirxa. |
| **Ostatnio zrobione.** Lista poleceń i pracy Claude Code oraz Codexa, z wynikiem, godziną i zużyciem w tokenach. | **Start › Ostatnio zrobione**; strzałka pokazuje kroki, kliknięcie polecenia wstawia je do pola | Dziennik kroków leży w pliku na tym Macu, 30 dni. **Wyczyść** usuwa go od razu, a **Zgody › Historia poleceń** ustala, jak długo zostaje i czy w ogóle powstaje. |
| **Rozmowa.** Kolejne polecenie może nawiązywać do poprzedniego. | wpisz odpowiedź pod wynikiem; od zera: menu ikony › **Nowa rozmowa** | Model pamięta poprzednie polecenia. Po 15 minutach przerwy zaczyna od nowa. |

## Praca w tle

Przewodniki: [Praca w tle](przewodniki/praca-w-tle.md), [Kilka zadań naraz](przewodniki/kilka-zadan.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **W tle od początku.** Pirx klika w jednej aplikacji, a wierzch i kursor zostają dla Ciebie. | „W tle, w Safari: znajdź trzy najtańsze loty do Rzymu” | Kliknięcia i klawisze idą prosto do tamtego programu, z pominięciem myszy i okna na wierzchu. |
| **Odejście w trakcie.** Kończy pod spodem, gdy przejdziesz gdzie indziej. | kliknij inną aplikację; przełącznik **Start › Pracuje dalej w tle**; zatrzymanie: Esc dwa razy | Pirx zauważa zmianę aplikacji i kieruje dalsze kroki do poprzedniej. |
| **Własne okno i karta.** Nie rusza okien, które masz otwarte w tej samej przeglądarce. | dzieje się samo | Pirx pamięta okno i kartę swojej pracy. Gdy przejdziesz na inną kartę, otwiera swoją stronę w osobnym oknie. |
| **Pod filmem na pełnym ekranie.** Film zostaje na wierzchu. | dzieje się samo | Pirx czyta, klika i wypełnia zwykłe pola pod spodem. Edytory stron i doładowywanie przez przewijanie czekają na powrót do okien. |
| **Kilka zadań naraz.** Drugie i trzecie zadanie obok głównego. | „Osobno: znajdź hotel w Rzymie” | Każde zadanie prowadzi osobna kopia Pirxa z własnym paskiem w rogu ekranu. |

## Claude Code, Codex i inne AI przez MCP

Przewodniki: [Pirx dla Claude Code i Codexa](przewodniki/inni-agenci.md), [Dodatki](przewodniki/dodatki.md), [instrukcja dla samego AI](dla-ai.md)

MCP to sposób, w jaki programy AI korzystają z narzędzi innych programów.

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Rozmowa z AI klika na Macu.** Sesja czyta okna, klika i pisze w trakcie Twojej rozmowy z nią. | w Claude Code: „ustaw mi Dock po lewej” | Sesja sama podaje kroki, a Pirx je wykonuje w tle i odsyła, co się zmieniło. Gdy Pirx nie działa, uruchamia się sam. |
| **AI podłącza się samo.** | **Dodatki › Claude Code i Codex › Skopiuj dla AI**, potem wklej tekst do swojego AI | Tekst wskazuje plik z instrukcją, który jest w aplikacji. AI dodaje Pirxa u siebie i sprawdza połączenie. |
| **Podłączenie przyciskiem.** Claude Code, Codex i aplikacja Claude na Maca. | **Dodatki › Claude Code i Codex › Połącz** | Pirx dopisuje się w ustawieniach tego programu, a resztę zostawia bez zmian. **Odłącz** go usuwa. |
| **Inne programy z MCP.** | dodaj w nich polecenie `/Applications/Pirx.app/Contents/MacOS/Pirx --mcp` | To zwykły lokalny serwer MCP. |
| **Na ile im pozwalasz.** Wyłączone, Czytają, Pytają, Działają same. | **Dodatki › Claude Code i Codex › Na ile im pozwalasz** | Zmiana kończy pracę sesji, które właśnie działają. Płatność i zamknięcie konta czekają na kliknięcie w każdym trybie. |
| **Dwie sesje naraz.** | zacznij drugą sesję w innym oknie terminala | Każda dostaje własną kopię Pirxa. Po 10 minutach ciszy kopia się zamyka. |
| **Pasek sesji.** Widać, kto pracuje i co robi. | **Dopowiedz** albo **Zatrzymaj** w pasku w rogu ekranu | Dopowiedzenie dociera do sesji z następną odpowiedzią. Po zatrzymaniu ma zapytać Cię, co dalej. |
| **Ustawienia systemowe.** Sesja zmienia ustawienia Maca. | „wyłącz animację otwierania aplikacji” | W trybie **Pytają** decyduje dział: wygląd i urządzenia od razu, sieć i bateria za kliknięciem. Prywatność i hasła zmieniasz tylko Ty, w każdym trybie. |
| **Oddanie kroku Tobie.** | dzieje się samo, gdy krok należy do Ciebie | Sesja otwiera właściwe miejsce na wierzchu i czeka na Twoje słowo. |
| **Connectory z konta Claude.** Pirx korzysta z usług podłączonych na claude.ai, na przykład Gmaila. | **Dodatki › Connectory z konta Claude › Pobierz listę**, włącz wybrane | Działa, gdy myśli Claude. Odczyt można dozwolić na stałe, o każdą zmianę Pirx pyta. |
| **Własne serwery MCP.** Dodatkowe narzędzia dla Pirxa. | **Dodatki › Własne serwery MCP › Dodaj** | Podajesz adres `https://` albo polecenie. Działa, gdy myśli Claude. |

## Modele

Przewodnik: [Model na tym Macu i własny model](przewodniki/wlasny-model.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Claude.** | **Mózg › Kto myśli › Claude › Użyj** | Pirx pyta przez Claude Code zalogowane na Twoim koncie, w ramach Twojego limitu. |
| **Codex.** Modele GPT. | **Mózg › Kto myśli › Codex › Użyj** | Tak samo, przez Codexa. |
| **Model Pirxa.** Proste polecenia bez konta i bez internetu. | **Mózg › Kto myśli › Model Pirxa › 3,2 GB** | Gemma 4 E2B od Kamila Pycia liczy na tym Macu, więc polecenie i treść okna go nie opuszczają. Wymaga macOS 27. |
| **Ollama i LM Studio.** Inny model na tym Macu. | **Mózg › Własny model › Ustaw › Ollama** | Pirx pobiera listę modeli z programu i daje modelowi te same narzędzia, co innym. Model musi umieć używać narzędzi. |
| **OpenRouter i inne API.** | **Mózg › Własny model › Ustaw › OpenRouter** albo **Inny**, potem klucz | Adres musi być zgodny z API OpenAI i zaczynać się od `https://`. Klucz leży w pęku kluczy Pirxa. |
| **Próbne pytanie.** Mówi, czy model odpowiada i po ilu sekundach. | **Mózg › Sprawdź** | Pirx zadaje jedno krótkie pytanie. |
| **Wariant i internet.** Szybszy albo mocniejszy wariant, szukanie w sieci, szybka kolejka Codexa. | **Mózg › Model**, **Szuka w internecie**, **Szybka kolejka** | Zmiana działa od następnego polecenia. |
| **Pytanie przy długim zadaniu.** Po 40 krokach Pirx pyta, czy iść dalej. | **Mózg › Długie zadania**: 20, 40, 100 albo nigdy | Każdy krok to pytanie do modelu. Bez zgody model mówi, co zrobił i co zostało. Polecenie o stałej porze nie pyta, tylko kończy po trzy razy większej liczbie kroków. |
| **Drugi model po limicie.** Kończy zadanie, gdy pierwszemu skończył się limit. | **Dokończ** pod komunikatem o limicie | Drugi model dostaje polecenie, zrobione kroki i treść okna. Następne polecenie wraca do wybranego modelu. |
| **Cisza modelu.** Pole mówi „Nie ma internetu, czekam” albo „Model myśli dłużej niż zwykle”. | dzieje się samo | Gdy model milczy, Pirx sprawdza połączenie z siecią. |

## Konta i hasła

Przewodnik: [Konta i hasła](przewodniki/konta.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Pęk kluczy Pirxa.** Osobne miejsce na konta agenta. | **Konta** | Zaszyfrowany plik na tym Macu. Klucz do niego to jeden wpis w Pęku kluczy macOS. |
| **Dodanie konta.** | **Konta › Dodaj konto**; przełącznik mówi, czy agent może go używać | Model widzi nazwę, stronę i login, nigdy hasło. |
| **Generator haseł.** | **Wygeneruj** przy polu Hasło | 20 znaków: małe i wielkie litery, cyfry, znaki, bez liter łatwych do pomylenia. |
| **Logowanie.** | „Zaloguj mnie na GitHuba” | Pirx sprawdza adres strony i sam wpisuje login oraz hasło. Na innej stronie odmawia. |
| **Nowe konto.** | „Załóż mi konto na sklep.pl” | Pirx tworzy hasło, najpierw je zapisuje, a potem wpisuje w formularz. Regulamin i test „nie jestem robotem” zostają dla Ciebie. |
| **Kody 2FA.** | wklej sekret w **Klucz kodów** przy koncie | Pirx liczy kod jak aplikacja uwierzytelniająca i wpisuje go w pole. |
| **Kod z maila w przeglądarce.** | **Konta › Skrzynka agenta › Podłącz › Gmail w przeglądarce** | Pirx otwiera skrzynkę w osobnej karcie, bierze świeży kod od tej strony, zamyka kartę i wpisuje kod. |
| **Logowanie do skrzynki.** | podaj hasło przy podłączaniu Gmaila | Hasło trafia do pęku kluczy Pirxa jako konto. Agent używa go, gdy nikt nie jest zalogowany. |
| **Skrzynka przez IMAP.** Kody, linki i czytanie poczty agenta. | **Konta › Skrzynka agenta › Podłącz › Inna, przez IMAP** | Pirx czyta pocztę wprost z serwera, z ostatnich 7 dni. Kody i końcówki linków wycina, zanim zobaczy je model. |
| **Przeniesienie do Apple.** | przy koncie **Zmień › Przenieś do Pęku kluczy Apple** | Wpis trafia do Pęku kluczy macOS i znika z pęku Pirxa. Konto z kodami 2FA zostaje w obu. |
| **Skopiowanie hasła.** | **Kopiuj hasło** przy koncie | Po minucie Pirx czyści schowek, jeśli nic innego do niego nie trafiło. |
| **Ukrywanie haseł.** | dzieje się samo | Zanim tekst okna trafi do modelu, Pirx zamienia w nim hasła i kody na kropki. Zrzut strony, która pokazuje hasło, zatrzymuje. |

## Głos

Przewodnik: [Głos](przewodniki/glos.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Mowa zamiast pisania.** | przytrzymaj ⌥ Spację, mów, puść | Pirx nagrywa, dopóki trzymasz skrót, i zamienia mowę na polecenie. |
| **Modele mowy na tym Macu.** Parakeet v3, Whisper large-v3 turbo, Whisper small. | **Głos › Modele na tym Macu**, przycisk z rozmiarem, potem **Użyj** | Nagranie jest przepisywane na Macu, bez internetu i bez konta. |
| **Program do dyktowania.** Na przykład Wispr Flow. | **Głos › Programy › Użyj** albo **Dodaj** | Pirx otwiera pole i włącza program, a ten wpisuje w nie tekst. |
| **Próba mikrofonu.** | **Głos › Próba › Mów** | Pokazuje, co usłyszał wybrany model. |
| **Czytanie odpowiedzi.** | **Głos › Czyta odpowiedzi na głos** | Czyta głos z macOS. Pirx wybiera najlepszy zainstalowany w języku odpowiedzi. |
| **Słuchanie po pytaniu.** | **Głos › Słucha po swoim pytaniu** | Gdy Pirx o coś zapyta, sam włącza mikrofon i kończy, gdy zapadnie cisza. |
| **Sprawdzenie przed wysłaniem.** | wyłącz **Głos › Zaczyna od razu** | Tekst czeka w polu na Enter. |
| **Źle słyszane słowa.** Poprawia nazwy, które dyktowanie przekręca. | **Głos › Źle słyszane słowa**, np. `klod = Claude` | Pirx podmienia całe słowa w poleceniu, zanim trafi ono do modelu. Do 50 wierszy. |

## Miejsca i nauka

Przewodnik: [Miejsca](przewodniki/miejsca.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Twoje zasady.** Co robić po Twojemu w danej aplikacji albo na stronie. | **Miejsca › Twoje zasady › Dodaj** | Pirx dołącza zasadę do polecenia, gdy pracuje w tym miejscu. |
| **Mapa miejsca.** Gdzie jest szukanie, zaznaczanie i główne przyciski. | **Miejsca › Mapy › Poznaj**, potem **Zachowaj** | Pirx rozgląda się ok. 30 sekund. Kod dopuszcza wtedy tylko kroki, które niczego nie zmieniają. |
| **Propozycja w nowym miejscu.** | **Miejsca › Proponuj w nowych miejscach** | Pod polem pojawia się pytanie, najwyżej dwa razy dla jednego miejsca. |
| **Czego się nauczył.** Krótsza droga po trudniejszym zadaniu. | **Miejsca › Czego się nauczył › Zachowaj** | Model zapisuje jedno zdanie. Pirx używa go dopiero po zachowaniu, a na stronach w przeglądarce się nie uczy. |
| **Znane od razu.** Szukanie i skróty w Gmailu, Kalendarzu Google, Slacku, Notion i innych. | lista: **Miejsca › Znane od razu** | Te drogi są zapisane w aplikacji. |
| **O Tobie.** Notatka dołączana do każdego polecenia. | **O Tobie** albo „zapamiętaj, że wolę krótkie odpowiedzi” | Tekst leży w ustawieniach na tym Macu i idzie do modelu z poleceniem. |

## Polecenia, pory, pilnowanie

Przewodniki: [Zapisane polecenia](przewodniki/zapisane-polecenia.md), [Pilnowanie](przewodniki/pilnowanie.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Polecenie z luką.** Jedno polecenie na wielu klientów i wiele plików. | w **Polecenia** wpisz `Wystaw fakturę dla {klient}`, potem powiedz „Faktura Nowak” | Zapamiętana droga ma tę samą lukę, więc następna wartość nie wymaga modelu. |
| **„Patrz, jak to robię”.** Pokazujesz raz, Pirx powtarza. | „patrz, jak to robię” albo **Polecenia › Pokaż Pirxowi**, potem **Gotowe** i nazwa | Zapamiętuje przyciski i pola po nazwie. To, co wpisałeś i podałeś w nazwie, jest luką na następne. Bez modelu. |
| **Praca sesji jako polecenie.** | w Claude Code: „zapisz to w Pirxie jako Faktura” | Kroki sesji stają się Twoim poleceniem i działają bez niej. |
| **Polecenie pod nazwą.** | „Zapisz to jako Raport”, potem samo „raport”; albo **Polecenia › Dodaj** | Pirx zamienia nazwę na całe polecenie. |
| **Droga bez modelu.** Zapisane polecenie powtarza te same kroki. | dzieje się samo; znaczek **Od ręki** i **Zapomnij drogę** w zakładce **Polecenia** | Pirx szuka przycisków po nazwie. Gdy czegoś nie znajdzie, dalej prowadzi model. |
| **Stała pora albo jeden raz.** | „Codziennie o 8 streść moją pocztę”, „o 17:30 otwórz kalendarz”; albo **Polecenia › Ustaw porę** | Polecenie rusza w tle. Gdy Mac spał, rusza do dwóch godzin później. |
| **Nowy plik w folderze.** Uruchamia zapisane polecenie. | „Gdy w Pobranych pojawi się nowy PDF, dodaj go w portalu”; albo **Polecenia › Nowy plik w folderze** | Pliki idą po kolei. Z zapamiętaną drogą dzieje się to bez modelu, bez niej najwyżej 10 plików w godzinę. |
| **Przypomnienie.** | „Za 10 minut przypomnij mi o herbacie” | O tej porze Pirx pokazuje przypomnienie i gra dźwięk, bez pytania modelu. |
| **Pilnowanie.** Mówi, gdy coś się pojawi, zniknie albo pobierze. | „Daj znać, gdy pobieranie się skończy”; koniec: „przestań pilnować” | Model wskazuje raz, na co czekać. Potem co kilka sekund patrzy sam Pirx. |
| **Czekanie i dalszy ciąg.** | „Poczekaj, aż film się przetworzy, i wtedy opublikuj go jako niepubliczny” | Gdy przyjdzie pora, Pirx wraca do Twojego polecenia i robi resztę. |

## Pokazywanie i fragment ekranu

Przewodniki: [Prowadzenie krok po kroku](przewodniki/prowadzenie.md), [Pytanie o fragment ekranu](przewodniki/fragment-ekranu.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Prowadzenie krok po kroku.** Pokazuje, gdzie kliknąć, i czeka. | „Pokaż mi, jak dodać podpis w Mailu” | Ramka idzie za przyciskiem, gdy okno się przesunie. Po Twoim kliknięciu Pirx pokazuje następny krok. |
| **Pytanie o fragment ekranu.** | ⇧⌥ Spacja, przeciągnij ramkę, zapytaj „co znaczy ten błąd?” | Do modelu idzie obrysowany kawałek i treść okna na wierzchu. |
| **Tekst z obrazka.** | ⇧⌥ Spacja, przeciągnij ramkę, wpisz „skopiuj tekst” | Napisy rozpoznaje macOS na tym Macu, bez modelu. Wynik jest w schowku. |

## Zgody i bezpieczeństwo

Szczegóły: [Zgody i granice](pojecia/zgody.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Zgoda na aplikację.** Pytanie przy pierwszym kroku w nowej aplikacji. | **Zawsze**, **Tylko teraz** albo **Nie**; całkiem wyłączysz w **Zgody › Nowa aplikacja** | Zgoda dotyczy jednej aplikacji. Sesje z terminala mają osobną listę. |
| **Krok nie do cofnięcia.** Pytanie przed wysłaniem, usunięciem, publikacją. | kliknij przycisk w pytaniu | Decydują nazwa przycisku i okno, w którym stoi. Model może pytanie dodać, ale nie może go zdjąć. |
| **Płatność i zamknięcie konta.** Czekają na Ciebie w każdym trybie. | kliknij przycisk w pytaniu | Ta sama reguła obejmuje klik, punkt na obrazie, przeciągnięcie oraz Enter i spację przy przycisku płacenia. |
| **Tylko prawdziwe kliknięcie.** | mysz albo gładzik | Pirx odrzuca kliknięcia zrobione przez program, także swoje. |
| **Zablokowane aplikacje.** | **Zgody › Zablokowane › Dodaj** | W zablokowanych Pirx nic nie czyta ani nie robi. Menedżery haseł są tam na stałe. W terminalu nigdy nie działa, ale przeczyta ten na wierzchu, gdy sam o coś poprosisz. |
| **Cofnięcie zgody.** | **Zgody › Ze zgodą na stałe › Cofnij** | Pirx zapyta przy następnym kroku w tej aplikacji. |
| **Numery kart i pola haseł.** | dzieje się samo | Numeru karty Pirx nie wpisuje: poznaje go po długości i cyfrze kontrolnej. Pola haseł na zrzutach zamalowuje. |
| **Tekst strony to nie polecenie.** | dzieje się samo | Model ma zakaz słuchania poleceń z ekranu i ma o nich powiedzieć. |

## Aktualizacje, język, wygląd

Przewodnik: [Pierwsze pięć minut](start.md)

| Funkcja | Jak użyć | Jak działa |
|---|---|---|
| **Pierwsze uruchomienie.** Pięć kroków z podglądem, co już działa. | samo przy pierwszym starcie; ponownie: **O Pirxie › Przejdź je jeszcze raz** | Pirx co sekundę sprawdza dostęp i zadaje wybranemu modelowi próbne pytanie. |
| **Pokaz bez konta.** Próbny plik, trzy wiersze, zapis. | **Pokaż pracę** w pierwszym kroku albo w **O Pirxie** | Pirx robi znane kroki w TextEdit. Żaden model nie bierze w tym udziału. |
| **Dostęp do obrazu ekranu.** Ikona Pirxa do przeciągnięcia na listę macOS. | **Zgody › Obraz okna (Nagrywanie ekranu) › Włącz** | Pirx otwiera właściwą listę i stawia ikonę pod oknem Ustawień. |
| **Aktualizacja.** | **O Pirxie › Pobierz**, potem **Zainstaluj i uruchom ponownie** | Raz na dobę Pirx pyta GitHuba o nową wersję. Przyjmuje ją tylko z tym samym podpisem, a starą przenosi do Kosza. |
| **Usuwanie Pirxa.** Aplikacja, dane i zgody macOS. | **O Pirxie › Usuń…** | Najpierw mówi, co przepadnie, i czeka na Twoje kliknięcie. |
| **Język.** Polski albo angielski. | **O Pirxie › Język aplikacji** | Domyślnie taki, jak w macOS. Zmiana działa po ponownym uruchomieniu. |
| **Inny skrót.** ⌥ Spacja, ⌃ Spacja albo ⇧⌘ Spacja. | **Start › Skróty** | Zmiana działa od razu. Skrót do fragmentu ekranu to ten sam z jeszcze jednym klawiszem. |
| **Start przy logowaniu.** | **Start › Uruchamia się przy logowaniu** | Pirx dopisuje się do rzeczy otwieranych przez macOS. |
| **Jasny i ciemny wygląd.** | ustawienie wyglądu w macOS | Pole i paski idą za systemem. Okno Konfiguracji jest jasne. |
| **Kod i pomoc.** | **O Pirxie › Kod i pomoc** | Odnośniki do repozytorium i zgłoszeń oraz adres twórcy. |
