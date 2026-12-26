# Dodatki

[In English](../en/add-ons.md)

W zakładce **Dodatki** są trzy rzeczy. Pierwsza pozwala Twojemu AI korzystać z Pirxa. Dwie następne pozwalają Pirxowi korzystać z Twoich usług i działają tylko wtedy, gdy myśli Claude.

## Claude Code i Codex

Twoje AI klika na Macu w trakcie rozmowy. [Jak je podłączyć](inni-agenci.md)

## Connectory z konta Claude

Connector to usługa podłączona do Twojego konta na claude.ai, na przykład Gmail albo Notion. Z nim Pirx szuka w poczcie bez klikania po oknie.

1. Podłącz usługę na claude.ai, w ustawieniach.
2. Konfiguracja › **Dodatki** › Connectory z konta Claude › **Pobierz listę**.
3. Włącz przełącznik przy tych, z których Pirx może korzystać. Na początku wszystkie są wyłączone.

## Własne serwery MCP

Serwer MCP to program, który daje modelowi dostęp do usługi.

1. Konfiguracja › **Dodatki** › Własne serwery MCP › **Dodaj**.
2. Wpisz nazwę oraz adres zaczynający się od `https://` albo polecenie, na przykład `npx pakiet`. Polecenie uruchamia program na tym Macu, więc dodawaj tylko te, którym ufasz.
3. Włącz przełącznik. Nowy serwer jest na początku wyłączony.

## O co pyta

| Dodatek chce | Pytanie |
|---|---|
| coś odczytać | **Zawsze**, **Tylko teraz** albo **Nie** |
| coś zmienić albo wysłać | **Zgoda** albo **Nie**, za każdym razem |

Odczyt, na który pozwalasz przez **Zawsze**, cofniesz w Konfiguracji › **Zgody** › Ze zgodą na stałe.
