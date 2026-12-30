# Pierwsze pięć minut

[In English](en/start.md)

Po tej stronie Pirx zrobi na Twoim Macu pierwszą rzecz.

**Potrzebujesz:** Maca z Apple silicon i macOS 15 albo nowszego oraz jednego modelu: zalogowanego [Claude Code](https://code.claude.com/docs/en/setup), [Codexa](https://developers.openai.com/codex/cli), [własnego](przewodniki/wlasny-model.md#własny-model) albo [modelu Pirxa](przewodniki/wlasny-model.md#model-pirxa), który pobierzesz w aplikacji (macOS 27).

## Zainstaluj

Wklej to do Terminala. Komenda sprawdza pobrany plik, wkłada Pirxa do folderu Aplikacje i go otwiera:

```sh
curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
```

**Bez Terminala:**

1. [Pobierz plik DMG](https://github.com/marcinkowskimikolaj/pirx/releases/latest) i przeciągnij Pirxa na folder Aplikacje.
2. Otwórz Pirxa z folderu Aplikacje. macOS powie, że nie może sprawdzić twórcy. Kliknij **Gotowe**.
3. Wejdź w **Ustawienia systemowe › Prywatność i ochrona**, zjedź na dół i przy Pirxie kliknij **Otwórz mimo to**.

## Pierwsze uruchomienie

Pirx przeprowadzi Cię przez pięć kroków. Potrzebne są dwa pierwsze:

| Krok | Co robisz |
|---|---|
| Dostęp do Maca | klikasz **Włącz** i przestawiasz przełącznik przy Pirxie na liście Dostępność; krok zaznacza się sam |
| Model | klikasz **Użyj** przy tym, kto ma myśleć; Pirx od razu zadaje mu próbne pytanie |
| Głos | wybierasz program albo model do dyktowania, albo pomijasz |
| O co pyta | wybierasz, czy pyta przed każdą nową aplikacją |
| Pierwsze zadanie | naciskasz ⌥ Spację i piszesz, co zrobić, albo klikasz **Wstaw przykład**; tu też podłączysz [Claude Code i Codexa](przewodniki/inni-agenci.md) |

Chcesz najpierw zobaczyć, jak to wygląda? Gdy dostęp jest włączony, w pierwszym kroku kliknij **Pokaż pracę**. Pirx otworzy próbny plik w TextEdit, dopisze trzy wiersze i zapisze. Nie potrzebuje do tego konta ani modelu. Pokaz nie działa tylko wtedy, gdy wybrałeś model Pirxa.

Dostępność to jedyna zgoda macOS, o którą Pirx prosi na początku. O obraz ekranu i mikrofon Pirx prosi dopiero wtedy, gdy są potrzebne. [Zgoda na obraz ekranu](przewodniki/fragment-ekranu.md#zgoda-na-obraz-ekranu)

## Gdzie jest Pirx

Pirx nie ma ikony w Docku. Pracuje pod skrótem ⌥ Spacja, a na pasku menu u góry ekranu ma ikonę z planetą. W jej menu są: **Otwórz**, **Nowa rozmowa**, **Konfiguracja…** i **Zakończ**.

## Co dalej

- Używasz Claude Code, Codexa albo aplikacji Claude? [Podłącz je do Pirxa](przewodniki/inni-agenci.md): w trakcie rozmowy same zrobią coś na Twoim Macu.
- Poproś o coś, co wymaga klikania: „wypełnij ten formularz moimi danymi”, „znajdź najtańszy bilet na sobotę”.
- W trakcie pracy naciśnij ⌥ Spację jeszcze raz, żeby coś dopowiedzieć. **Esc** zatrzymuje.
- W zakładce **O Tobie** wpisz, co Pirx ma o Tobie wiedzieć.
- W zakładce **Start**, w części **Możesz też powiedzieć**, są gotowe przykłady: polecenie o stałej porze, pilnowanie, drugie zadanie obok i zapisanie polecenia pod nazwą.
- Chcesz, żeby w danej aplikacji robił coś po Twojemu? Dodaj zasadę w [Miejscach](przewodniki/miejsca.md).

## Język

Pirx mówi w języku Twojego Maca: po polsku albo po angielsku. Zmienisz to w zakładce **O Pirxie** › **Język**, a potem klikniesz **Uruchom ponownie**. Polecenia możesz wydawać w dowolnym języku, który zna Twój model.

## Aktualizacje

Pirx raz na dobę pyta GitHuba o nową wersję. Gdy jest, zobaczysz ją w zakładce **O Pirxie**: **Pobierz**, potem **Zainstaluj i uruchom ponownie**. Nowa wersja musi mieć ten sam podpis co Twoja, a zgody i ustawienia zostają. Sprawdzanie możesz wyłączyć przełącznikiem **Sprawdza raz na dobę**.

W tej samej zakładce, przy **Przejdź je jeszcze raz**, przycisk **Zacznij** otwiera pierwsze uruchomienie od nowa. Ustawienia zostają.

> **Prywatność.** Polecenie i treść okna na wierzchu trafiają do dostawcy modelu. Wyjątkiem jest model na tym Macu. Szczegóły: [Zgody i granice](pojecia/zgody.md).

Nie działa? [Problemy i rozwiązania](problemy.md).
