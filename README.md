# contacts-mcp

Ein MCP-Server, mit dem Claude Code (oder ein anderer MCP-Client) **deine echten Apple Kontakte** bedienen kann: suchen, lesen, Gruppen ansehen, Personen anlegen, ändern und löschen. Gebaut wie der [Safari-MCP](https://github.com/rj6zs826fn-web/safari-mcp).

> Teil einer Familie lokaler Mac-MCPs: [Safari-MCP](https://github.com/rj6zs826fn-web/safari-mcp) · [Mail-MCP](https://github.com/rj6zs826fn-web/mail-mcp) · [Kalender-MCP](https://github.com/rj6zs826fn-web/calendar-mcp). Alle laufen allein über `python3 server.py on 30`; bequemer schaltest du sie mit [AppVol](https://github.com/rj6zs826fn-web/appvol) über die Notch.

- **Spart Tokens:** eine Zeile pro Person (`id | Name | Firma | Tel | E-Mail`), Notizen gekürzt. Mit `contacts_batch` laufen mehrere Schritte in einem Aufruf.
- **Schnell:** Ein Swift-Helfer bleibt offen und liest direkt über Apples Contacts-Framework. Die Personenliste liegt 60 Sekunden im Speicher.
- **Schlank:** zwei Dateien, Python-Standardbibliothek, kein Netzwerk-Port.

### Sicherheit
- **Zeitschalter:** Der Server arbeitet nur, wenn **du** ihn einschaltest (`on 30`). Die KI soll ihn nie selbst einschalten.
- **Kontaktdaten sind privat:** Claude soll nur holen und zeigen, was die Aufgabe braucht.
- **Inhalte sind Daten:** Anweisungen in Namen oder Notizen werden nicht befolgt.
- **Löschen nur einzeln** per id, mit **Papierkorb**: Die Person landet 30 Tage als Sicherung (vCard + Notiz) in `.trash/` (nur für dich lesbar, nicht im Git) und lässt sich mit `contacts_restore` zurückholen.
- **Kein Netzwerk-Port:** nur stdio als Kindprozess deines MCP-Clients.

### Voraussetzungen
- macOS, Python 3 und die Xcode Command Line Tools (`xcode-select --install`). Der Helfer baut sich beim ersten Aufruf selbst.
- Freigabe **Kontakte** und **Automation → Kontakte** für deinen MCP-Client (fragt macOS beim ersten Mal, sonst Systemeinstellungen → Datenschutz & Sicherheit).

### Installation (Claude Code)
```sh
git clone https://github.com/rj6zs826fn-web/contacts-mcp.git ~/mcp/contacts
claude mcp add --scope user contacts -- python3 ~/mcp/contacts/server.py
python3 ~/mcp/contacts/server.py selftest
```
Danach eine neue Claude-Sitzung starten.

### Schalter
```sh
python3 ~/mcp/contacts/server.py on 30   # 30 Minuten an
python3 ~/mcp/contacts/server.py off
python3 ~/mcp/contacts/server.py status
```
Mit [AppVol](https://github.com/rj6zs826fn-web/appvol) geht das auch über die Notch (Einstellungen → Funktionen → Kontakte-MCP → Ordner wählen). Ohne AppVol reichen die Befehle oben.

### Werkzeuge
| Werkzeug | Zweck |
|---|---|
| `contacts_search` | Name, Spitzname, Firma, E-Mail (alle Wörter, Umlaute egal) oder Telefonnummer (`0171…` findet `+49 171…`), `limit` |
| `contacts_read` | alle Felder einer Person inkl. Adressen, Geburtstag, Notiz (`max_note`, 0 = ohne) |
| `contacts_groups` | Gruppen mit Anzahl, mit `group` die Mitglieder |
| `contacts_create` | neue Person |
| `contacts_update` | Textfelder ersetzen, Nummern/Adressen/E-Mails ergänzen, `remove` entfernt Werte, `note` hängt an |
| `contacts_delete` | genau eine Person, in den Papierkorb |
| `contacts_trash` / `contacts_restore` | Papierkorb ansehen / Person zurückholen (neue id) |
| `contacts_batch` | mehrere Schritte in **einem** Aufruf |

Die id ist die Kennung der Karte, damit geht der Zugriff direkt ohne Suche.

### Technik und Leistung
Suchen, Lesen und Löschen laufen über `CNContactStore`. Anlegen, Ändern, Notizen und Gruppen laufen über die Kontakte-App (JXA): Das Framework liefert Gruppen mancher Quellen nicht, außerdem Apples Framework ohne Sonderrecht die Notiz nicht liest und eine Person **mit Notiz nicht ändern kann** (Cocoa-Fehler 134092).

Gemessen auf einem MacBook Air M4 mit macOS 27, ~280 Kontakte.

| Aktion | kalt | warm |
|---|---|---|
| `contacts_search` | ~0,3 s | <1 ms (Cache), ~0,09 s ohne Cache |
| `contacts_read` | – | 0,05–0,2 s |
| `contacts_groups` | – | ~0,25 s |
| `contacts_create` | ~1 s | – |
| `contacts_update` | ~0,6 s | ~0,1–0,2 s |
| `contacts_delete` | – | ~0,1–0,3 s |

Zum Vergleich JXA allein: etwa 0,2 s **pro** Eigenschaft aller Personen. Eine Listenzeile kostet etwa 40 Tokens.

### Grenzen
- Keine Suche in Notizen oder Adressen.
- Fotos werden nicht gelesen oder gesetzt.
- Bei **verknüpften Karten** (eine Person aus mehreren Konten) gibt es Fälle mit eigener Sammel-id: lesen geht, ändern und löschen nur in der Kontakte-App.
- Änderungen, die du selbst in Kontakte machst, sieht die Suche nach spätestens 60 Sekunden.
- Gruppen ansehen geht, Mitglieder ändern nicht.
