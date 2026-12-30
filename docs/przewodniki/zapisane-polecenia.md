# Zapisane polecenia

[In English](../en/saved-requests.md)

Polecenie, które powtarzasz, może mieć krótką nazwę, stałą porę i działać bez pytania modelu. Wszystkie są w Konfiguracji › **Polecenia**. Na początek masz tam trzy: **Streść**, **Odpisz** i **Dzisiaj**.

![Raz pokazujesz fakturę dla klienta, potem Pirx powtarza ją dla następnych bez pytania modelu](../obrazy/powtorz.pl.png)

## Zapisz

- **Po udanym zadaniu** powiedz albo wpisz: `zapisz to jako Raport`. Jeśli taka nazwa już jest, nowe polecenie ją zastąpi.
- **Od zera:** Konfiguracja › **Polecenia** › **Dodaj**. Wpisz nazwę i całe polecenie.

Od teraz wystarczy sama nazwa: `raport`. Wielkość liter i polskie znaki nie mają znaczenia.

## Pokaż Pirxowi, jak to robisz

1. Powiedz albo wpisz `patrz, jak to robię`. To samo robi przycisk **Pokaż Pirxowi** w Konfiguracji › **Polecenia**.
2. Zrób zadanie raz, jak zwykle. W rogu ekranu pasek pokazuje, co Pirx właśnie zapamiętał.
3. Kliknij **Gotowe** i nadaj nazwę.

![Pasek w rogu ekranu: Patrzę. Zrób to raz. 3. wpisz „Nowak” w „Klient”](../obrazy/nauka.png)

Jeśli w nazwie użyjesz czegoś, co wpisałeś, to miejsce stanie się luką. Po pokazaniu faktury dla Nowaka napisz `Faktura Nowak`, a potem wystarczy `Faktura Żak`. Tak samo z plikiem: `Dodaj raport styczeń`, potem `Dodaj raport luty`.

Reszta zostaje taka jak w pokazie, także kwota i data. Żeby się zmieniały, dodaj je do nazwy: `Faktura Nowak 1200`.

- Działa przez kilka programów. Gdy w pokazie skopiujesz całe pole przez ⌘A i ⌘C, a potem wkleisz przez ⌘V, następnym razem Pirx skopiuje to, co wtedy tam będzie. Używa do tego Twojego schowka.
- Pirx zapamiętuje nazwy przycisków i pól oraz to, co w nich wpisałeś i wybrałeś. Ze skrótów zapamiętuje te, które coś robią, na przykład ⌘S. Nie zapisuje ruchów myszy ani liter jedna po drugiej.
- Patrzy tylko między `patrz, jak to robię` a **Gotowe** lub **Przerwij**, a model nic w tym czasie nie dostaje. Kroki leżą w pliku na tym Macu. Gdy przy powtarzaniu coś się nie zgadza, dalej prowadzi model i dostaje opis kroków.
- Pól hasła i numerów kart nie zapamiętuje. Zaloguj się wcześniej. Kody i inne dane wpisane w zwykłe pole zapamiętuje, więc ich nie pokazuj.
- W terminalu, menedżerach haseł i zablokowanych aplikacjach nie patrzy.
- Nie powtórzy przeciągania, menu pod prawym przyciskiem, przycisków bez nazwy, zapisywania w nowym miejscu i zmian w środku długiego tekstu. Mówi o tym na pasku. Zanim nadasz nazwę, przejrzyj listę kroków.
- Wysłanie, usunięcie i zakup przy powtarzaniu nadal czekają na Twoje kliknięcie.

## Zostaw lukę na to, co się zmienia

W Konfiguracji, w części **Polecenia**, wpisz w treści nazwę w klamrach:

| Nazwa | Polecenie |
|---|---|
| Faktura | `Wystaw fakturę dla {klient} na {kwota} zł` |

Potem wystarczy `Faktura Nowak, 1200` albo całe zdanie: `Wystaw fakturę dla Nowak na 1200 zł`. Gdy czegoś brakuje, Pirx powie, co dopisać. Nazwę w luce podawaj tak, jak ma być wpisana albo wybrana, bez odmiany.

Za pierwszym razem drogę znajduje model. Jeśli te same kroki wystarczą dla innej wartości, Pirx je zapamięta razem z luką i następny klient albo plik idzie już bez modelu. Plik podaj samą nazwą: gdy nie ma go w tym samym folderze co poprzednio, Pirx poszuka go gdzie indziej i weźmie go tylko wtedy, gdy jest jeden o tej nazwie.

Polecenie z luką nie rusza samo o porze, bo nie wiadomo, co w nią wpisać.

## Zapisz pracę Claude Code albo Codexa

Gdy sesja zrobi coś, co będziesz powtarzać, powiedz jej: `zapisz to w Pirxie jako Faktura`. Sesja podaje nazwę, zdanie i to, co ma być luką, a Ty zatwierdzasz jednym kliknięciem. Polecenie działa potem bez niej.

