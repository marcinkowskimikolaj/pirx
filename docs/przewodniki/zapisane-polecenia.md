# Zapisane polecenia

Polecenie, które powtarzasz, może mieć krótką nazwę, stałą porę i działać bez pytania modelu.

## Zapisz

- **Po udanym zadaniu** powiedz albo wpisz: `zapisz to jako Raport`.
- **Od zera:** Konfiguracja › Polecenia › Dodaj.

Od teraz wystarczy sama nazwa: `raport`. Wielkość liter i polskie znaki nie mają znaczenia.

## Ustaw porę

Powiedz to jednym zdaniem albo ustaw w Konfiguracji:

| Zdanie | Co się stanie |
|---|---|
| `Codziennie o 8 streść moją pocztę` | rusza każdego dnia o 8:00 |
| `W dni robocze o 8:30 otwórz kalendarz` | od poniedziałku do piątku |
| `Za 10 minut przypomnij mi o herbacie` | raz, potem znika z listy |
| `O 17:30 otwórz kalendarz` | raz; gdy pora już minęła, jutro |

Po angielsku działa to samo: `Every day at 8 summarise my mail`, `On workdays at 8:30 open the calendar`, `In 10 minutes remind me about the tea`, `Save this as Report`.

![Zapisane polecenia w Konfiguracji: jedno w dni robocze o 8:30, jedno jednorazowe](../obrazy/polecenia.png)

Polecenie o porze pracuje w tle i nie przerywa Ci pisania. Jeśli Mac spał, ruszy do dwóch godzin później. O krok nie do cofnięcia zapyta jak zawsze i poczeka na Ciebie.

## Dlaczego za drugim razem jest szybciej

Przy pierwszym uruchomieniu zapisanego polecenia model szuka drogi. Jeśli uzna, że następnym razem wystarczą te same kroki, Pirx je zapamięta i powtórzy sam. W Konfiguracji zobaczysz wtedy znaczek **Od ręki**.

| Zadanie na stronie testowej | Z modelem | Z pamięci |
|---|---|---|
| formularz, 6 kroków | 6,7 s | 2,4 s |
| suwak | 2,3 s | 0,3 s |

Pomiar: 2026-12-26, MacBook Air M1 8 GB, Safari, po jednej próbie.

Pirx pamięta nazwy przycisków, a nie miejsca na ekranie. Gdy czegoś nie znajdzie albo ostatni krok nic nie zmieni, dalej prowadzi model, a stara droga znika. Skasujesz ją też sam przyciskiem **Zapomnij drogę**.

Polecenia, które za każdym razem wymagają czytania (streszczenia, sprzątanie poczty), zawsze idą przez model.
