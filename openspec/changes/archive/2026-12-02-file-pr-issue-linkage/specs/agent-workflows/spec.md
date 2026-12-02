## ADDED Requirements

### Requirement: Issue-Verknüpfung bei PRs außerhalb der Issue-Delivery
file-pr SHALL vor dem Anlegen eines PRs gegen `main` ein zugeordnetes Issue sicherstellen und es nach dem Anlegen manuell über den Helfer `issue_linkage.py link` verknüpfen. Fehlt ein Issue, SHALL file-pr es zuerst über create-issue anlegen.

#### Scenario: Eigenständiger PR ohne Issue
- **GIVEN** ein PR-Auftrag außerhalb der Issue-Delivery ohne zugeordnetes Issue
- **WHEN** file-pr den PR anlegt
- **THEN** legt es zuvor ein Issue über create-issue an, verweist mit `Issue: #<n>` im Body darauf und verknüpft es danach manuell, sodass der Check `Issue linkage` ohne zusätzliche CI-Runde für ein nachträgliches Issue besteht.
