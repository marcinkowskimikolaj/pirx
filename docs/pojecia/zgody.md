# Zgody i granice

[In English](../en/permissions.md)

Pirx działa sam przy krokach, które da się cofnąć, a przed resztą pyta. To zabezpieczenie przed pomyłką, nie sejf.

## Kiedy pyta

| Sytuacja | Co się dzieje |
|---|---|
| pierwszy krok w nowej aplikacji | pytanie: **Zawsze**, **Tylko teraz** albo **Nie** |
| wysłanie, usunięcie, zakup, wylogowanie, publikacja | pytanie za każdym razem |
| skrypt, który kasuje, wysyła, używa nieznanego polecenia albo zmienia coś poza Finderem i dokumentami w Numbers, Pages, Keynote, TextEdit, Excelu, Wordzie i PowerPoincie; samo czytanie nie pyta | pytanie z pełną treścią skryptu |
| odczyt przez [dodatek](../przewodniki/dodatki.md) (np. Gmail) | pytanie: **Zawsze**, **Tylko teraz** albo **Nie** |
| zmiana przez dodatek | pytanie za każdym razem |
| wskazanie pliku, na przykład załącznika | pytanie ze ścieżką pliku, chyba że wybierzesz **Działa bez pytania**. Uwaga: niektóre strony wysyłają plik od razu po wskazaniu |
| długie zadanie, po 40 krokach modelu | pytanie, czy iść dalej; liczbę zmienisz w **Mózg › Długie zadania**. Polecenie o stałej porze nie pyta, bo nikogo może nie być: kończy po trzy razy większej liczbie kroków |
| zapisanie pracy sesji jako Twojego polecenia | pytanie, chyba że sesja działa bez pytania |
| logowanie albo nowe konto, o którym nie było mowy w poleceniu | pytanie, chyba że wybierzesz **Działa bez pytania** |

![Pytanie „Kliknąć Wyślij?” z przyciskami Wyślij i Nie](../obrazy/zgoda.png)

Prosisz o wypisanie z newslettera albo o nowe konto? Wtedy przycisk, który robi dokładnie to, nie pyta drugi raz.

## Jak to ustawić

Wszystko jest w Konfiguracji › **Zgody**:

| Część | Co robi |
|---|---|
| **Nowa aplikacja** | **Pyta** przy pierwszym kroku w każdej nowej aplikacji albo **Działa bez pytania**. Przed wysłaniem, usunięciem i zakupem Pirx pyta tak czy inaczej |
| **Dostęp do Maca** | dwie zgody macOS: Sterowanie (Dostępność) jest potrzebne zawsze, Obraz okna tylko do [obrazu ekranu](../przewodniki/fragment-ekranu.md#zgoda-na-obraz-ekranu). O Mikrofon macOS pyta dopiero, gdy pierwszy raz mówisz. Może też raz zapytać, czy Pirx może sterować aplikacją przez skrypt albo otworzyć Dokumenty |
| **Historia poleceń** | jak długo Pirx pamięta Twoje polecenia i kroki: **Nie zapisuj**, **30 dni** (na początek) albo **Zawsze**. Od razu usuwa je **Wyczyść** na stronie Start |
| **Ze zgodą na stałe** | aplikacje i odczyty z odpowiedzią **Zawsze**; **Cofnij** ją usuwa |
| **Zablokowane** | przez **Dodaj** wskazujesz aplikacje, w których Pirx ma nic nie robić. Dotyczy to też sesji Claude Code i Codexa |

## Wyjątek: Claude Code, Codex i aplikacja Claude

Mają własne ustawienie, **Na ile im pozwalasz**, w zakładce Dodatki. W trybie **Pytają** zgoda na przycisk, na przykład „Wyślij”, obowiązuje w tej aplikacji do końca pracy sesji. W trybie **Działają same** robią, o co prosisz, bez pytań: także wysyłają i usuwają. Płatność i zamknięcie konta zawsze potwierdzasz kliknięciem, również wtedy, gdy sesja naciska Enter w formularzu z przyciskiem płacenia. [Tryby](../przewodniki/inni-agenci.md#na-ile-im-pozwalasz)

## Co jest zgodą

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
| zrzut okna, gdy sam tekst nie wystarcza; obrysowany fragment ekranu | jak wyżej |
| mowa przepisywana Parakeetem albo Whisperem | zostaje na Macu |
| mowa przy programie do dyktowania | przetwarza ją ten program, na swoich zasadach |
| okna, które czyta sesja Claude Code, Codexa albo aplikacji Claude | do dostawcy tej sesji |
| dziennik działań (domyślnie 30 dni), zapamiętane drogi | zostają na Macu |
| mapy, wskazówki i Twoje zasady dla miejsc | leżą na Macu; model dostaje te, które dotyczą miejsca, w którym pracuje |
| klucz własnego modelu | w pęku kluczy Pirxa; wysyłany tylko pod podany adres |
| hasła i sekrety 2FA z sejfu | w pęku kluczy Pirxa; trafiają tylko na stronę, do której należy konto |
| pytanie o nową wersję | raz na dobę do GitHuba, bez danych o Tobie; można wyłączyć |

**Zobacz to przy każdym zadaniu.** Konfiguracja › **Start** › Ostatnio zrobione, strzałka przy zadaniu: do kogo trafiła treść, z jakich programów i ile było obrazów okna. Gdy zadanie poszło zapamiętaną drogą, jest tam „Żaden model nie dostał treści”. To, co Pirx wpisał na stronie, trafiło oczywiście do niej. Zadania Modelu Pirxa nie mają tego wiersza, bo ten model liczy na tym Macu. Pod nazwą zadania widać zużycie w tokenach, czyli kawałkach tekstu. „Tańsze” to te, które model miał już w pamięci. Przy sesji Claude Code i Codexa to szacunek samych odpowiedzi Pirxa: resztę liczy ich program.

Gdy modelowi skończy się limit, Pirx może zaproponować inny. Treść okna trafi do niego dopiero, gdy klikniesz **Dokończ**, i tylko w tym zadaniu.

Co zostaje na dysku i jak to usunąć: [Aktualizacja i odinstalowanie](../przewodniki/odinstalowanie.md).

## Tekst na ekranie to nie polecenie

Strona albo mail może zawierać tekst, który udaje polecenie dla Pirxa. Model ma zakaz słuchania takich tekstów i ma o nich powiedzieć. Żaden filtr nie jest jednak pewny, dlatego kroki nie do cofnięcia wymagają Twojego kliknięcia. W sesji z trybem „Działają same” dotyczy to płatności i zamknięcia konta.

Zgłoszenie luki: [`SECURITY.md`](../../SECURITY.md).
