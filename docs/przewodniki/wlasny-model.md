# Własny model

Zamiast Claude albo Codexa Pirx może pytać dowolny model pod adresem zgodnym z API OpenAI (`/chat/completions`).

**Wymagania:** model musi umieć używać narzędzi (*tool calling*). Bez tego odpowie, ale niczego nie kliknie.

## Model na tym Macu (Ollama)

1. Zainstaluj [Ollamę](https://ollama.com/download) i pobierz model z obsługą narzędzi, na przykład `ollama pull qwen3:14b`.
2. Konfiguracja › **Mózg** › Własny model › **Ustaw**.
3. Wybierz **Ollama**. Pirx sam znajdzie pobrane modele.
4. Kliknij **Wybierz** i wskaż model. Klucz zostaw pusty.
5. Kliknij **Sprawdź**.

![Karta „Własny model”: adres, nazwa i klucz](../obrazy/wlasny-model.png)

Pod adresem zobaczysz: „Treść okna nie opuszcza tego Maca".

## Dostawca z kluczem

1. Wybierz **OpenRouter** albo **Inny** i wpisz adres. **Pobierz listę** pokaże dostępne modele.
2. Wklej klucz i kliknij **Zapisz**. Klucz trafia do zaszyfrowanego pęku kluczy Pirxa, nie do ustawień.
3. Kliknij **Sprawdź**.

Za takie pytania płacisz dostawcy. Jedno polecenie to zwykle kilka pytań, każde z treścią okna.

## Ograniczenia

- Adres musi zaczynać się od `https://`, chyba że wskazuje na ten Mac. Przekierowania są odrzucane, żeby klucz nie trafił gdzie indziej.
- Nie działa szukanie w internecie ani dodatki.
- Model bez obsługi obrazów pracuje na samym tekście okna.

> **Stan:** sprawdzone testami na udawanym serwerze. Z żywą Ollamą i dostawcami jeszcze nie.
