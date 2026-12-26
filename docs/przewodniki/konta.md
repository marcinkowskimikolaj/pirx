# Konta i hasła

[In English](../en/accounts.md)

Pirx loguje się za Ciebie, zakłada konta i wkleja kody. Hasła leżą we własnym, zaszyfrowanym pęku kluczy Pirxa i wpisuje je sam Pirx. Model dostaje tylko wiadomość, że pole jest wypełnione.

## Dodaj konto

![Zakładka Konta w Konfiguracji](../obrazy/konta-okno.png)

1. Konfiguracja › **Konta** › **Dodaj konto**.
2. Wpisz stronę (na przykład `github.com`), login i hasło. **Wygeneruj** tworzy silne hasło z 20 znaków; po zapisaniu skopiujesz je z listy kont.
3. Masz kody z aplikacji 2FA? Wklej sekret, który strona pokazuje obok kodu QR. Pirx będzie liczył kody sam.

Przełącznik przy koncie decyduje, czy agent może się na nie logować. Potem wystarczy: „zaloguj mnie na GitHuba”.

## Dwa pęki kluczy

| | Pęk kluczy Pirxa | Pęk kluczy Apple |
|---|---|---|
| Co w nim jest | konta agenta, skrzynka, klucz własnego modelu | Twoje hasła i jeden wpis „Sejf Pirxa”, czyli klucz do pęku Pirxa |
| Kto z niego korzysta | tylko Pirx | Ty i macOS |

Agent zakłada konta u siebie i nie zaśmieca Twoich haseł. Gdy któreś chcesz przejąć, kliknij przy koncie **Zmień**, a potem **Przenieś do Pęku kluczy Apple**. Znajdziesz je w aplikacji Dostęp do pęku kluczy.

Plik leży w `~/Library/Application Support/Pirx/sejf.pirx` i otwiera się tylko na tym Macu.

## Klucz do własnego modelu

Na dole zakładki widzisz, czy klucz jest zapisany. **Dodaj** albo **Zmień** prowadzi do zakładki Mózg, gdzie się go wkleja. [Własny model](wlasny-model.md)

## Podłącz skrzynkę

Na skrzynkę przychodzą kody i linki, gdy agent zakłada konto albo się loguje. Najlepiej podłącz osobną, a nie prywatną.

| Skrzynka | Co zrobić |
|---|---|
| Gmail w przeglądarce | Podaj adres. Zaloguj się na nią raz w przeglądarce albo wpisz też hasło, a Pirx zaloguje się sam. Otwiera ją w osobnej karcie, bierze kod i kartę zamyka. |
| Inna, przez IMAP | Podaj adres i hasło. Gmail, iCloud i Yahoo wymagają tu hasła aplikacji z ustawień konta. |

## Poproś o nowe konto

„Załóż mi konto na sklep.pl”. Pirx wygeneruje hasło, najpierw zapisze je w sejfie, a dopiero potem wpisze w formularz. Regulamin i test „nie jestem robotem” zostają dla Ciebie.

## Czego pilnuje

- Hasło trafia tylko na stronę, do której należy konto, i tylko przez HTTPS.
- Tekst okna, zanim zobaczy go model, traci wszystko, co jest w sejfie. Zrzut strony, która pokazuje hasło, nie wychodzi.
- Pirx nie wkleja hasła ze schowka, a skopiowane przez agenta od razu z niego usuwa.
- Kod z maila bierze tylko z wiadomości od strony, która o niego prosi, i nie starszej niż 15 minut.

## Czego nie obiecuje

Strona, na której się logujesz, dostaje hasło, bo na tym polega logowanie. Program działający na Twoim koncie może poprosić macOS o klucz do pęku Pirxa; system zapyta Cię wtedy o zgodę.
