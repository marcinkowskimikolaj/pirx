<p align="center"><img src="assets/ikona/pirx.png" width="104" alt="Ikona Pirxa"></p>
<h1 align="center">Pirx</h1>
<p align="center"><strong>AI, które samo klika na Twoim Macu.<br>Podepnij je do Claude Code albo Codexa, a będzie klikać prosto z Twojej rozmowy.</strong></p>
<p align="center"><a href="https://github.com/marcinkowskimikolaj/pirx/releases/latest"><b>Pobierz</b></a> · <a href="docs/start.md">Pierwsze pięć minut</a> · <a href="docs/mcp.md">Podepnij do swojego AI</a> · <a href="docs/README.md">Dokumentacja</a> · <a href="CHANGELOG.md">Co nowego</a> · <a href="README.md">In English</a></p>
<p align="center">
  <a href="docs/mcp.md"><img alt="MCP server built in" src="https://img.shields.io/badge/MCP%20server-built%20in-B5532A"></a>
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-1D1D1F">
  <img alt="Apple silicon" src="https://img.shields.io/badge/Apple%20silicon-required-1D1D1F">
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-1D1D1F"></a>
  <a href="https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx"><img alt="Pirx on Glama" src="https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx/badges/score.svg"></a>
  <a href="https://mcpservers.org/servers/marcinkowskimikolaj/pirx"><img alt="Pirx na mcpservers.org" src="https://mcpservers.org/badge.svg"></a>
</p>

> **macOS pisze, że nie może otworzyć "Pirx"?** Tak ma być: Pirx nie jest jeszcze notaryzowany przez Apple (brak płatnego certyfikatu dewelopera). Kliknij **Gotowe**, wejdź w **Ustawienia systemowe › Prywatność i ochrona**, zjedź na dół i kliknij **Otwórz mimo to**. Robisz to raz. Wolisz Terminal: `xattr -dr com.apple.quarantine /Applications/Pirx.app`

![Pirx pracuje w oknach pod spodem, a Ty piszesz w swoim](docs/obrazy/banner.pl.png)

Napisz albo powiedz, co ma się stać. Pirx przeczyta okno, ułoży kroki i zrobi to w aplikacjach, których używasz: kliknie, wpisze, przełączy, sprawdzi skutek. Ty w tym czasie robisz swoje. Darmowe, otwarte i z modelem, który wybierzesz Ty.

![Ktoś pisze notatkę, a Pirx w oknie pod spodem wypisuje go z pięciu newsletterów](docs/obrazy/praca-w-tle.gif)

<p align="center"><sub>„Wypisz mnie ze wszystkich newsletterów w tej skrzynce”. Nagranie w normalnym tempie, na stronie testowej.</sub></p>

## Prosto z rozmowy z Claude Code i Codexem

![Rozmawiasz z Claude lub Codexem, AI prosi Pirxa, Pirx klika w tle, AI widzi wynik i rozmawia dalej](docs/obrazy/mcp.pl.png)

Rozmawiasz ze swoim AI jak zwykle. Gdy trzeba coś zrobić na Macu, nie dostajesz listy kroków do wyklikania. AI klika za Ciebie przez Pirxa, w tle: zmienia ustawienie, wypełnia formularz, sprawdza stronę. Od razu widzi, co się zmieniło. Pirx ma w sobie serwer MCP, czyli wtyczkę, którą rozumie Twoje AI. Podpinasz ją raz i od tej chwili wystarczy pisać.

![Claude Code przełącza Maca na ciemny wygląd w Ustawieniach systemowych](docs/obrazy/claude-code.gif)

<p align="center"><sub>Nagranie przyspieszone 1,5 raza.</sub></p>

Tak wygląda praca w terminalu. Piszesz zwykłe zdania, a AI samo wywołuje Pirxa:

