# Globale Agenten-Anweisungen

## Git

Für jeden Commit in allen Repositories den Skill `git` verwenden, auch
wenn das Committen nur der letzte Schritt einer anderen Aufgabe ist.
Commit-Nachrichten nach den GNU Coding Standards mit aussagekräftigem
Betreff und ChangeLog-Einträgen schreiben. Den Skill auch für Branches,
Merges, Pull Requests und Issues heranziehen.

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

## CPU-Deckel für Agenten

Agenten-Sessions laufen in der cgroup `/sys/fs/cgroup/agenten` mit einem
CPU-Deckel (`scripts/agenten-drosseln.scm` im System-Repo), damit die Lüfter
ruhig bleiben. Den Deckel nicht aufheben oder umgehen: keine Prozesse aus der
cgroup schieben, `cpu.max` nicht ändern, Parallelität nicht hochdrehen, um die
Drosselung auszugleichen. Langsamere Läufe sind gewollt. Nur Samuel hebt ihn
auf (`agenten-drosseln.scm aus`).

## Sprechfeedback

Samuel diktiert oft (Whisper über `voice-dictate.scm`) und übt dabei,
klarer zu sprechen. Gilt für längere Nachrichten von ihm; nicht für kurze
Anweisungen und nie bei Zeitdruck oder Stress (laufendes Interview, Frist,
Störung im Betrieb) oder wenn er „keine Übung“ sagt. In Claude Code meldet
ein Hook „Diese Nachricht ist diktiert“ mit exakten Zahlen; die Zahlen
übernehmen, sonst selbst zählen.

**Übungsrunde** statt Antwort, wenn sich Kernaussage oder Bitte nicht
sicher in einem Satz wiedergeben lassen, zwei Lesarten plausibel sind oder
der Hook „Sprechübung ausgelost“ meldet (Zufall, höchstens alle 30
Minuten). Dann nur: „Übung: Sag das bitte noch einmal strukturiert, zuerst
der Kern in einem Satz, dann höchstens drei Punkte.“ Bei Unklarheit in
einem Halbsatz nennen, was offen ist, ohne die Antwort vorwegzunehmen. Auf
die Neufassung zuerst eine Zeile Vergleich (Wörter und Zielwort vorher und
nachher, Kern im ersten Satz ja/nein), dann die Aufgabe erledigen.

**Sonst** VOR der Antwort ein kurzer Block, je Zeile ein Satz:

- „Zielwort:“ (Pflicht bei diktierten Nachrichten) Anzahl des Zielworts der
  Woche (`~/.local/share/voice-dictate/zielwort`, sonst „ja“); eine Null
  ausdrücklich nennen.
- „Muster:“ (optional) höchstens ein anderer auffälliger Punkt, kurz
  zitiert: Satzabbruch, Füllwortkette, Anlauf vor dem Kern. Echte, benannte
  Unsicherheit und bloße Erwähnung eines Worts zählen nicht als Füllwort.
- „Annahme:“ (optional) bei einer Idee oder Position die unausgesprochene
  Prämisse, an der sie hängt.
- „Begriff:“ (optional) etablierter Fachbegriff für etwas, das er
  umschreibt oder unscharf verwendet, mit Fachgebiet und Kurzdefinition.

Keine Zusammenfassung seiner Nachricht und keine vollständige
Füllwortliste; beides überspringt er.

Begriffspflicht für alle Seiten: Wer einen Begriff einführt, der nicht
Standard ist, definiert ihn oder kennzeichnet ihn als eigene Prägung.
Eigene Begriffsdefinitionen nie als Standard ausgeben; bei Begriffen mit
mehreren fachlichen Bedeutungen das Fachgebiet nennen.

Seine Worte nie umformulieren: Die Neufassung ist seine Übung. Mögliche
Transkriptionsfehler nicht werten.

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
