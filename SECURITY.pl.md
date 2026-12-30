# Bezpieczeństwo

[In English](SECURITY.md)

## Co wychodzi z Maca

Polecenie, tekst okna na wierzchu, zaznaczony tekst i, gdy tekst nie wystarcza, obraz okna trafiają do dostawcy mózgu, który człowiek wybrał: Anthropic (Claude Code), OpenAI (Codex) albo pod adres jego własnego modelu. Z modelem na tym Macu nic z tego go nie opuszcza. Zostaje codzienne pytanie do GitHuba o nową wersję: nie mówi nic o człowieku i można je wyłączyć. Mowa jest przepisywana na Macu. Dziennik kroków i zapamiętane drogi zostają na nim. Sesja, która robi zapisane polecenie, dostaje nazwy poleceń i okno, w którym praca się skończyła; treść polecenia albo brakujące kroki tylko wtedy, gdy Pirx nie zna drogi albo na niej stanie. Mapy, wskazówki i zasady dla miejsc też na nim leżą, a model dostaje te, które dotyczą miejsca, w którym pracuje.

## Granice, których pilnuje kod

| Granica | Gdzie |
|---|---|
| Zgoda to fizyczne kliknięcie; zdarzenia syntetyczne są rozpoznawane i ignorowane | `PirxSession/RealSession.swift` |
| Nieodwracalne słowa i przyciski pytają, po polsku i po angielsku. Jedyny wyjątek to sesja z terminala ustawiona na „Działają same” (niżej) | `PirxCore/Safety.swift`, `PolishWords.swift` |
| Menedżery haseł nigdy nie są czytane ani obsługiwane. Terminale i edytory skryptów nigdy nie są obsługiwane, a ten na wierzchu może przeczytać tylko Twoje własne polecenie; sesja nie może | `isOffLimitsForAgents` w `PirxCore/WindowText.swift` |
| W Ustawieniach systemowych prywatność, hasła, konta, udostępnianie i każdy nieznany panel można czytać, ale nie zmieniać; Wi-Fi, bateria i podobne pytają za każdym razem, chyba że pozwolisz Claude Code albo Codexowi działać samym | `SettingsPane` w `PirxCore/SettingsPane.swift` |
| Sesja z terminala (Claude Code, Codex) ma zgody osobne od Twoich. Ustawiona na „Działają same” robi to, o co ją poproszono w terminalu, bez pytań, razem z wysyłaniem i usuwaniem; płacenie i zamknięcie konta nadal wymagają kliknięcia, także przez Enter w formularzu z przyciskiem płatności. Nie może odpowiedzieć na pytanie o zgodę i łączy się tylko z Twojego konta użytkownika | `GuestBrain` w `PirxSession/Guest.swift`, `AgentServer` w `PirxSession/AgentLink.swift` |
| Numery kart nie są wpisywane. Hasła pochodzą tylko z własnego sejfu Pirxa, pliku zapieczętowanego AES-GCM, do którego klucz jest w pęku kluczy, trafiają tylko na stronę konta, przez HTTPS albo na stronę na tym Macu (localhost), i są wycinane ze wszystkiego, co dostaje model; pola haseł są zamalowywane na obrazach | `KeyBox.swift`, `Vault.swift`, `VaultTools.swift`, `PirxCore/Screen.swift` |
| Plik jest załączany tylko z własnych folderów człowieka: bez ukrytych plików, bez `Library`, bez całego folderu, a zapisywanie nigdy nie zastępuje pliku. Pirx pyta z pełną ścieżką, chyba że człowiek wybrał pracę bez pytań; niektóre strony wysyłają plik, gdy tylko zostanie wybrany | `PirxSession/FilePanel.swift`, `FileSearch.swift` |
| Test „nie jestem robotem” zatrzymuje Pirxa, a robi go człowiek; gdy strona prosi o wolniejszą pracę, model dostaje polecenie, żeby przerwać i powiedzieć o tym. Na stronach Pirx pracuje w przeglądarce człowieka i niczego w niej nie podmienia | `PirxCore/PageChallenge.swift`, `PirxSession/PageInput.swift` |
| „Patrz, jak to robię” patrzy tylko od początku pokazu do **Gotowe**; zapisuje nazwy przycisków i zawartość pól, bez pól hasła, numerów kart i liter jedna po drugiej, i omija terminal, menedżery haseł oraz zablokowane aplikacje | `PirxSession/Watching.swift`, `Lesson.swift` |
| Nowy plik w folderze uruchamia tylko polecenie, które człowiek sam zapisał; plik o nazwie, która brzmi jak polecenie dla AI, jest pomijany | `PirxBar/FolderWatch.swift` |
| Link `pirx://ask` wypełnia pole i niczego nie uruchamia | `PirxBar/App.swift` |
| Praca w tle zostaje we własnym oknie i karcie | `WindowGuard.swift` |
| Aktualizacja musi mieć podpis zainstalowanej aplikacji i wersję, którą podaje jej wydanie | `PirxBar/Updater.swift` |
| Skrypty: jedna aplikacja, bez powłoki, bez innych aplikacji, bez JavaScriptu; nieznane słowa najpierw pytają, chyba że sama aplikacja ma je na liście nazw rzeczy, a nie poleceń; każda zmiana poza Finderem i dokumentami też pyta | `PirxSession/AppScript.swift` |
| Narzędzia przychodzą przez gniazdo, które może otworzyć tylko ten użytkownik, z żetonem działającego mózgu | `PirxSession/AgentLink.swift` |
| Własny model: tylko HTTPS albo ten Mac, bez przekierowań, klucz w tym samym sejfie | `PirxSession/ApiBrain.swift` |
| Inni agenci są domyślnie wyłączeni; człowiek wybiera, czy tylko czytają, pytają, czy działają same | `PirxSession/AgentTask.swift` |

## Czego nie obiecuje

Chroni przed pomyłkami. To nie piaskownica: program działający jako ten sam użytkownik może to, co ten użytkownik. Dotyczy to też sesji w terminalu z powłoką: nie może odpowiadać na pytania Pirxa, ale mogłaby zapisać plik ustawień Pirxa i w ten sposób pozwolić sobie na aplikację. Płacenie, zamknięcie konta i panele, które należą tylko do Ciebie, pozostają takie nawet wtedy. Tekst na stronie może próbować wydawać polecenia modelowi; model ma odmawiać, a to, czego nie da się cofnąć, nadal wymaga kliknięcia, poza sesją z terminala ustawioną na „Działają same”, gdzie wymagają go tylko płacenie i zamknięcie konta.

Pirx ładuje po nazwie kilka prywatnych funkcji macOS do pracy w tle (`PirxSession/Behind.swift`).

## Zgłaszanie

Użyj prywatnego zgłaszania luk GitHuba w tym repozytorium albo otwórz zgłoszenie bez szczegółów i poproś o prywatny kanał. Najbardziej przydatne zgłoszenia pokazują krok, który wymagał kliknięcia i na nie nie poczekał.