Nie da się tak zapisać pracy, w której było przeciąganie, klikanie w miejsce na obrazie, pole bez nazwy albo logowanie.

Działa to też w drugą stronę: w rozmowie z Claude Code albo Codexem napisz `Faktura Nowak`, a sesja poprosi Pirxa o Twoje zapisane polecenie. Widzi wtedy nazwy poleceń, a po pracy okno, w którym się skończyła. Treść polecenia albo brakujące kroki dostaje tylko wtedy, gdy Pirx nie zna drogi albo coś się nie zgadza.

## Ustaw porę

Powiedz to jednym zdaniem:

| Zdanie | Co się stanie |
|---|---|
| `Codziennie o 8 streść moją pocztę` | rusza każdego dnia o 8:00 |
| `W dni robocze o 8:30 otwórz kalendarz` | od poniedziałku do piątku |
| `W każdy poniedziałek o 9 streść pocztę` | raz w tygodniu; kilka dni też działa: `W środy i piątki o 17…` |
| `Co godzinę sprawdź, czy przyszła odpowiedź` | co godzinę od teraz; najczęściej `co 15 minut`. Po uśpieniu Maca raz, a nie za każdą opuszczoną godzinę |
| `Za 10 minut przypomnij mi o herbacie` | raz, potem znika z listy; najdalej za 24 godziny |
| `O 17:30 otwórz kalendarz` | raz; gdy pora już minęła, jutro |
| `Jutro o 9 otwórz kalendarz` | raz, jutro |

Po angielsku działa to samo: `Every day at 8 summarise my mail`, `On workdays at 8:30 open the calendar`, `In 10 minutes remind me about the tea`, `Save this as Report`.

Porę dodasz też do zapisanego polecenia: **Ustaw porę**, potem **Codziennie**, **W dni robocze**, **Co tydzień** albo **Co godzinę**. **Usuń porę** ją wyłącza.

![Zapisane polecenia w Konfiguracji: jedno bez pory, jedno w każdy poniedziałek o 9, jedno z lukami i jedno dla każdego nowego PDF-a](../obrazy/polecenia.png)

- Polecenie o porze pracuje w tle i nie przerywa Ci pisania. Gdy Pirx akurat coś robi, zacznie po skończeniu.
- O krok nie do cofnięcia zapyta jak zawsze i poczeka na Ciebie.
- Pirx musi być włączony. Pomaga w tym Konfiguracja › **Start** › **Uruchamia się przy logowaniu**.
- Jeśli Mac spał, polecenie ruszy do dwóch godzin później. Po tym czasie codzienne czeka na następną porę, a przy jednorazowym Pirx pyta, czy zrobić je teraz. Odpowiedz „tak”.

## Uruchamiaj przy nowym pliku

Powiedz: `Gdy w Pobranych pojawi się nowy PDF, dodaj go w portalu dostawcy`. Albo w Konfiguracji, przy zapisanym poleceniu, kliknij **Nowy plik w folderze** i wybierz folder oraz rodzaj pliku: każdy plik, PDF, obraz, arkusz albo dokument.

![Nowy plik w folderze uruchamia zapisane polecenie, a Pirx dodaje go w portalu](../obrazy/nowy-plik.pl.png)

- Liczą się tylko pliki, które przyjdą od teraz. To, co już leży w folderze, zostaje.
- Pliki idą po kolei. Pirx czeka, aż plik zapisze się do końca, i pomija pobieranie w toku.
- Jeśli polecenie ma jedną lukę, na przykład `Dodaj {plik} w portalu`, trafia w nią ten plik. Z zapamiętaną drogą dzieje się to bez modelu.
- Bez zapamiętanej drogi każdy plik to praca modelu, więc Pirx robi najwyżej 10 plików w godzinę. Reszta czeka.
- **Usuń folder** kończy pilnowanie.

## Dlaczego za drugim razem jest szybciej

Przy pierwszym uruchomieniu zapisanego polecenia model szuka drogi. Jeśli uzna, że następnym razem wystarczą te same kroki, Pirx je zapamięta i powtórzy sam, bez pytania modelu. W Konfiguracji zobaczysz wtedy znaczek **Od ręki** i liczbę kroków.

Pirx pamięta nazwy przycisków, a nie miejsca na ekranie. Gdy czegoś nie znajdzie albo krok nic nie zmieni, dalej prowadzi model. Jeśli zniknął przycisk, poprawia drogę na następny raz. Drogi, którą pokazałeś sam, Pirx nie zmienia ani nie wyrzuca: gdy strona się zmieni, pokaż ją jeszcze raz. Drogę skasujesz przyciskiem **Zapomnij drogę**.

Polecenia, które za każdym razem wymagają czytania (streszczenia, sprzątanie poczty), zawsze idą przez model. Tak samo jednorazowe.
