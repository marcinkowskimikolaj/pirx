# Decyzje

[In English](../en/development/decisions.md)

Po jednym akapicie: co wybraliśmy, dlaczego i z czego rezygnujemy.

**Abonament zamiast klucza.** Pirx uruchamia program Claude albo Codexa zalogowany przez człowieka. Nie ma rachunku za każde pytanie. Ceną jest zależność od cudzego programu i jego limitu. Od grudnia 2026 można też podać własny adres modelu.

**Tekst zamiast zrzutów.** Drzewo okna jest szybsze, tańsze i trafia w konkretny przycisk. Ceną są aplikacje, które nie opisują swoich okien. Dla nich jest zrzut i rozpoznawanie tekstu.

**Zgoda tylko prawdziwym kliknięciem.** Odrzuciliśmy zgodę po odliczaniu i tryb, w którym polecenie z pola nie pyta o nic, nawet o wysłanie, choć mają je podobne projekty. Wysłanego maila nikt nie cofnie.

**Zapamiętane drogi tylko za zgodą modelu i tylko dla zapisanych poleceń.** Mechaniczne powtarzanie każdego zadania psułoby te, które zależą od treści ekranu.

**Praca w tle na prywatnych funkcjach macOS.** Publiczne nie wystarczają: Safari ignoruje tekst wysłany do okna pod spodem. Ryzyko: Apple może je zmienić. Dlatego wszystkie są w jednym pliku i ich brak wyłącza tylko tę funkcję.

**Bez wyprzedzania modelu.** Zmierzyliśmy 2026-12-26: wypisanie sześciu kroków trwa 0,7 s z 5 s zadania. Zysk byłby mniejszy niż koszt utrzymania.

**Interfejs po polsku i angielsku, silnik po angielsku.** Kod silnika czytają i poprawiają ludzie z całego świata. Teksty interfejsu piszemy w kodzie po polsku, w `L("…")`, a angielskie leżą w `assets/jezyki/en.json`. Dzięki temu kod czyta się jak okno, a tłumaczenie poprawia się bez dotykania kodu. Ceną jest ponowne uruchomienie po zmianie języka. Brakujące tłumaczenie wyłapuje `AppLanguageTests`.

**Jeden podpis zamiast płatnego certyfikatu.** Pirx jest darmowy i nie ma konta Apple Developer. macOS przy pierwszym otwarciu prosi o potwierdzenie w Ustawieniach, za to aktualizacje sprawdzamy sami: nowa wersja musi mieć ten sam podpis co zainstalowana.

**Praca w tle pilnuje okna i karty.** Aplikacja ma jedno okno, które dostaje klawisze. Gdy człowiek przejdzie do innego, praca zostaje w swoim, a czekają tylko klawisze. Zmieniło to jedno zdarzenie: krok trafił w cudzą pocztę otwartą w drugim oknie tej samej przeglądarki.
