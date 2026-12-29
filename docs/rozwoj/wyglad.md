# Wygląd

[In English](../en/development/look.md)

Zasady dla okna Konfiguracji, pierwszego uruchomienia i kart. Podstawą są wytyczne Apple (Human Interface Guidelines), a tam, gdzie nie podają liczb, wspólna część Material 3, Fluent 2, Carbon, Atlassian i Ant Design. Kod: [`Look.swift`](../../swift/Sources/PirxBar/Look.swift).

## Charakter

Szare tło, biały panel, białe karty z cienką obwódką i jeden pomarańczowy akcent. Krój DM Sans, ikony Lucide. Bez poświat, gradientów i ozdób, które nic nie mówią.

## Skala

| Co | Wartości |
|---|---|
| Odstępy | 4, 8, 12, 16, 20, 24, 32, 48 |
| Zaokrąglenia | 4 (klawisz), 8 (przycisk, pole), 12 (karta) |
| Pismo | 26 tytuł strony, 17 nazwa aplikacji, 15 nagłówek karty, 13 treść, 12 opis |
| Cel kliknięcia | co najmniej 28 × 28 |
| Kontrast | tekst 4,5:1, znaki i obwódki 3:1 |

Wartość spoza skali to błąd, nie wyjątek. Wyjątkiem są trzy miejsca narzucone przez macOS: przyciski okna, przełącznik i pole u góry ekranu.

## Reguły

- **Jeden główny przycisk na widok.** Pomarańczowy jest ten, który prowadzi dalej. Reszta jest spokojna.
- **Przycisk nazywa czynność:** „Podłącz”, nie „OK”.
- **Nazwa pola zostaje widoczna,** gdy pole jest wypełnione.
- **Błąd stoi przy tym, czego dotyczy,** i mówi, co zrobić.
- **Pusta strona** mówi, co tu będzie i od czego zacząć.
- **Stan nie zależy od samego koloru:** obok kropki jest słowo.
- **Teksty podają fakt.** Bez sloganów, uspokajania i powtarzania nagłówka.
- **Niczego nie zakładamy z góry:** ani modelu, ani programu do mowy, ani tego, jak ktoś pracuje.

## Ruch

Naciśnięcie odpowiada od razu. Zakładki przełączają się bez animacji, bo używa się ich często. Krok pierwszego uruchomienia przenika w 0,2 s, a przy włączonym „Ogranicz ruch” zmienia się od razu.

## Zanim zmiana wejdzie

Obejrzyj okno w najmniejszym rozmiarze i w zwykłym, przejdź je klawiaturą i VoiceOver, sprawdź pustą stronę, błąd i długą nazwę.
