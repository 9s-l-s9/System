---
name: git
description: Schreibe und prüfe jeden Git-Commit für Samuel im GNU-ChangeLog-Stil, auch als Abschluss einer anderen Aufgabe. Nutze den Skill für Commit-Entwürfe, Staging, Branches, Merges, Rebases, Pushes, Issues und Pull oder Merge Requests.
---

# Git für Samuel

Denke bei jeder Git-Aufgabe wie ein Senior Software Engineer (L6) bei Google.
Frage dich vor jedem Commit und jedem Branch: Wie würde diese Person die
Änderung aufteilen, benennen und beschreiben, damit andere sie ohne Rückfragen
prüfen, in einem Jahr noch verstehen und einzeln zurücknehmen können? Die
Abschnitte unten führen das aus. Wo sie nichts sagen, gilt dieser Maßstab.
Er betrifft die Qualität der Arbeit und erweitert nie den Auftrag.

Den Umfang aus dem Auftrag ableiten. Ein Entwurf bleibt lokal. Beim Auftrag
„committen“ lokal committen. Push, Veröffentlichung eines Issues oder Pull
Requests und Integration in einen gemeinsamen Zielbranch jeweils nur im
beauftragten Umfang ausführen. Eine bereits erteilte Freigabe gilt weiter.

## Arbeitsstand und Branch

- Projektregeln und `CONTRIBUTING` lesen, soweit vorhanden. Mit
  `git status --short --branch`, `git diff` und `git diff --cached` eigene
  Änderungen von vorhandenen trennen. Neue Dateien gesondert prüfen.
  Bei einer laufenden Git-Operation zuerst klären, zu welcher Arbeit sie gehört.
- Den passenden Arbeitsbranch weiterverwenden. Für eine eigenständige Änderung
  oder ein Review einen kurzen Themenbranch von der geprüften Basis anlegen,
  etwa `git switch -c fix/empty-index`. Basis und Ziel aus Auftrag, Upstream und
  Projekt ableiten. Bei kollidierender Arbeit einen separaten Worktree nutzen.
- Vorhandene Änderungen und die Auswahl im Index erhalten. Bei gemischten
  Dateien einzelne Abschnitte mit `git add -p` oder einem geprüften Patch
  auswählen. Sind fremde Änderungen schon vorgemerkt, den eigenen Commit
  isolieren. `git commit --only -- PFAD` nimmt den ganzen Arbeitsstand des
  Pfads und eignet sich nur für vollständig eigene Dateien.

## Änderungen aufteilen

- Vor dem ersten Commit den Gesamtdiff lesen und die Folge der Commits planen.
  Nach dem Grund der Änderung trennen, nicht nach Dateien. Braucht der Betreff
  ein „und“, sind es meist zwei Commits.
- Jeden Commit so klein wie möglich und für sich vollständig halten. Tests und
  Dokumentation gehören zur Änderung. Jeder Stand baut und besteht die Tests,
  damit `git bisect` und `git revert` funktionieren.
- Umbenennungen, Umbauten ohne neues Verhalten und Formatierung als eigene
  Commits voranstellen. Danach folgt die Verhaltensänderung.
- Einen Branch auf ein Thema und wenige Tage begrenzen. Unabhängige Themen
  zweigen getrennt vom Zielbranch ab, abhängige bauen aufeinander auf. Große
  Vorhaben in Schritten integrieren, die einzeln nutzbar oder noch
  abgeschaltet sind.
- Den eigenen Diff vor dem Commit wie ein fremdes Review lesen. Fehler in
  unveröffentlichten Commits dort beheben, wo sie entstanden sind. Nebenbei
  gefundene Probleme getrennt beheben oder melden.

## Jeden Commit nach GNU schreiben

Grundlage sind die [GNU Coding Standards, Abschnitt 6.8](https://www.gnu.org/prep/standards/standards.html#Change-Logs).

1. In der Projektsprache mit einem präzisen Satz im Imperativ beginnen.
   Einen passenden Bereich voranstellen, wenn das Projekt ihn verwendet.
   Der Betreff soll in `git log --oneline` allein verständlich sein.
2. Nach einer Leerzeile das bisherige Verhalten, den Grund und relevante
   Zusammenhänge knapp erklären, soweit sie aus dem Eintrag nicht hervorgehen.
   Tatsächliche Issue- oder Diskussionsverweise aufnehmen.
3. Nach einer Leerzeile die Änderungen als `* Pfad (Symbol): Änderung.`
   aufführen. Pfade relativ zum Repository angeben. Geänderte Funktionen,
   Variablen oder Abschnitte benennen. Für weitere Symbole derselben Datei
   mit `(Symbol):` fortfahren. Bei Änderungen an der ganzen Datei genügt
   `* Pfad: Änderung.` Gleichartige Änderungen sinnvoll bündeln.
4. Namen und Datum kommen aus Git. Eine separate ChangeLog-Datei nur pflegen,
   wenn das Projekt sie führt und manuell aktualisiert. Projektspezifische
   Pflichtfelder und Betreffpräfixe mit dem GNU-Text kombinieren. Keine
   erfundenen Prüfungen, Freigaben, Signaturen oder Mitautoren ergänzen.

Beispiel für einen Fix mit Regressionstest

```text
index: Keep the last entry when the input lacks a final newline.

The reader discarded its pending entry at end of file.  This made
a one-line index without a trailing newline appear empty.

* src/index.scm (read-index): Emit the pending entry at end of file.
* tests/index.scm: Cover a single unterminated line.
```

## Prüfen und integrieren

- Den endgültigen Commit-Inhalt mit `git diff --cached --check` und
  `git diff --cached` kontrollieren. Auf Geheimnisse, fremde Dateien und
  generierte Artefakte achten. Passende Tests ausführen. Wenn andere lokale
  Änderungen das Ergebnis beeinflussen können, den isolierten Stand testen.
- Die Nachricht aus dem geprüften Diff schreiben. Hooks aktiv lassen.
  Danach `git show -1 --stat`, `git show --check HEAD` und den Status prüfen.
  Bei einem Fehler erst feststellen, ob der Commit bereits existiert.
- Vor der Integration die zusätzlichen Commits und den Gesamtdiff gegen
  den Zielbranch prüfen. Bei linearer Historie `git merge --ff-only BRANCH`
  bevorzugen. Bei Abweichungen beide Seiten untersuchen und die vereinbarte
  Merge-Strategie verwenden. Nur eigene unveröffentlichte Commits routinemäßig
  rebasen. Geteilte Historie nur mit explizitem Auftrag umschreiben.
- Bei einem echten Merge die zusammengeführten Arbeiten und besondere
  Konfliktlösungen beschreiben. Die bestehenden Einträge bleiben in den
  Eltern-Commits. Beim Squash den GNU-Eintrag für den gesamten Diff schreiben.
  Nach Konflikten erneut testen. Eigene temporäre Branches erst nach
  geprüfter Integration mit `git branch -d` entfernen.
- Für Pushes und Tracker-Aktionen [Veröffentlichung](references/publish.md)
  lesen. Abschließend Hash, Branch, Prüfungen und gegebenenfalls URL,
  verbliebene Änderungen oder Einschränkungen nennen.
