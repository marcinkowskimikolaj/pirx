# Spis poleceń i plików

[In English](en/reference.md)

<!-- Plik tworzy scripts/spis.py. Nie zmieniaj go ręcznie. -->

## Skróty

| Skrót | Co robi |
|---|---|
| ⌥ Spacja krótko | otwiera pole; w trakcie pracy: dopowiedzenie |
| ⌥ Spacja przytrzymana | słucha, dopóki trzymasz |
| ⇧⌥ Spacja | pyta o obrysowany fragment ekranu |
| Esc | zatrzymuje pracę albo zamyka odpowiedź |
| Esc dwa razy w ciągu sekundy | zatrzymuje pracę w tle |

Zamiast ⌥ Spacji możesz wybrać ⌃ Spację albo ⇧⌘ Spację: Konfiguracja › Start.

## Polecenia od ręki

Te działają od razu, bez pytania modelu. Wielkość liter i polskie znaki nie mają znaczenia; „proszę" i „teraz" można dodać.

| Powiedz albo wpisz | Co robi |
|---|---|
| zamknij kartę, zamknij zakładkę | zamyka kartę |
| nowa karta, otwórz nową kartę, nowa zakładka, otwórz nową zakładkę | otwiera kartę |
| zamknij okno | zamyka okno |
| nowe okno, otwórz nowe okno | otwiera okno |
| odśwież, odśwież stronę, przeładuj, przeładuj stronę | odświeża stronę |
| wstecz, wróć, cofnij stronę, poprzednia strona | wraca |
| dalej, do przodu, następna strona | idzie dalej |
| przewiń, przewiń w dół, przewiń niżej, w dół, niżej | przewija w dół |
| przewiń w górę, przewiń wyżej, w górę, wyżej | przewija w górę |
| przewiń trochę, przewiń trochę w dół, trochę w dół, trochę niżej | przewija trochę w dół |
| przewiń trochę w górę, trochę w górę, trochę wyżej | przewija trochę w górę |
| strona w dół, przewiń o stronę, przewiń stronę, przewiń stronę w dół, przewiń o stronę w dół, następny ekran | przewija o ekran w dół |
| strona w górę, przewiń stronę w górę, przewiń o stronę w górę | przewija o ekran w górę |
| jeszcze, jeszcze raz, jeszcze trochę, dalej w dół, więcej, przewijaj dalej | powtarza ostatni krok |
| następna karta, następna zakładka, kolejna karta, przejdź do następnej karty | następna karta |
| poprzednia karta, poprzednia zakładka, przejdź do poprzedniej karty | poprzednia karta |
| powiększ, przybliż, większe | powiększa |
| pomniejsz, oddal, mniejsze | pomniejsza |
| normalny rozmiar, rozmiar rzeczywisty | zwykły rozmiar |
| cofnij | cofa |
| ponów | ponawia |
| kopiuj, skopiuj | kopiuje |
| wklej | wkleja |
| wytnij | wycina |
| zaznacz wszystko | zaznacza wszystko |
| zapisz | zapisuje |
| drukuj, wydrukuj | drukuje |
| otwórz, uruchom albo odpal i nazwa aplikacji | otwiera ją |
| naciśnij i klawisze, np. „naciśnij cmd+t", „naciśnij strzałkę w dół" | naciska je |
| wpisz „tekst w cudzysłowie" | wpisuje go tam, gdzie jest kursor |

Dźwięk, okna, zrzut ekranu i notatki o Tobie: [Codzienne drobiazgi](przewodniki/codzienne-drobiazgi.md).

## Polecenia o poleceniach

| Powiedz albo wpisz | Co robi |
|---|---|
| osobno: *polecenie* | drugie zadanie obok bieżącego |
| zapisz to jako *nazwa* | nadaje nazwę poprzedniemu poleceniu |
| patrz, jak to robię | zapamiętuje to, co pokażesz, i powtarza |
| najpierw pokaż: *polecenie* | podaje plan i czeka na „tak” |
| pokaż numery | numeruje przyciski okna; potem wystarczy numer |
| gdy w *folder* pojawi się nowy PDF, *polecenie* | robi to przy każdym nowym pliku |
| codziennie o 8 *polecenie*, w dni robocze o 8:30 *polecenie*, w każdy poniedziałek o 9 *polecenie* | rusza samo o tej porze |
| co godzinę *polecenie*, co 30 minut *polecenie* | powtarza się, najczęściej co 15 minut |
| *nazwa* i to, co ma być w luce, np. „Faktura Nowak" | wykonuje zapisane polecenie z luką |
| za 10 minut *polecenie*, o 17:30 *polecenie*, jutro o 9 *polecenie* | rusza raz |
| przestań pilnować | kończy pilnowanie |

Po angielsku: separately: *polecenie*, save this as *nazwa*, every day at 8 *polecenie*, in 10 minutes *polecenie*, stop watching.

## Pliki

Wszystko w `~/Library/Application Support/Pirx/`:

| Plik | Co zawiera |
|---|---|
| `action-log.jsonl` | dziennik kroków |
| `przepisy.json` | zapamiętane drogi zapisanych poleceń |
| `mapy.json` | mapy poznanych miejsc |
| `wskazowki.json` | Twoje zasady dla miejsc i wskazówki, które Pirx zapisał po zadaniach |
| `sejf.pirx` | konta, hasła i klucz własnego modelu, zaszyfrowane |
| `glos.json` | programy do dyktowania dodane w zakładce Głos |
| `custom-words.txt` | słowa, które dyktowanie słyszy źle |
| `mowa/` | modele mowy |
| `models/` | model Pirxa, gdy go pobierzesz |

Ustawienia: `defaults read pl.simplify.pirx`. Klucz własnego modelu i konta: zaszyfrowany plik `sejf.pirx`, a klucz do niego w Pęku kluczy, pozycja `pl.simplify.pirx.sejf`. Jak usunąć wszystko: [Aktualizacja i odinstalowanie](przewodniki/odinstalowanie.md).
