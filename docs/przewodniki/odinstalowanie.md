# Aktualizacja i odinstalowanie

[In English](../en/uninstall.md)

## Aktualizacja

- **W aplikacji.** Raz na dobę Pirx pyta GitHuba o nową wersję. Gdy jest: **O Pirxie › Pobierz**, potem **Zainstaluj i uruchom ponownie**. Pirx przyjmuje tylko wersję z tym samym podpisem, a starą przenosi do Kosza. Przełącznik **Sprawdza raz na dobę** to wyłącza.
- **W Terminalu.** To samo polecenie, którym się instaluje, wymienia wersję na najnowszą:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

Zgody macOS, konta, zapisane polecenia i ustawienia zostają. Sesja Claude Code albo Codexa, która akurat używa Pirxa, przerwie tę pracę. Zaktualizuj więc, gdy nic nie robi.

## Usuń jednym przyciskiem

Konfiguracja › **O Pirxie** › Usuwanie › **Usuń…**. Pirx najpierw mówi, co przepadnie, także ile haseł jest w Kontach. Dopiero po kliknięciu **Usuń wszystko** odłącza Claude Code, Codexa i aplikację Claude, kasuje dane, ustawienia i zgody macOS, a aplikację przenosi do Kosza. Tego nie da się cofnąć.

Poniżej jest to samo krok po kroku, gdy wolisz zrobić to ręcznie albo zostawić dane.

## Zanim usuniesz Pirxa

- **Przenieś hasła.** Konta z zakładki **Konta** są w zaszyfrowanym pliku Pirxa. Po usunięciu danych nie da się ich odzyskać. Skopiuj hasła, których potrzebujesz, albo przenieś konta do Pęku kluczy: [Konta i hasła](konta.md).
- **Odłącz swoje AI.** Dodatki › Claude Code i Codex › **Odłącz** przy każdym programie. Inaczej Claude Code, Codex i aplikacja Claude będą szukać Pirxa przy każdym starcie.
- **Wyłącz start przy logowaniu.** Start › **Uruchamia się przy logowaniu**.

## Usuń aplikację

Kliknij ikonę Pirxa na pasku menu, wybierz **Zakończ** i przenieś `Pirx.app` z folderu Aplikacje do Kosza.

## Usuń dane

Samo wyrzucenie aplikacji zostawia na dysku:

| Gdzie | Co |
|---|---|
| `~/Library/Application Support/Pirx/` | dziennik kroków, zapamiętane drogi, mapy i zasady miejsc, modele mowy, model Pirxa (3,2 GB) oraz `sejf.pirx` z kontami i hasłami |
| ustawienia `pl.simplify.pirx` i `pl.simplify.pirx.goscie` | wybory z Konfiguracji, zapisane polecenia, notatka O Tobie, zgody na aplikacje |
| Pęk kluczy, pozycja `pl.simplify.pirx.sejf` | klucz do pliku `sejf.pirx` |
| `~/Library/Caches/Pirx` | spis aplikacji na tym Macu, żeby nie szukać ich za każdym razem |
| `~/Library/Caches/pl.simplify.pirx`, `~/Library/HTTPStorages/pl.simplify.pirx` | pamięć podręczna pytania o nową wersję, gdy powstała |

To usuwa wszystko, **razem z hasłami, bez możliwości cofnięcia**:

```sh
rm -rf ~/Library/Application\ Support/Pirx ~/Library/Caches/Pirx ~/Library/Caches/pl.simplify.pirx ~/Library/HTTPStorages/pl.simplify.pirx
defaults delete pl.simplify.pirx
defaults delete pl.simplify.pirx.goscie
security delete-generic-password -s pl.simplify.pirx.sejf
```

Komunikat, że czegoś nie znaleziono, znaczy tylko, że Pirx tego nie utworzył.

Zostaje wpis na listach zgód macOS. W Ustawienia systemowe › Prywatność i ochrona › **Dostępność**, a także **Nagrywanie ekranu** i **Mikrofon**, zaznacz Pirxa i kliknij minus.

Modeli Ollamy i LM Studio oraz programów Claude Code i Codex Pirx nie instaluje, więc ich nie usuwaj z jego powodu.
