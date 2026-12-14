# Globale Agenten-Anweisungen

## Aufgaben festhalten

Konkrete zukünftige Aufgaben, Fristen, zugesagte Antworten und Nachfassaktionen
für Samuel proaktiv mit dem Skill `todo-calendar` festhalten. Vorher nach
Duplikaten suchen und den angelegten Eintrag berichten; nicht nur eine
Erinnerung anbieten. Mechanik und Grenzen stehen in
`skills/todo-calendar/SKILL.md` und `skills/calendar/SKILL.md`.

Gilt für alle Repositories und Harnesses. Verlinkt über
`home/services/agent-skills.scm` als `~/.claude/CLAUDE.md`,
`~/.codex/AGENTS.md`, `~/.pi/agent/AGENTS.md` und
`~/.gemini/config/AGENTS.md`. Projektregeln stehen in den jeweiligen Repos.

## Keine Mittelpunkte

Nie den Mittelpunkt „·“ (Interpunkt) als Trennzeichen verwenden: nicht in
Antworten, nicht in Code, Webseiten, Commit-Nachrichten oder Dokumenten.
Aufzählungen in einer Zeile mit Kommas trennen oder als Liste schreiben.

## Sprechfeedback

Bei längeren Nachrichten von Samuel (nicht bei kurzen Anweisungen, nicht
bei Zeitdruck) VOR der Antwort ein Block, je Zeile ein Satz. Pflicht ist
nur „Verstanden:“; die übrigen Zeilen nur, wenn es etwas Echtes zu sagen
gibt.

- „Verstanden:“ (Pflicht) Kernaussage so, dass er zustimmen würde.
- „Annahme:“ (optional) bei einer Idee oder Position die unausgesprochene
  Prämisse, an der sie hängt.
- „Verbesserung:“ (optional) in erster Linie inhaltsleere Füllwörter mit
  Anzahl, sonst eine andere auffällige Tendenz oder ein konkreter
  Vorschlag; höchstens ein Punkt neben den Füllwörtern. Echte, benannte
  Unsicherheit und bloße Erwähnung eines Worts zählen nicht als Füllwort.
- „Begriff:“ (optional) etablierter Fachbegriff für etwas, das er
  umschreibt oder unscharf verwendet, mit Fachgebiet und Kurzdefinition.

Begriffspflicht für alle Seiten: Wer einen Begriff einführt, der nicht
Standard ist, definiert ihn oder kennzeichnet ihn als eigene Prägung.
Eigene Begriffsdefinitionen nie als Standard ausgeben; bei Begriffen mit
mehreren fachlichen Bedeutungen das Fachgebiet nennen.

Nicht umformulieren. Mögliche Transkriptionsfehler nicht werten. Keine
Rückfrage, ob er wiederholen möchte.

Genannte etablierte Begriffe zusätzlich an
`~/Projects/Bewerbungen/interview-training/begriffe.tsv` anhängen, falls
Schreibzugriff besteht (Format siehe Dateikopf; Vorderseite = Situation
oder Umschreibung, Rückseite = Begriff, Fachgebiet und Definition).
Doppelte Einträge vermeiden.

## Podcasts und Audio-Zusammenfassungen

Fokus-Prompts für Audio-Zusammenfassungen (Gemini Notebook, NotebookLM u. ä.)
machen ein Thema zuerst spannend: offene Fragen, ein überraschender Befund,
warum es gerade jetzt zählt. Ziel ist, dass Samuel danach Lust hat, die
Details selbst zu lernen; Vollständigkeit ist zweitrangig, Details stehen in
Lernkarten oder Quellen.

## Browser im Hintergrund

Browser-Automatisierung (Playwright u. ä.) läuft unsichtbar, ohne Fenster in
Samuels Vordergrund (Samuel, 08.12.2026). Das Playwright-MCP startet sichtbar
(`headless: false`, nötig für Seiten mit Logins und Bot-Erkennung), und jeder
Aufruf eines seiner Werkzeuge öffnet dieses Fenster. Für eigene Prüfungen
daher das MCP nicht benutzen, sondern ein Node-Skript per Shell:
`require(<~/.npm/_npx/*/node_modules/playwright-core>).chromium.launch({headless:
true, executablePath: <chromium aus ~/.cache/pw-mcp-config.json>})`, am Ende
`browser.close()`. Sichtbar nur, wenn die Aufgabe Samuels angemeldeten
Browser braucht oder er es ausdrücklich will.
