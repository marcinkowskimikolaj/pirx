# Głos

[In English](../en/voice.md)

## Mów zamiast pisać

1. Konfiguracja › **Głos** › Modele na tym Macu. Kliknij przycisk z rozmiarem, żeby pobrać model.

   | Model | Rozmiar | Kiedy |
   |---|---|---|
   | Parakeet v3 | 470 MB | na co dzień, najszybszy, 25 języków |
   | Whisper large-v3 turbo | 600 MB | gdy liczy się dokładność po polsku |
   | Whisper small | 216 MB | gdy brakuje miejsca; częściej się myli |

2. Poczekaj, aż przy modelu pojawi się **Używany**. W karcie **Próba** kliknij **Mów**, powiedz zdanie i kliknij **Gotowe**. Zobaczysz, co usłyszał. macOS zapyta przy tym o mikrofon.
3. W dowolnej aplikacji przytrzymaj **⌥ Spację** i mów.
4. Puść. Pirx zapisze zdanie i od razu zacznie.

Wolisz najpierw przeczytać tekst? Wyłącz **Zaczyna od razu** i zatwierdzaj Enterem.

Mowa jest przepisywana na tym Macu i go nie opuszcza. Mikrofon w polu Pirxa robi to samo co przytrzymanie skrótu.

## Słowa, które słyszy źle

Nazwiska i nazwy firm dyktowanie często przekręca. W **Głos › Źle słyszane słowa** wpisz po jednym w wierszu, co słychać i co ma być, na przykład `klod = Claude`. Pirx podmieni to w każdym poleceniu.

## Program do dyktowania

Zamiast modelu możesz użyć programu, który już masz. Jest w części **Programy**, a mowę przepisuje wtedy on.

- **Wispr Flow** włącza się razem z polem Pirxa.
- **Aplikacja Claude**: otwórz pole Pirxa, przytrzymaj prawy ⌘ i mów.
- **Inny** dodasz przyciskiem **Dodaj**. Musi wpisywać tekst tam, gdzie jest kursor.

**Bez głosu › Użyj** wyłącza mówienie.

## Słuchaj odpowiedzi

Włącz **Głos › Czyta odpowiedzi na głos**. Pirx używa głosu z macOS, bez internetu.

Domyślny polski głos (Zosia) brzmi sztucznie. Lepszy pobierzesz w Ustawieniach macOS › Dostępność › Treść mówiona. Pirx sam wybierze najlepszy zainstalowany.

Gdy włączysz też **Słucha po swoim pytaniu**, Pirx po przeczytaniu pytania sam otworzy mikrofon i skończy słuchać, gdy zamilkniesz. Działa z modelem mowy na tym Macu, nie z programem do dyktowania.

Czytanie przerywa: nowe polecenie, naciśnięcie skrótu i Esc.
