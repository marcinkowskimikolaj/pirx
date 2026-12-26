# Model na tym Macu i własny model

[In English](../en/own-model.md)

## Model Pirxa

Bez konta, bez klucza i bez innego programu. Wymaga macOS 27 i ok. 5 GB na dysku.

1. Konfiguracja › **Mózg** › Model Pirxa › **3,2 GB**.
2. Gdy się pobierze, zaczyna być używany. Za pierwszym razem wczytuje się dłużej.

To Gemma 4 E2B dostrojona do sterowania komputerem. Zrobił ją Kamil Pyć w projekcie [Skyfall](https://github.com/PycKamil/skyfall) i udostępnił na licencji Apache 2.0. Wielkie dzięki!

Nadaje się do prostych poleceń: kliknij, wpisz, zaznacz, przewiń, znajdź. Dłuższe zadania w kilku aplikacjach lepiej zostawić Claude albo Codexowi. Polecenie i treść okna nie opuszczają tego Maca.

## Własny model

Pirx może też pytać dowolny model pod adresem zgodnym z API OpenAI (`/chat/completions`).

**Wymagania:** model musi umieć używać narzędzi (*tool calling*). Bez tego odpowie, ale niczego nie kliknie.

### Ollama na tym Macu

1. Zainstaluj [Ollamę](https://ollama.com/download) i pobierz model z obsługą narzędzi, na przykład `ollama pull qwen3:14b`.
2. Konfiguracja › **Mózg** › Własny model › **Ustaw**.
3. Wybierz **Ollama**. Pirx sam znajdzie pobrane modele.
4. Kliknij **Wybierz** i wskaż model. Klucz zostaw pusty.
5. Kliknij **Sprawdź**.

![Karta „Własny model”: adres, nazwa i klucz](../obrazy/wlasny-model.png)

Pod adresem zobaczysz: „Treść okna nie opuszcza tego Maca”.

Z Ollamą na tym Macu Pirx rozmawia jej własnym językiem i prosi o pamięć na 16 tys. tokenów. Domyślna bywa za krótka na narzędzia i treść okna, a wtedy model gubi początek polecenia. Niczego nie musisz ustawiać. W LM Studio długość kontekstu ustawiasz przy wczytywaniu modelu: wybierz co najmniej 16 tys.

### Dostawca z kluczem

1. Wybierz **OpenRouter** albo **Inny** i wpisz adres. **Pobierz listę** pokaże dostępne modele.
2. Wklej klucz i kliknij **Zapisz**. Klucz trafia do zaszyfrowanego pęku kluczy Pirxa, nie do ustawień.
3. Kliknij **Sprawdź**.

Za takie pytania płacisz dostawcy. Jedno polecenie to zwykle kilka pytań, każde z treścią okna.

## Ograniczenia

- Adres musi zaczynać się od `https://`, chyba że wskazuje na ten Mac. Przekierowania są odrzucane, żeby klucz nie trafił gdzie indziej.
- Nie działa szukanie w internecie ani dodatki.
- Model bez obsługi obrazów pracuje na samym tekście okna.
