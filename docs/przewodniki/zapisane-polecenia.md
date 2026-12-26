# Zapisane polecenia

[In English](../en/saved-requests.md)

Polecenie, które powtarzasz, może mieć krótką nazwę, stałą porę i działać bez pytania modelu. Wszystkie są w Konfiguracji › **Polecenia**. Na początek masz tam trzy: **Streść**, **Odpisz** i **Dzisiaj**.

## Zapisz

- **Po udanym zadaniu** powiedz albo wpisz: `zapisz to jako Raport`. Jeśli taka nazwa już jest, nowe polecenie ją zastąpi.
- **Od zera:** Konfiguracja › **Polecenia** › **Dodaj**. Wpisz nazwę i całe polecenie.

Od teraz wystarczy sama nazwa: `raport`. Wielkość liter i polskie znaki nie mają znaczenia.

## Ustaw porę

Powiedz to jednym zdaniem:

| Zdanie | Co się stanie |
|---|---|
| `Codziennie o 8 streść moją pocztę` | rusza każdego dnia o 8:00 |
| `W dni robocze o 8:30 otwórz kalendarz` | od poniedziałku do piątku |
| `Za 10 minut przypomnij mi o herbacie` | raz, potem znika z listy; najdalej za 24 godziny |
| `O 17:30 otwórz kalendarz` | raz; gdy pora już minęła, jutro |
| `Jutro o 9 otwórz kalendarz` | raz, jutro |

Po angielsku działa to samo: `Every day at 8 summarise my mail`, `On workdays at 8:30 open the calendar`, `In 10 minutes remind me about the tea`, `Save this as Report`.

Porę dodasz też do zapisanego polecenia: **Ustaw porę**, potem **Codziennie** albo **W dni robocze** i godzina. **Usuń porę** ją wyłącza.

![Zapisane polecenia w Konfiguracji: jedno w dni robocze o 8:30, jedno jednorazowe](../obrazy/polecenia.png)

- Polecenie o porze pracuje w tle i nie przerywa Ci pisania. Gdy Pirx akurat coś robi, zacznie po skończeniu.
- O krok nie do cofnięcia zapyta jak zawsze i poczeka na Ciebie.
- Pirx musi być włączony. Pomaga w tym Konfiguracja › **Start** › **Uruchamia się przy logowaniu**.
- Jeśli Mac spał, polecenie ruszy do dwóch godzin później. Po tym czasie codzienne czeka na następną porę, a przy jednorazowym Pirx pyta, czy zrobić je teraz. Odpowiedz „tak”.

## Dlaczego za drugim razem jest szybciej

Przy pierwszym uruchomieniu zapisanego polecenia model szuka drogi. Jeśli uzna, że następnym razem wystarczą te same kroki, Pirx je zapamięta i powtórzy sam, bez pytania modelu. W Konfiguracji zobaczysz wtedy znaczek **Od ręki** i liczbę kroków.

Pirx pamięta nazwy przycisków, a nie miejsca na ekranie. Gdy czegoś nie znajdzie albo krok nic nie zmieni, dalej prowadzi model. Drogę skasujesz przyciskiem **Zapomnij drogę**.

Polecenia, które za każdym razem wymagają czytania (streszczenia, sprzątanie poczty), zawsze idą przez model. Tak samo jednorazowe.
