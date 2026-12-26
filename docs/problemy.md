# Problemy i rozwiązania

Od najczęstszych. Komunikat na ekranie jest pogrubiony.

## macOS nie pozwala otworzyć Pirxa

Pirx nie ma płatnego certyfikatu Apple. Spróbuj go otworzyć, potem wejdź w Ustawienia systemowe › Prywatność i ochrona, zjedź na dół i kliknij **Otwórz mimo to**. Przycisk jest tam przez godzinę od próby.

## Pirx nic nie widzi albo nie klika

Wyłącz i włącz Pirxa w Ustawieniach macOS › Prywatność i ochrona › Dostępność. Jeśli budujesz ze źródeł innym podpisem, macOS traktuje go jak nowy program i zgodę trzeba dać jeszcze raz.

## **Claude nie jest zalogowany** albo **Codex nie jest zalogowany**

Otwórz Terminal, wpisz `claude` albo `codex login` i zaloguj się. Potem Konfiguracja › Mózg › Sprawdź.

## **Limit Claude jest wyczerpany**

Limit należy do Twojego abonamentu. Poczekaj na odnowienie albo w zakładce Mózg wybierz inny program.

## **Model na tym Macu nie odpowiada**

Uruchom Ollamę albo LM Studio. Sprawdzisz to poleceniem `curl http://localhost:11434/v1/models`.

## Własny model odpowiada, ale niczego nie klika

Nie obsługuje narzędzi. Wybierz model, który je obsługuje.

## Czyta tekst strony, ale nie widzi przycisków

Przeglądarki oparte na Chromium włączają Dostępność dopiero, gdy ktoś o nią zapyta. Pirx robi to sam, ale pierwszy odczyt może być niepełny. Powtórz polecenie.

## Nie wpisuje w tle

Część aplikacji przyjmuje klawisze tylko na wierzchu. Pirx powie, że tekst nie doszedł. Wydaj polecenie bez „w tle".

## Zrobił krok, ale zgłasza, że nic się nie zmieniło

Aplikacja nie powiedziała o zmianie. Spójrz na okno i dopisz w polu, co widzisz.

## Podgląd tego, co się dzieje

Uruchom Pirxa z Terminala, żeby zobaczyć czas każdego kroku. Najpierw zamknij działającą kopię.

```sh
PIRX_TRACE=1 /Applications/Pirx.app/Contents/MacOS/Pirx --zdarzenia
```

Zapis zawiera treść okien. Przeczytaj go, zanim komuś wyślesz.
