# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| `1.0.x` | Yes |
| `< 1.0` | Best-effort |

## Privacy & Offline Guarantee

- DevDeck executes 100% locally with **zero telemetry, analytics, or ads**.
- Network requests occur **only** when explicitly triggered by DocPeek (MDN/DevDocs fetch when not offline) or when the user opts into `check_updates: true` in global config.
- Destructive operations (killing critical system processes, `git reset --hard`, force push) require explicit confirmation.

## Reporting a Vulnerability

Please open a private security advisory on GitHub (`https://github.com/hyyboyamaan/devdeck/security/advisories/new`) with reproduction steps and affected module/version. Do not disclose unpatched vulnerabilities in public issues.
