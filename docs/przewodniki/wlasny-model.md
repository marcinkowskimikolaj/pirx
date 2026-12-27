# Wybór modelu

[In English](../en/own-model.md)

Pirx klika, a myśli model. Wybierasz go w Konfiguracji › **Mózg** przyciskiem **Użyj**. Pirx od razu zadaje mu próbne pytanie. **Sprawdź** powtarza próbę, a wynik stoi przy nazwie.

| Model | Do czego |
|---|---|
| **Claude**, **Codex** | wszystko, co jest w tej dokumentacji |
| **Własny model** | to samo, bez szukania w internecie i dodatków; wynik zależy od modelu |
| **Model Pirxa** | proste polecenia w oknie na wierzchu |

## Claude i Codex

Używają Twojego logowania i limitu. Gdy programu nie ma na Macu, **Zainstaluj** otwiera jego instrukcję. Potem zaloguj się w Terminalu poleceniem `claude` albo `codex login`.

Pod listą wybierasz wersję modelu i to, czy **Szuka w internecie**, gdy odpowiedzi nie ma na ekranie. Codex ma też **Szybką kolejkę**: odpowiada szybciej i zużywa więcej limitu.

## Model Pirxa

Działa na tym Macu, bez konta, bez klucza i bez innego programu. Wymaga macOS 27 i ok. 5 GB wolnego miejsca na czas pobierania. Sam model zajmuje 3,2 GB.

1. Konfiguracja › **Mózg** › Model Pirxa › **3,2 GB**.
2. Poczekaj na pobranie. **Przerwij** zatrzymuje je, a następne kliknięcie rusza od tego samego miejsca.
3. Pirx sprawdza plik i od razu zaczyna używać modelu. Pierwsze wczytanie trwa dłużej, na Macu M1 z 8 GB pamięci nawet kilka minut.

To Gemma 4 E2B dostrojona do sterowania komputerem. Zrobił ją Kamil Pyć w projekcie [Skyfall](https://github.com/PycKamil/skyfall) i udostępnił na licencji Apache 2.0. Wielkie dzięki!

Nadaje się do klikania, wpisywania, szukania, przewijania i pytań o to, co widać. Polecenie i treść okna nie opuszczają tego Maca.

Te funkcje potrzebują Claude, Codexa albo własnego modelu: praca w tle, kilka zadań naraz, konta i hasła, pilnowanie, prowadzenie krok po kroku, pytanie o fragment ekranu, mapy i zasady miejsc, polecenia **Od ręki**, notatka **O Tobie**.

Gdy używasz innego modelu, kosz przy Modelu Pirxa usuwa go z dysku.

## Własny model

Pirx może pytać dowolny model pod adresem zgodnym z API OpenAI (`/chat/completions`).

**Wymagania:** model musi umieć używać narzędzi (*tool calling*). Bez tego odpowie, ale niczego nie kliknie.

### Ollama na tym Macu

1. Zainstaluj [Ollamę](https://ollama.com/download) i pobierz model z obsługą narzędzi, na przykład `ollama pull qwen3:14b`.
2. Konfiguracja › **Mózg** › Własny model › **Ustaw**.
3. Wybierz **Ollama**. Pirx sam znajdzie pobrane modele.
4. Kliknij **Wybierz** i wskaż model. Klucz zostaw pusty.
5. Kliknij **Sprawdź** na liście u góry.

![Karta „Własny model”: adres, nazwa i klucz](../obrazy/wlasny-model.png)

Pod adresem zobaczysz: „Treść okna nie opuszcza tego Maca”.

Pirx prosi Ollamę o pamięć na 16 tys. tokenów, czyli kawałków tekstu. Domyślna bywa za krótka na narzędzia i treść okna, a wtedy model gubi początek polecenia. Niczego nie musisz ustawiać.

W LM Studio wybierz **LM Studio** zamiast **Ollama**. Długość kontekstu ustawiasz tam przy wczytywaniu modelu: wybierz co najmniej 16 tys.

### Dostawca z kluczem

1. Wybierz **OpenRouter** albo **Inny** i wpisz adres.
2. Wklej klucz i kliknij **Zapisz**. Klucz trafia do zaszyfrowanego pęku kluczy Pirxa, nie do ustawień.
3. Kliknij **Pobierz listę**, potem **Wybierz** i wskaż model. Możesz też wpisać jego nazwę.
4. Kliknij **Sprawdź** na liście u góry.

Pod adresem widzisz, dokąd trafia treść okna. Za pytania płacisz dostawcy. Jedno polecenie to zwykle kilka pytań, każde z treścią okna.

### Ograniczenia

- Adres musi zaczynać się od `https://`, chyba że wskazuje na ten Mac. Przekierowania są odrzucane, żeby klucz nie trafił gdzie indziej.
- Nie działa szukanie w internecie ani dodatki.
- Model bez obsługi obrazów pracuje na samym tekście okna.
