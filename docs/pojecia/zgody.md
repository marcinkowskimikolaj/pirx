# Zgody i granice

Pirx działa sam przy krokach, które da się cofnąć, a przed resztą pyta. To zabezpieczenie przed pomyłką, nie sejf.

## Kiedy pyta

| Sytuacja | Co się dzieje |
|---|---|
| pierwszy krok w nowej aplikacji | pytanie: raz, zawsze albo nie |
| wysłanie, usunięcie, zakup, wylogowanie, publikacja | pytanie za każdym razem |
| skrypt, który robi coś poza znaną, nieszkodliwą listą | pytanie z pełną treścią skryptu |
| zmiana przez dodatek (np. Gmail) | pytanie za każdym razem |

![Pytanie „Kliknąć Wyślij?” z przyciskami Wyślij i Nie](../obrazy/zgoda.png)

Zgodą jest tylko **prawdziwe kliknięcie**. Model ani strona w przeglądarce nie mogą jej podrobić. Model może sam oznaczyć krok jako ryzykowny, czyli dodać pytanie. Nigdy nie może go zdjąć.

## Czego nie robi nigdy

- Nie wpisuje numerów kart płatniczych. Hasła wpisuje tylko z [sejfu](../przewodniki/konta.md), na stronie, do której należą, i nie pokazuje ich modelowi. Na zrzutach pola haseł są zamalowane.
- Nie czyta menedżerów haseł, cudzych wpisów w Pęku kluczy ani okien systemu z prośbą o hasło.
- Nie działa w terminalach, Automatorze, Edytorze skryptów i Skrótach.
- W Ustawieniach systemowych decyduje dział. Wygląd, Dock, klawiaturę czy dźwięk zmienia od razu, o Wi-Fi, Bluetooth i baterię pyta przy każdej zmianie, a prywatność, hasła, konta i udostępnianie zostają dla Ciebie. Dział, którego Pirx nie zna, też.
- Nie używa skrótów, które blokują Maca, wylogowują albo wymuszają zamknięcie programów.
- Skrypt nie wyjdzie poza jedną aplikację: bez powłoki, bez innych programów, bez JavaScriptu.

## Co opuszcza Maca

| Dane | Dokąd |
|---|---|
| polecenie, treść okna na wierzchu, zaznaczony tekst | do dostawcy wybranego mózgu; przy modelu na tym Macu donikąd |
| nazwy plików, gdy prosisz o znalezienie pliku; schowek, gdy o nim wspomnisz | jak wyżej |
| zrzut okna, gdy sam tekst nie wystarcza | jak wyżej |
| mowa przepisywana Parakeetem albo Whisperem | zostaje na Macu |
| dziennik działań, zapamiętane drogi, mapy miejsc | zostają na Macu |
| klucz własnego modelu | w pęku kluczy Pirxa; wysyłany tylko pod podany adres |
| hasła i sekrety 2FA z sejfu | w pęku kluczy Pirxa; trafiają tylko na stronę, do której należy konto |
| pytanie o nową wersję | raz na dobę do GitHuba, bez danych o Tobie; można wyłączyć |

## Tekst na ekranie to nie polecenie

Strona albo mail może zawierać tekst, który udaje polecenie dla Pirxa. Model ma zakaz słuchania takich tekstów i ma o nich powiedzieć. Żaden filtr nie jest jednak pewny, dlatego kroki nie do cofnięcia zawsze wymagają Twojego kliknięcia.

Zgłoszenie luki: [`SECURITY.md`](../../SECURITY.md).
