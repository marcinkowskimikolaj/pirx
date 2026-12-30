# Architektura

[In English](../en/development/architecture.md)

Pirx to cienka aplikacja (`PirxBar`) na silniku (`PirxSession`, `PirxCore`). Silnik nic nie wie o polu, ustawieniach ani języku interfejsu.

```mermaid
flowchart TD
    Bar["PirxBar<br/>pole, głos, konfiguracja"] --> Session["PirxSession<br/>pętla zadania, mózgi, narzędzia"]
    Session --> Core["PirxCore<br/>odczyt okien, elementy, bezpieczeństwo"]
    Brain["Claude Code / Codex"] -. "MCP przez gniazdo" .-> Session
    Api["ApiBrain"] --> Session
    Agent["sesja w terminalu, --mcp"] -. gniazdo .-> Session
```

| Moduł | Odpowiada za | Zacznij od |
|---|---|---|
| `PirxBar` | wszystko, co widać i słychać, po polsku i angielsku | `App.swift` |
| `PirxSession` | jedno zadanie od polecenia do odpowiedzi | `ClaudeTurn.swift`, `RealSession.swift` |
| `PirxCore` | czyste funkcje: okno jako tekst, reguły zgód, szybkie polecenia | `WindowText.swift`, `PolishWords.swift` |

## Droga jednego kroku

1. Mózg wywołuje narzędzie. Przychodzi jako `AgentCall` przez gniazdo do `answerOwn`.
2. `runStep` zamienia numer elementu na element i układa plan.
3. Bramki, zawsze w tej kolejności: aplikacja zakazana → pytanie o aplikację → krok nie do cofnięcia → element nadal jest i jest ten sam.
4. `performLiveAction` działa: najpierw przez Dostępność, dopiero potem zdarzeniem myszy albo klawiatury.
5. `waitForSettle` czeka, aż okno ucichnie. Mózg dostaje różnicę (`turn.news`).

Żadna droga nie omija punktu 3: ani zapamiętane kroki, ani sesja z terminala, ani własny model.

## Sesja z terminala

`Pirx --mcp` to tylko przekaźnik (`AgentRelay`): sam niczego nie klika, bo program uruchomiony z terminala miałby zgody terminala.

1. Pierwsze wywołanie wysyła `begin` na `agents.sock` działającego Pirxa. Ten uruchamia swoją kopię z `--gosc` i oddaje ścieżkę jej gniazda.
2. Kopia prowadzi jedno długie polecenie. Zamiast Claude'a mózgiem jest `GuestBrain`, czyli nikt: kroki podaje sesja. Bramki, pasek i Esc są więc te same.
3. Krok dłuższy niż 50 s odpowiada „nadal czeka", a wynik odbiera `wait`. Codex przerywa wywołanie po minucie.
4. `done`, koniec sesji, człowiek albo 10 minut ciszy zamyka kopię. Następne wywołanie uruchamia nową.

Zgody gościa leżą w osobnym zestawie ustawień `pl.simplify.pirx.goscie`.

## Praca w tle

Aplikacja pod spodem zwykle nie przyjmuje klawiszy. `Behind.swift`:

- wysyła zdarzenia prosto do programu (`postToPid`) z numerem okna i miejscem liczonym od jego rogu,
- mówi samemu oknu, że ma klawiaturę, bez wyciągania go na wierzch,
- skróty ⌘ zamienia na polecenia z menu,
- gdy aplikacja sama wyskoczy, oddaje wierzch tej, w której jest człowiek.

Dwie z tych funkcji macOS są prywatne. Są ładowane po nazwie; gdy znikną z systemu, praca w tle przestanie działać, a reszta zostanie.

## Strony

`PageInput.swift` klika i pisze na stronie zdarzeniami wysłanymi tylko do przeglądarki: ruch, wciśnięcie, puszczenie, a tekst do 300 znaków klawisz po klawiszu. Przed kliknięciem `AXActions.isOnTop` sprawdza, czy nic nie leży na przycisku, a `unclippedFrame` przewija do widoku ten, który schował się w panelu. `SitePace` pilnuje tempa. `PageChallenge.swift` rozpoznaje test dla człowieka i prośbę o wolniejszą pracę: `runStep` nie kliknie wtedy testu, a model dostaje o nim zdanie.

## Zapamiętane drogi

`Recipes.swift` zapisuje kroki po roli i nazwie elementu. Droga przepada, gdy krok trafia w miejsce na obrazie, w pole bez nazwy albo w hasło. Odtwarzanie idzie przez `runStep`, więc pytania i kontrole są te same.

Pokaz człowieka daje te same kroki: `Watching.swift` patrzy na kliknięcia i pola, `Lesson.swift` robi z nich drogę. To, co jest pod myszą, czyta z wyprzedzeniem, bo o kliknięciu dowiaduje się dopiero po fakcie.

## Czas

Większość zadania to czekanie na model, dlatego:

- jedno wywołanie `steps` zamiast wielu,
- po kroku tylko to, co się zmieniło,
- polecenia, które da się rozpoznać bez modelu, idą od razu (`PolishWords.swift`).

Aplikacje bywają zawieszone, więc każde pytanie do cudzego okna ma limit czasu. Dodajesz nowe? Ustaw `axMessagingTimeout`.
