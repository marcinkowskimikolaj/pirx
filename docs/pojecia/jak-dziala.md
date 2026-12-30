# Od polecenia do kliknięcia

[In English](../en/how-it-works.md)

Pirx czyta okna jako tekst, a nie jako obraz. Dlatego klika w konkretny przycisk, a nie w miejsce na zdjęciu.

```mermaid
sequenceDiagram
    participant Ty
    participant Pirx
    participant M as Mózg (Claude, Codex, model na tym Macu, własny)
    participant App as Aplikacja
    Ty->>Pirx: polecenie
    alt krótkie polecenie, np. „nowa karta"
        Pirx->>App: od razu
    else zapisane i znana droga
        Pirx->>App: te same kroki co ostatnio
    else reszta
        Pirx->>App: odczyt okna przez Dostępność
        Pirx->>M: polecenie i treść okna
        loop aż gotowe
            M->>Pirx: kroki
            Pirx->>Pirx: kontrola i w razie potrzeby zgoda
            Pirx->>App: klik, tekst, skrypt
            Pirx->>M: co się zmieniło w oknie
        end
    end
    Pirx->>Ty: odpowiedź
```

## Cztery pomysły, na których to stoi

**Elementy, nie piksele.** macOS udostępnia programom drzewo okna: przyciski, pola, wiersze. Każdy dostaje krótki numer, na przykład `[e12]`, i model posługuje się tym numerem. Obraz jest dopiero wtedy, gdy tekstu nie ma: rysunki, mapy, gry. Wymaga osobnej [zgody na obraz ekranu](../przewodniki/fragment-ekranu.md#zgoda-na-obraz-ekranu).

**Kilka kroków naraz.** Model widzi cały formularz, więc wypełnia go jednym pytaniem zamiast sześciu. Większość czasu zadania to czekanie na model, dlatego liczy się każde zaoszczędzone pytanie.

**Tylko różnice.** Po kroku model dostaje to, co w oknie przybyło i zniknęło, a nie całe okno od nowa.

**Najkrótsza droga.** Polecenie z menu albo skrypt jest pewniejszy niż dziesięć kliknięć. Wiele plików czy komórek Pirx zmienia jednym skryptem w jednej aplikacji.

## Na stronach internetowych

![Klik w przycisk, tekst litera po literze, spokojne tempo i test „nie jestem robotem” oddany człowiekowi](../obrazy/na-stronach.pl.png)

Strony reagują na mysz i klawiaturę, więc na nich Pirx pracuje tak, jak przy klawiaturze pracuje człowiek:

- **Klik trafia w sam przycisk**, myszą widoczną tylko dla tej strony. Twój kursor stoi w miejscu. Gdy coś leży na przycisku, na przykład baner z ciasteczkami, Pirx naciska przycisk przez Dostępność, a baner zostaje nietknięty.
- **Tekst do 300 znaków wchodzi litera po literze.** Dzięki temu działają podpowiedzi, pola na kod po jednej cyfrze i pola, które same wstawiają spacje. Dłuższy wchodzi kawałkami.
- **Spokojne tempo.** Najwyżej 12 stron jednej witryny w pół minuty; następna chwilę czeka.
- **Test „nie jestem robotem” jest dla Ciebie.** Pirx go nie klika. Mówi, gdzie na Ciebie czeka, a po nim pracuje dalej. Gdy strona prosi, żeby zwolnić, Pirx każe modelowi przerwać i powiedzieć Ci o tym.

W Safari Pirx na razie naciska przyciski przez Dostępność.

Dalej: [Zgody i granice](zgody.md) · [Architektura](../rozwoj/architektura.md)
