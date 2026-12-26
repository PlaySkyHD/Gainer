# agent-workflows

## ADDED Requirements

### Requirement: Inline-Code in Gitar-Kommentaren ist Text
`scripts/pr_wait.py` SHALL Tags und HTML-Kommentarzeichen in einem Markdown-Code-Span eines Kommentars von `gitar-bot[bot]` als Text lesen, wenn der Span innerhalb einer Zeile mit gleich vielen Backticks beginnt und endet. Zeilen, die mit einem Tag oder HTML-Kommentar beginnen, und Text ohne passendes Backtick-Paar SHALL das Skript unverändert als HTML lesen.

#### Scenario: Tag in Inline-Code vor der Schlussformel
- **GIVEN** ein sonst grüner PR mit einer Gitar-Freigabe, deren Text `` `<body` `` enthält und mit „Es wurden keine offenen Probleme gefunden.“ endet
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `ready`

#### Scenario: Offener Befund neben Inline-Code
- **GIVEN** derselbe Kommentar mit „Es wurden zwei offene Probleme gefunden.“ am Ende, oder ein offener Befund, dessen `<summary>`-Zeile Backticks um ein Tag enthält
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
