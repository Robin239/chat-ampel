# Chat-Ampel

Eine Leiste für die Claude-Desktop-App (Code-Tab, macOS): Auf einen Blick, welche deiner Chats auf dich warten, welche gerade arbeiten und welche fertig sind. Dazu ein schwebendes Browserfenster, das du frei verschieben und groß ziehen kannst.

*A side pane for the Claude desktop app showing which chats are waiting for you, working or done, plus a floating browser window. UI in German.*

## Was sie zeigt

- **Wartet auf dich** (●): Chats mit offener Frage oder einer Rückfrage am Ende, mit der Frage als Hinweis.
- **Arbeitet gerade** (◐), **Kein Fortschritt** (○, z. B. Freigabe offen) und **Fertig** (✓, aufklappbar).
- **Offen seit über 3 Tagen**: wartende Chats, die liegen geblieben sind.
- Ein Klick öffnet den Chat. Die Statuszeile meldet, wie viele Chats warten. Aktualisiert alle 15 Sekunden.
- **Browser:** Adresse oder Suchbegriff eingeben, öffnet ein eigenes Fenster, das auf Wunsch vorne bleibt. Auch per `/browser example.com`.

## Installieren

In einer Claude-Code-Sitzung im Terminal:

```
/plugin install chat-ampel --marketplace Robin239/chat-ampel
```

Mit `y` den Marktplatz hinzufügen, dann den Bereich wählen (Benutzer).

Oder in der Shell:

```bash
claude plugin install chat-ampel --marketplace Robin239/chat-ampel
```

In der Desktop-App, wo `/plugin` nicht läuft: auf + neben dem Eingabefeld klicken, dann Plugins, „Add marketplace“ mit `Robin239/chat-ampel`, dann „Add plugin“.

Die Leiste öffnet sich in jedem neuen Chat. Geschlossen holt `/chats` sie zurück.

## Voraussetzungen

- macOS mit der Claude-Desktop-App und `/usr/bin/python3`.
- Für den Browser die Xcode-Kommandozeilenwerkzeuge (`xcode-select --install`). Das Fenster wird beim ersten Öffnen aus `browser/main.swift` gebaut.

## Datenschutz

Die Mod liest nur lokal (Sitzungsdateien der App und das Ende der Verläufe) und sendet nichts. Der Zwischenspeicher liegt unter `~/Library/Caches/chat-ampel/`.

## Selbsttest

```bash
python3 test_status.py
```

## Lizenz

MIT
