# Problemy i rozwiązania

[In English](en/troubleshooting.md)

Od najczęstszych. Komunikat na ekranie jest pogrubiony.

## macOS nie pozwala otworzyć Pirxa

Pirx nie ma płatnego certyfikatu Apple. Spróbuj go otworzyć, potem wejdź w Ustawienia systemowe › Prywatność i ochrona, zjedź na dół i kliknij **Otwórz mimo to**. Przycisk jest tam przez godzinę od próby.

## Pirx nic nie widzi albo nie klika

Wyłącz i włącz Pirxa w Ustawieniach macOS › Prywatność i ochrona › Dostępność. Jeśli budujesz ze źródeł innym podpisem, macOS traktuje go jak nowy program i zgodę trzeba dać jeszcze raz.

## Nie działa zrzut ani pytanie o fragment ekranu

Pirx musi mieć zgodę na obraz ekranu. Przeciągnij jego ikonę na listę „Nagrywanie ekranu”, a potem uruchom go ponownie. [Krok po kroku](przewodniki/fragment-ekranu.md#zgoda-na-obraz-ekranu)

## Claude Code albo Codex nie widzi Pirxa

Zacznij nową sesję, a aplikację Claude otwórz od nowa. Jeśli AI odpowiada, że agenci są wyłączeni, w Konfiguracji › Dodatki › Claude Code i Codex zmień **Na ile im pozwalasz**. [Więcej](przewodniki/inni-agenci.md#gdy-coś-nie-działa)

## Skrót nie otwiera Pirxa

Inna aplikacja mogła go zająć. Kliknij ikonę Pirxa na pasku menu, wybierz **Konfiguracja…** i w zakładce Start, w części Skróty, wybierz inny.

## **Pirx nie może słuchać**

Włącz Pirxa w Ustawieniach macOS › Prywatność i ochrona › Mikrofon.

## **Claude nie jest zalogowany** albo **Codex nie jest zalogowany**

Otwórz Terminal, wpisz `claude` albo `codex login` i zaloguj się. Potem Konfiguracja › Mózg › Sprawdź.

## **Limit Claude jest wyczerpany** albo **Limit Codexa jest wyczerpany**

Limit należy do Twojego abonamentu. Gdy masz też inny model, Pirx proponuje: **Dokończ**. Drugi model dostaje wtedy polecenie, listę zrobionych kroków i treść okna, tylko do tego zadania. Pirx sam nigdy go nie przełącza. Możesz też poczekać na odnowienie albo wybrać inny model w zakładce Mózg.

## **Model na tym Macu nie odpowiada**

Uruchom Ollamę albo LM Studio. Ollamę sprawdzisz poleceniem `curl http://localhost:11434/v1/models`.

## **Potrzeba ok. 5 GB wolnego miejsca na dysku**

Tyle trzeba na pobranie modelu Pirxa. Zwolnij miejsce i kliknij **3,2 GB** jeszcze raz.

## Model Pirxa nie radzi sobie z zadaniem

Jest do prostych poleceń w oknie na wierzchu. [Czego nie robi](przewodniki/wlasny-model.md#model-pirxa)

## Własny model odpowiada, ale niczego nie klika

Nie obsługuje narzędzi. Wybierz model, który je obsługuje.

## Czyta tekst strony, ale nie widzi przycisków

Przeglądarki oparte na Chromium włączają Dostępność dopiero, gdy ktoś o nią zapyta. Pirx robi to sam, ale pierwszy odczyt może być niepełny. Powtórz polecenie.

## Nie wpisuje w tle

Część aplikacji przyjmuje klawisze tylko na wierzchu. Pirx powie, że tekst nie doszedł. Wydaj polecenie bez „w tle”.

## Zrobił krok, ale zgłasza, że nic się nie zmieniło

Aplikacja nie powiedziała o zmianie. Spójrz na okno i dopisz w polu, co widzisz.

## Podgląd tego, co się dzieje

Uruchom Pirxa z Terminala, żeby zobaczyć czas każdego kroku. Najpierw zamknij działającą kopię.

```sh
PIRX_TRACE=1 /Applications/Pirx.app/Contents/MacOS/Pirx --zdarzenia
```

Zapis zawiera treść okien. Przeczytaj go, zanim komuś wyślesz.
