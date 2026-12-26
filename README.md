<p align="center"><img src="assets/ikona/pirx.png" width="104" alt="Ikona Pirxa"></p>
<h1 align="center">Pirx</h1>
<p align="center"><strong>AI, które samo klika na Twoim Macu. Darmowe, otwarte i z modelem, który wybierzesz Ty.</strong></p>
<p align="center"><a href="https://github.com/marcinkowskimikolaj/pirx/releases/latest"><b>Pobierz</b></a> · <a href="docs/start.md">Pierwsze pięć minut</a> · <a href="docs/README.md">Dokumentacja</a> · <a href="CHANGELOG.md">Co nowego</a> · <a href="README.en.md">In English</a></p>

![Pirx pracuje w oknach pod spodem, a Ty piszesz w swoim](docs/obrazy/banner.pl.png)

Napisz albo powiedz, co ma się stać. Pirx przeczyta okno, ułoży kroki i zrobi to w aplikacjach, których używasz: kliknie, wpisze, przełączy, sprawdzi skutek. Ty w tym czasie robisz swoje.

![Ktoś pisze notatkę, a Pirx w oknie pod spodem wypisuje go z pięciu newsletterów](docs/obrazy/praca-w-tle.gif)

<p align="center"><sub>„Wypisz mnie ze wszystkich newsletterów w tej skrzynce”. Nagranie w normalnym tempie, na stronie testowej.</sub></p>

## Zainstaluj

1. [Pobierz plik DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest), otwórz go i przeciągnij Pirxa na folder Aplikacje.
2. Otwórz Pirxa. macOS zatrzyma go, bo Pirx nie ma płatnego certyfikatu Apple. Wejdź w **Ustawienia systemowe › Prywatność i ochrona**, zjedź na dół i kliknij **Otwórz mimo to**. Robisz to raz.
3. Dalej prowadzi pierwsze uruchomienie: dostęp do Maca, model, głos, zgody i pierwsze zadanie.

Potrzebujesz Maca z Apple silicon i macOS 15 albo nowszego. Wolisz zbudować sam? [Budowanie i testy](docs/rozwoj/budowanie.md).

## Ty wybierasz mózg

![Claude, GPT przez Codex, własny model albo model Pirxa na tym Macu](docs/obrazy/modele.pl.png)

