# Push, Issues und Reviews

## Ziel und Reichweite

Remote, Eigentümer, Fork, Zielbranch und den tatsächlich verwendeten Tracker
prüfen. Ein Repository kann seinen Tracker auf einem anderen Dienst führen.
Vor einem Push die ausgehenden Commits und Tags prüfen. Insbesondere kann
ein neuer Themenbranch ältere, bisher lokale Commits mitbringen.

Samuels Git-Konfiguration kann beim Abruf mehrere Remotes aktualisieren und
Tags löschen sowie beim Push annotierte Tags mitnehmen. Für eine einzelne
Branch-Aktualisierung Remote und Branch ausdrücklich angeben. Beispiel für
einen Arbeitsbranch, dessen Änderungen gegen `origin/main` geprüft werden

```sh
git fetch --no-prune --no-tags origin main
git log --oneline origin/main..HEAD
git diff --stat origin/main...HEAD
git push --dry-run --no-follow-tags origin HEAD:refs/heads/fix/empty-index
```

Vor dem echten Push Ziel und Vorschau abgleichen. Nur für den beauftragten
Push `--dry-run` weglassen. Bei Ablehnung die Abweichung untersuchen.
Bei einem ausdrücklich vereinbarten Ersetzen eines Remote-Branches
`--force-with-lease=REF:ERWARTETER_HASH` an den geprüften Stand binden.

## Issues anlegen

1. Projektvorlage und Meldeweg prüfen. Offene und geschlossene Issues
   sowie zugehörige Pull Requests nach Symptom, Komponente und markanter
   Fehlermeldung durchsuchen. Bei einem Treffer die Versionsstände und
   Reproduktion vergleichen. Ein passendes Issue verlinken und nur im
   vereinbarten Umfang ergänzen.
2. Im Titel Komponente und beobachtbares Problem nennen. Bei Fehlern
   Umgebung, Version, minimale Reproduktion, Soll, Ist und Auswirkung
   festhalten. Belege von Vermutungen trennen. Für Wünsche Ziel,
   Anwendungsfall und überprüfbare Erfolgskriterien beschreiben.
3. Sensible Daten aus Logs entfernen. Vertrauliche Sicherheitsmeldungen
   über den vorgesehenen privaten Kanal behandeln. Nur passende vorhandene
   Labels verwenden. Zuweisungen und Fristen aus dem Auftrag übernehmen.
4. Nach dem Anlegen URL und Inhalt prüfen. Bei unklarer Rückmeldung vor
   jedem erneuten Versuch nach dem Titel suchen. Bei fehlendem Zugriff
   den fertigen Entwurf und das genaue Hindernis zurückgeben.

Für GitHub mit `gh` können Suche und Veröffentlichung getrennt erfolgen.
Die Variablen stehen für das geprüfte Repository, die Suchbegriffe, den
Titel und die lokale Datei mit dem fertigen Text.

```sh
gh issue list --repo "$repo" --state all --search "$query"
gh pr list --repo "$repo" --state all --search "$query"
```

Nur für ein beauftragtes neues Issue ohne passenden Treffer

```sh
gh issue create --repo "$repo" --title "$title" --body-file "$body_file"
```

## Pull und Merge Requests

Bestehende Anfragen für Quell- und Zielbranch prüfen. Dem Projektablauf
folgen und im Text Problem, Änderung, Testnachweise und offene Risiken
nennen. Für reine Verweise `Refs #42` verwenden. Automatisches Schließen
nur bei vollständiger Lösung und beabsichtigtem Abschluss im richtigen
Tracker auslösen. Vor dem Merge Freigaben, Prüfungen und den aktuellen
Commit mit dem geprüften Stand vergleichen. Anschließend den tatsächlichen
Status und die URL melden.