```text
> Policz w Kalkulatorze na moim Macu 17 procent z 340
  pirx: open Kalkulator, steps, done
  Kalkulator pokazuje 57,8.

> A teraz dodaj tam do tego 100
  pirx: steps, look, steps, done
  Po dodaniu 100 Kalkulator pokazuje 157,8.
```

**[Zainstaluj Pirxa](#zainstaluj), a potem wklej to do Claude Code albo Codexa. Podłączy się samo:**

```text
Podłącz się do Pirxa, programu, który klika na moim Macu.
Instrukcja dla Ciebie: https://github.com/marcinkowskimikolaj/pirx/blob/main/docs/dla-ai.md
Przeczytaj ją, zrób wszystko, co trzeba, sprawdź połączenie i powiedz mi, co dalej.
```

Masz już otwartego Pirxa? Zrób to przyciskiem:

1. W Pirxie otwórz **Konfiguracja › Dodatki › Claude Code i Codex** i kliknij **Skopiuj dla AI**.
2. Wklej to do Claude Code albo Codexa. AI przeczyta instrukcję, podłączy się i sprawdzi połączenie.
3. Zacznij nową sesję i poproś: „Ustaw mi Dock po lewej”.

Przy pierwszej prośbie Twojego AI Pirx zapyta, czy może ono pracować na Twoim Macu. Kliknij **Pozwól**. W wierszu **Na ile im pozwalasz** zmienisz to w każdej chwili.

Wolisz jedno kliknięcie? Naciśnij **Połącz** przy Claude Code, Codexie albo aplikacji Claude na Maca. Wolisz terminal? Pierwsze polecenie jest dla Claude Code, drugie dla Codexa:

```sh
claude mcp add --scope user pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
codex mcp add pirx -- /Applications/Pirx.app/Contents/MacOS/Pirx --mcp
```

O co możesz poprosić w trakcie rozmowy:

- „Ustaw mi Dock po lewej i wyłącz animację otwierania aplikacji”.
- „Otwórz stronę, którą właśnie poprawiamy, wypełnij formularz i powiedz, co nie działa”.
- „Wpisz zadania z tej rozmowy do Przypomnień”.
- „Znajdź w Mailu numer zamówienia i wstaw go do arkusza w Numbers”.
- „Zaloguj się do panelu hostingu i sprawdź, kiedy wygasa domena”.

### Co dostaje Twoje AI

![Claude Code, Codex, aplikacja Claude i inne klienty MCP łączą się z Pirxem, a Pirx pracuje w przeglądarce, Ustawieniach, programach Apple i reszcie aplikacji](docs/obrazy/mcp-mapa.pl.png)

| | |
|---|---|
| **Okna** | `look` `open` `wait` `screenshot` |
| **Klikanie i pisanie** | `steps` `click` `type` `set` `press` `select` `move` `scroll` `draw` `script` |
| **Konta bez pokazywania haseł** | `accounts` `sign_in` `new_account` `confirm` `mail` |
| **Pomoc** | `files` `choose_file` `saved` `show` `hand_over` `done` |

To 25 narzędzi. Serwer jest lokalny: bez klucza, bez konta i bez portu w sieci. [Opis narzędzi i inne klienty MCP](docs/mcp.md) · [Więcej przykładów, tryby i zgody](docs/przewodniki/inni-agenci.md) · [Pirx w Glamie, katalogu MCP](https://glama.ai/mcp/servers/marcinkowskimikolaj/pirx)

## Zainstaluj

Wklej to do Terminala:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

Komenda pobiera najnowsze wydanie, sprawdza sumę kontrolną i podpis, wkłada Pirxa do folderu Aplikacje i go otwiera. macOS go wtedy nie zatrzymuje. Nie trzeba też podawać hasła. Możesz najpierw [przeczytać skrypt](install.sh).

Dalej prowadzi pierwsze uruchomienie: dostęp do Maca, model, głos, zgody i pierwsze zadanie. Na początku Pirx prosi macOS tylko o jedną zgodę, **Dostępność**.

**Bez Terminala:**

1. [Pobierz plik DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest), otwórz go i przeciągnij Pirxa na folder Aplikacje.
2. Otwórz Pirxa. macOS zatrzyma go, bo Pirx nie ma płatnego certyfikatu Apple. Wejdź w **Ustawienia systemowe › Prywatność i ochrona**, zjedź na dół i kliknij **Otwórz mimo to**. Robisz to raz.

Potrzebujesz Maca z Apple silicon i macOS 15 albo nowszego. Wolisz zbudować sam? [Budowanie i testy](docs/rozwoj/budowanie.md). Aktualizacja i usuwanie: [Aktualizacja i odinstalowanie](docs/przewodniki/odinstalowanie.md).

## Ty wybierasz mózg

![Claude, GPT przez Codex, własny model albo model Pirxa na tym Macu](docs/obrazy/modele.pl.png)

| Model | Czego potrzebujesz | Koszt |
|---|---|---|
| Claude | [Claude Code](https://code.claude.com/docs/en/setup), zalogowany | Twój abonament |
| GPT | [Codex](https://developers.openai.com/codex/cli), zalogowany | Twój abonament |
| Model Pirxa na tym Macu | macOS 27 i ok. 5 GB wolnego miejsca | 0 zł, nic nie wychodzi z Maca |
| Własny model | adres API zgodnego z OpenAI, także [Ollama](https://ollama.com/download) i LM Studio | według dostawcy |

Własny model musi umieć używać narzędzi. Model Pirxa jest do prostych zadań w jednym oknie. [Który do czego i jak podłączyć własny](docs/przewodniki/wlasny-model.md)

## Co potrafi

Tu są najważniejsze rzeczy. [Wszystkie funkcje](docs/funkcje.md)

| | |
|---|---|
| **Zrobi to za Ciebie** | „Wypełnij formularz moimi danymi”, „zarchiwizuj oferty z tej skrzynki” |
| **Pracuje w tle** | Ty piszesz albo oglądasz film, on klika pod spodem. [Jak](docs/przewodniki/praca-w-tle.md) |
| **Rysuje** | „Narysuj domek w Excalidraw”. Prowadzi kreski w oknie pod spodem, gdy Ty robisz coś innego |
| **Załącza i zapisuje pliki** | „Załącz do maila umowę najmu”, „zapisz to w Dokumentach”. Też w tle. [Jak](docs/przewodniki/codzienne-drobiazgi.md#pliki) |
| **Loguje się i zakłada konta** | Hasło wpisuje z własnego pęku kluczy, a model go nie widzi. [Jak](docs/przewodniki/konta.md) |
| **Słucha i mówi** | Przepisuje mowę na Macu, bez internetu. [Jak](docs/przewodniki/glos.md) |
| **Uczy się od Ciebie** | „Patrz, jak to robię”: pokazujesz raz, a potem mówisz „Faktura Nowak”. [Jak](docs/przewodniki/zapisane-polecenia.md#pokaż-pirxowi-jak-to-robisz) |
| **Zapamięta drogę** | Zapisane polecenie za drugim razem idzie bez modelu, także dla następnego klienta albo pliku: „Faktura Nowak”. [Jak](docs/przewodniki/zapisane-polecenia.md) |
| **Ruszy o stałej porze** | „W każdy poniedziałek o 9 streść pocztę”, „co godzinę sprawdź, czy jest odpowiedź”. [Jak](docs/przewodniki/zapisane-polecenia.md#ustaw-porę) |
| **Ruszy przy nowym pliku** | „Gdy w Pobranych pojawi się nowy PDF, dodaj go w portalu”. [Jak](docs/przewodniki/zapisane-polecenia.md#uruchamiaj-przy-nowym-pliku) |
| **Klika po numerach** | „Pokaż numery”, a potem „siedem”. Bez myszy i bez modelu. [Jak](docs/przewodniki/codzienne-drobiazgi.md#klikaj-po-numerach) |
| **Pokaże, ile to kosztowało** | Przy każdym zadaniu: ile zużyło limitu, co wyszło z Maca i do kogo. [Jak](docs/pojecia/zgody.md#co-opuszcza-maca) |
| **Robi kilka rzeczy naraz** | „Osobno: znajdź hotel” rusza obok tego, co już robi. [Jak](docs/przewodniki/kilka-zadan.md) |
| **Pokaże, gdzie kliknąć** | Zaznacza jedno miejsce, czeka na Ciebie i pokazuje następne. [Jak](docs/przewodniki/prowadzenie.md) |
| **Odpowie na pytanie o fragment** | Obrysuj wykres albo skan i zapytaj. [Jak](docs/przewodniki/fragment-ekranu.md) |
| **Trzyma się Twoich zasad** | W każdej aplikacji i na każdej stronie może robić coś po Twojemu. [Jak](docs/przewodniki/miejsca.md) |
| **Pilnuje** | „Daj znać, gdy pobieranie się skończy”. [Jak](docs/przewodniki/pilnowanie.md) |
| **Korzysta z Twoich usług** | Gmail, Notion i inne, które masz podłączone w Claude. [Jak](docs/przewodniki/dodatki.md) |

![Raz pokazujesz fakturę dla klienta, potem Pirx powtarza ją dla następnych bez pytania modelu](docs/obrazy/powtorz.pl.png)

![Pirx rozkłada dziewięć plików w Finderze do trzech folderów](docs/obrazy/finder.gif)

<p align="center"><sub>„Posprzątaj ten folder: zdjęcia do folderu Zdjęcia, PDF-y do Dokumenty, teksty do Notatki”. Normalne tempo.</sub></p>

## Hasła zostają u Ciebie

![Agent prosi o zalogowanie, Pirx sprawdza adres i wpisuje hasło ze swojego pęku kluczy, agent widzi tylko „zalogowano”](docs/obrazy/konta.pl.png)

Pirx ma własny, zaszyfrowany pęk kluczy, więc konta agenta nie mieszają się z Twoimi hasłami. Dowolne możesz przenieść do Pęku kluczy Apple. Hasło wpisuje tylko na stronie, do której należy konto. Zanim cokolwiek trafi do modelu, wycina z tekstu to, co jest w sejfie, a zrzut ze stroną pokazującą hasło zatrzymuje. [Jak to działa](docs/przewodniki/konta.md)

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
| zapytać o fragment ekranu | ⇧⌥ Spacja |
| zatrzymać | Esc, a w tle Esc dwa razy |
| otworzyć Konfigurację | ikona Pirxa na pasku menu › Konfiguracja… |

Aplikacja działa po polsku i po angielsku, a polecenia możesz wydawać w dowolnym języku. Język zmienisz w zakładce **O Pirxie**.

## Zanim zaczniesz

**Polecenie i treść okna trafiają do modelu, który wybierzesz.** Jeśli nic nie ma opuszczać Maca, użyj modelu na tym Macu. Sam Pirx niczego nie zbiera; raz na dobę pyta GitHuba o nową wersję, co możesz wyłączyć.

![Co Pirx robi sam, o co pyta i czego nie dotyka](docs/obrazy/zgody.pl.png)

To zabezpieczenie przed pomyłką, nie piaskownica. [Zgody i granice](docs/pojecia/zgody.md)

## Pomóż

Coś nie działa? [Zgłoś problem](https://github.com/marcinkowskimikolaj/pirx/issues) albo napisz: mikolaj@simplify.com.pl. Chcesz coś zmienić? [CONTRIBUTING.md](CONTRIBUTING.md).

Pirx wyrósł ze [Skyfalla](https://github.com/PycKamil/skyfall) Kamila Pycia, a [model na tym Macu](https://huggingface.co/KamilPyc/gemma-4-E2B-skyfall-coreai) też jest dziełem Kamila. Wielkie dzięki! Pozostałe pomysły i biblioteki wymienia [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Licencja: [MIT](LICENSE).