| Model | Czego potrzebujesz | Koszt |
|---|---|---|
| Claude | [Claude Code](https://code.claude.com/docs/en/setup), zalogowany | Twój abonament |
| GPT | [Codex](https://developers.openai.com/codex/cli), zalogowany | Twój abonament |
| Model Pirxa na tym Macu | macOS 27 i 5 GB na dysku | 0 zł, nic nie wychodzi z Maca |
| Własny model | adres API zgodnego z OpenAI, także [Ollama](https://ollama.com/download) i LM Studio | według dostawcy |

Model musi umieć używać narzędzi. [Jak podłączyć własny](docs/przewodniki/wlasny-model.md)

## Co potrafi

| | |
|---|---|
| **Zrobi to za Ciebie** | „Wypełnij formularz moimi danymi”, „zarchiwizuj oferty z tej skrzynki” |
| **Pracuje w tle** | Ty piszesz w jednej aplikacji, on klika w drugiej. [Jak](docs/przewodniki/praca-w-tle.md) |
| **Loguje się i zakłada konta** | Hasło wpisuje z własnego pęku kluczy, a model go nie widzi. [Jak](docs/przewodniki/konta.md) |
| **Słucha i mówi** | Przepisuje mowę na Macu, bez internetu. [Jak](docs/przewodniki/glos.md) |
| **Pracuje dla Claude Code i Codexa** | Sesja w terminalu dostaje ręce do klikania. [Jak](docs/przewodniki/inni-agenci.md) |
| **Zapamięta drogę** | Zapisane polecenie za drugim razem idzie bez modelu. [Jak](docs/przewodniki/zapisane-polecenia.md) |
| **Robi kilka rzeczy naraz** | „Osobno: znajdź hotel” rusza obok tego, co już robi. [Jak](docs/przewodniki/kilka-zadan.md) |
| **Pokaże, gdzie kliknąć** | Zaznacza jedno miejsce, czeka na Ciebie i pokazuje następne. [Jak](docs/przewodniki/prowadzenie.md) |
| **Odpowie na pytanie o fragment** | Obrysuj wykres albo skan i zapytaj. [Jak](docs/przewodniki/fragment-ekranu.md) |
| **Trzyma się Twoich zasad** | W każdej aplikacji i na każdej stronie może robić coś po Twojemu. [Jak](docs/przewodniki/miejsca.md) |
| **Pilnuje** | „Daj znać, gdy pobieranie się skończy”. [Jak](docs/przewodniki/pilnowanie.md) |

![Pirx rozkłada dziewięć plików w Finderze do trzech folderów](docs/obrazy/finder.gif)

<p align="center"><sub>„Posprzątaj ten folder: zdjęcia do folderu Zdjęcia, PDF-y do Dokumenty, teksty do Notatki”. Normalne tempo.</sub></p>

## Ręce dla Claude Code i Codexa

![Claude Code przełącza Maca na ciemny wygląd w Ustawieniach systemowych](docs/obrazy/claude-code.gif)

<p align="center"><sub>Nagranie przyspieszone 1,5 raza.</sub></p>

Rozmawiasz z sesją i trzeba coś wyklikać: ustawienie systemu, formularz, stronę bez API. Sesja robi to sama, w tle, i dostaje z powrotem, co się zmieniło. Drugiego modelu po drodze nie ma, więc nic z rozmowy nie ginie.

W Konfiguracji › Dodatki › Claude Code i Codex wybierz, na ile im pozwalasz, a potem kliknij **Podłącz**. W nowej sesji napisz na przykład: „Ustaw mi Dock po lewej”. [Więcej](docs/przewodniki/inni-agenci.md)

## Hasła zostają u Ciebie

![Agent prosi o zalogowanie, Pirx sprawdza adres i wpisuje hasło ze swojego pęku kluczy, agent widzi tylko „zalogowano”](docs/obrazy/konta.pl.png)

Pirx ma własny, zaszyfrowany pęk kluczy, więc konta agenta nie mieszają się z Twoimi hasłami. Dowolne przeniesiesz jednym kliknięciem do Pęku kluczy Apple. Hasło wpisuje tylko na stronie, do której należy konto. Zanim cokolwiek trafi do modelu, wycina z tekstu to, co jest w sejfie, a zrzut ze stroną pokazującą hasło zatrzymuje. [Jak to działa](docs/przewodniki/konta.md)

![Pirx zakłada konto w sklepie i wpisuje wygenerowane hasło](docs/obrazy/konto.gif)

<p align="center"><sub>„Załóż mi konto w tym sklepie”. Hasło powstaje i zostaje w Pirxie. Normalne tempo, strona testowa.</sub></p>

## Jak działa

![Polecenie, okno jako tekst, plan, kroki, sprawdzenie](docs/obrazy/jak-dziala.pl.png)

Pirx czyta okno jako tekst, a nie jako obraz. Dlatego trafia w konkretny przycisk, a obrazu używa tylko tam, gdzie tekstu nie ma. [Od polecenia do kliknięcia](docs/pojecia/jak-dziala.md)

## Używaj

![Okno Konfiguracji: pole na polecenie, model, głos i zgody](docs/obrazy/konfiguracja.png)

| Chcesz | Zrób |
|---|---|
| napisać polecenie | krótko ⌥ Spacja |
| powiedzieć je | przytrzymaj ⌥ Spację |
| coś dopowiedzieć w trakcie | jeszcze raz ⌥ Spacja |
| zatrzymać | Esc, a w tle Esc dwa razy |

Aplikacja działa po polsku i po angielsku, a polecenia możesz wydawać w dowolnym języku. Język zmienisz w zakładce O Pirxie.

## Zanim zaczniesz

**Polecenie i treść okna trafiają do modelu, który wybierzesz.** Jeśli nic nie ma opuszczać Maca, użyj modelu na tym Macu. Sam Pirx niczego nie zbiera; raz na dobę pyta GitHuba o nową wersję, co możesz wyłączyć.

![Co Pirx robi sam, o co pyta i czego nie dotyka](docs/obrazy/zgody.pl.png)

To zabezpieczenie przed pomyłką, nie piaskownica. [Zgody i granice](docs/pojecia/zgody.md)

## Pomóż

Coś nie działa? [Zgłoś problem](https://github.com/marcinkowskimikolaj/pirx/issues) albo napisz: mikolaj@simplify.com.pl. Chcesz coś zmienić? [CONTRIBUTING.md](CONTRIBUTING.md).

Pirx wyrósł ze [Skyfalla](https://github.com/PycKamil/skyfall) Kamila Pycia, a [model na tym Macu](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai) też jest dziełem Kamila. Wielkie dzięki! Pozostałe pomysły i biblioteki wymienia [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Licencja: [MIT](LICENSE).
