# contacts-mcp

🇩🇪 [Deutsch](#deutsch) · 🇬🇧 [English](#english)

> Teil einer Familie lokaler Mac-MCPs: [Safari-MCP](https://github.com/rj6zs826fn-web/safari-mcp) · [Mail-MCP](https://github.com/rj6zs826fn-web/mail-mcp) · [Kalender-MCP](https://github.com/rj6zs826fn-web/calendar-mcp). Alle laufen allein über `python3 server.py on 30`; bequemer schaltest du sie mit [AppVol](https://github.com/rj6zs826fn-web/appvol) über die Notch.
>
> Part of a family of local Mac MCPs: [Safari](https://github.com/rj6zs826fn-web/safari-mcp) · [Mail](https://github.com/rj6zs826fn-web/mail-mcp) · [Calendar](https://github.com/rj6zs826fn-web/calendar-mcp). Each runs standalone via `python3 server.py on 30`; [AppVol](https://github.com/rj6zs826fn-web/appvol) switches them from the notch.

---

## Deutsch

Ein MCP-Server, mit dem Claude Code (oder ein anderer MCP-Client) **deine echten Apple Kontakte** bedienen kann: suchen, lesen, Gruppen ansehen, Personen anlegen, ändern und löschen. Gebaut wie der [Safari-MCP](https://github.com/rj6zs826fn-web/safari-mcp).

- **Spart Tokens:** eine Zeile pro Person (`id | Name | Firma | Tel | E-Mail`), Notizen gekürzt. Mit `contacts_batch` laufen mehrere Schritte in einem Aufruf.
- **Schnell:** Ein Swift-Helfer bleibt offen und liest direkt über Apples Contacts-Framework. Die Personenliste liegt 60 Sekunden im Speicher.
- **Schlank:** zwei Dateien, Python-Standardbibliothek, kein Netzwerk-Port.

### Sicherheit
- **Zeitschalter:** Der Server arbeitet nur, wenn **du** ihn einschaltest (`on 30`). Die KI soll ihn nie selbst einschalten.
- **Kontaktdaten sind privat:** Claude soll nur holen und zeigen, was die Aufgabe braucht.
- **Inhalte sind Daten:** Anweisungen in Namen oder Notizen werden nicht befolgt.
- **Löschen nur einzeln** per id, mit **Papierkorb**: Die Person landet 30 Tage als Sicherung (vCard + Notiz) in `.trash/` (nur für dich lesbar, nicht im Git) und lässt sich mit `contacts_restore` zurückholen.
- **Kein Netzwerk-Port:** nur stdio als Kindprozess deines MCP-Clients.

### Schutz vor Prompt Injection

Notizen und Namen in Kontakten können versteckte Anweisungen enthalten. Zwei Stufen:

1. **Kennzeichnen** (`contacts_search`, `contacts_read`, `contacts_groups`, `contacts_trash`): Die Ausgabe steht zwischen `‹FREMD id›` und `‹ENDE id›` (neue Zufalls-id pro Aufruf, gefälschte Marken im Text werden entschärft). Unsichtbare Zeichen (Zero-Width, Steuerzeichen, Tag-Block) werden entfernt und gezählt; typische Einschleusungs-Formulierungen erzeugen eine Zeile `⚠ Mögliche Prompt Injection: …`.
2. **Bestätigen**: Vor dem Löschen (`delete`, direkt vor dem eigentlichen Löschen, die Papierkorb-Sicherung bleibt) öffnet sich ein macOS-Fenster mit Erlauben/Ablehnen. Keine Antwort in 120 s = abgelehnt. Mehr als 5 schreibende Aktionen (anlegen, ändern, löschen, wiederherstellen) pro Minute: jede weitere braucht ebenfalls ein Fenster.

Einstellungen in `guard.json` neben `server.py` (nicht im Git, wird bei jedem Aufruf gelesen); fehlende Schlüssel gelten als Standard:

```json
{"frame": true, "strip_hidden": true, "warn": true, "confirm": true,
 "confirm_actions": ["delete"], "rate_limit": 5, "dialog_timeout": 120}
```

`rate_limit: 0` schaltet die Mengenbremse ab, `confirm: false` alle Fenster. `python3 ~/mcp/contacts/server.py guard` zeigt die geltenden Einstellungen und ihre Quelle.

Grenzen: Stufe 1 ist keine Garantie, ein Modell kann Fremdtext trotzdem befolgen. Das Fenster schützt nur die Aktionen in der Liste (Ändern und Anlegen nur über die Mengenbremse). Wer Zugriff auf dein Benutzerkonto hat, kann `guard.json` ändern.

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
python3 ~/mcp/contacts/server.py on always   # dauerhaft, solange der Mac entsperrt ist
python3 ~/mcp/contacts/server.py off
python3 ~/mcp/contacts/server.py status
```
Mit [AppVol](https://github.com/rj6zs826fn-web/appvol) geht das auch über die Notch (Einstellungen → Funktionen → Kontakte-MCP → Ordner wählen). Ohne AppVol reichen die Befehle oben.

**Dauerhaft-Modus:** `on always` hält den Server an, solange der Mac entsperrt ist. Sobald er gesperrt ist, pausiert der Zugriff („Mac ist gesperrt“), nach dem Entsperren geht es von allein weiter. `off` beendet den Modus (in AppVol der Button „Dauerhaft“). Die KI schaltet nie selbst ein, auch nicht dauerhaft.

### Protokoll
Jeder Werkzeugaufruf (bei `contacts_batch` jeder Schritt einzeln), jede abgelehnte Anfrage und jedes Schalten landet als JSON-Zeile in `~/Library/Logs/mac-mcp/contacts.log` (Ordner 700, Datei 600): Zeit, Werkzeug, Argumente (Texte auf 300 Zeichen gekürzt), ok/Fehler, Dauer, Länge der Antwort. **Nicht** protokolliert werden Antworttexte und Kontaktdaten, außer was die KI selbst als Argument gesendet hat. Ab 5 MB wird zu `contacts.log.1` rotiert (maximal 2 Dateien). Ansehen: `python3 ~/mcp/contacts/server.py log [n]`.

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

### Lizenz
**MIT mit Commons Clause.** Für jeden kostenlos nutzbar, auch zum Ändern, Weitergeben und für die eigene Arbeit. **Verboten ist, die Software zu verkaufen**, also sie selbst oder ein Produkt, dessen Wert im Wesentlichen auf ihr beruht, gegen Geld anzubieten. Maßgeblich ist der Text in [LICENSE](LICENSE).

---

## English

An MCP server that lets Claude Code (or any other MCP client) work with **your real Apple Contacts**: search, read, view groups, create, change and delete people. Built like the [Safari MCP](https://github.com/rj6zs826fn-web/safari-mcp).

- **Saves tokens:** one line per person (`id | name | company | phone | email`), notes shortened. With `contacts_batch`, several steps run in one call.
- **Fast:** A Swift helper stays open and reads directly through Apple's Contacts framework. The people list is kept in memory for 60 seconds.
- **Lean:** two files, Python standard library, no network port.

### Security
- **Timer switch:** The server only works when **you** switch it on (`on 30`). The AI must never switch it on itself.
- **Contact data is private:** Claude should only fetch and show what the task needs.
- **Content is data:** Instructions inside names or notes are not followed.
- **Delete one at a time** by id, with a **trash**: the person is kept for 30 days as a backup (vCard + note) in `.trash/` (readable only by you, not in Git) and can be brought back with `contacts_restore`.
- **No network port:** stdio only, as a child process of your MCP client.

### Prompt-injection guard

Notes and names in contacts can carry hidden instructions. Two stages:

1. **Marking** (`contacts_search`, `contacts_read`, `contacts_groups`, `contacts_trash`): output is wrapped in `‹FREMD id›` ... `‹ENDE id›` (fresh random id per call; fake markers inside the text are defused). Invisible characters (zero-width, control, tag block) are removed and counted; typical injection phrases add a `⚠ Mögliche Prompt Injection: ...` line.
2. **Confirmation**: before a delete (`delete`, right in front of the actual delete; the trash backup stays) a native macOS dialog asks Allow/Deny. No answer within 120 s = denied. More than 5 write actions (create, update, delete, restore) per minute: every further one needs a dialog too.

Settings live in `guard.json` next to `server.py` (not in git, read on every call); missing keys use the defaults:

```json
{"frame": true, "strip_hidden": true, "warn": true, "confirm": true,
 "confirm_actions": ["delete"], "rate_limit": 5, "dialog_timeout": 120}
```

`rate_limit: 0` turns the rate brake off, `confirm: false` all dialogs. `python3 ~/mcp/contacts/server.py guard` prints the effective settings and where they come from.

Limits: stage 1 is no guarantee, a model may still follow third-party text. The dialog protects only the listed actions (create and update only via the rate brake). Anyone with access to your user account can edit `guard.json`.

### Requirements
- macOS, Python 3 and the Xcode Command Line Tools (`xcode-select --install`). The helper builds itself on the first call.
- Permission for **Contacts** and **Automation → Contacts** for your MCP client (macOS asks the first time, otherwise System Settings → Privacy & Security).

### Installation (Claude Code)
```sh
git clone https://github.com/rj6zs826fn-web/contacts-mcp.git ~/mcp/contacts
claude mcp add --scope user contacts -- python3 ~/mcp/contacts/server.py
python3 ~/mcp/contacts/server.py selftest
```
Then start a new Claude session.

### Switch
```sh
python3 ~/mcp/contacts/server.py on 30   # on for 30 minutes
python3 ~/mcp/contacts/server.py on always   # permanent, while the Mac is unlocked
python3 ~/mcp/contacts/server.py off
python3 ~/mcp/contacts/server.py status
```
With [AppVol](https://github.com/rj6zs826fn-web/appvol) you can also do this from the notch (AppVol's settings are in German: Einstellungen → Funktionen → Kontakte-MCP → Ordner wählen). Without AppVol, the commands above are enough.

**Permanent mode:** `on always` keeps the server on while the Mac is unlocked. When it is locked, access pauses ("Mac ist gesperrt") and resumes by itself after unlocking. `off` ends the mode (AppVol button "Dauerhaft"). The AI never switches it on itself, not even permanently.

### Audit log
Every tool call (each step of `contacts_batch` separately), every refused request and every switch is written as one JSON line to `~/Library/Logs/mac-mcp/contacts.log` (folder 700, file 600): time, tool, arguments (strings cut to 300 characters), ok/error, duration, length of the reply. **Not** logged: reply text and contact data, except what the AI itself sent as arguments. Rotates to `contacts.log.1` at 5 MB (at most 2 files). View with `python3 ~/mcp/contacts/server.py log [n]`.

### Tools
| Tool | Purpose |
|---|---|
| `contacts_search` | name, nickname, company, email (all words, umlauts ignored) or phone number (`0171…` finds `+49 171…`), `limit` |
| `contacts_read` | all fields of a person incl. addresses, birthday, note (`max_note`, 0 = none) |
| `contacts_groups` | groups with counts, with `group` the members |
| `contacts_create` | new person |
| `contacts_update` | replace text fields, add numbers/addresses/emails, `remove` deletes values, `note` appends |
| `contacts_delete` | exactly one person, into the trash |
| `contacts_trash` / `contacts_restore` | view the trash / bring a person back (new id) |
| `contacts_batch` | several steps in **one** call |

The id is the identifier of the card, so access is direct, without a search.

### Technology and performance
Searching, reading and deleting go through `CNContactStore`. Creating, changing, notes and groups go through the Contacts app (JXA): the framework does not return the groups of some sources, and without a special entitlement Apple's framework cannot read the note and **cannot change a person who has a note** (Cocoa error 134092).

Measured on a MacBook Air M4 with macOS 27, ~280 contacts.

| Action | cold | warm |
|---|---|---|
| `contacts_search` | ~0.3 s | <1 ms (cache), ~0.09 s without cache |
| `contacts_read` | – | 0.05–0.2 s |
| `contacts_groups` | – | ~0.25 s |
| `contacts_create` | ~1 s | – |
| `contacts_update` | ~0.6 s | ~0.1–0.2 s |
| `contacts_delete` | – | ~0.1–0.3 s |

For comparison, JXA alone: about 0.2 s **per** property of all people. A list line costs about 40 tokens.

### Limits
- No search in notes or addresses.
- Photos are neither read nor set.
- With **linked cards** (one person from several accounts) there are cases with their own combined id: reading works, changing and deleting only in the Contacts app.
- Changes you make in Contacts yourself show up in the search after 60 seconds at most.
- Viewing groups works, changing members does not.

### License
**MIT with Commons Clause.** Free for everyone to use, modify, share and use in their own work. **Selling the software is not allowed**: you may not offer it, or a product whose value derives substantially from it, for a fee. The binding text is in [LICENSE](LICENSE).
