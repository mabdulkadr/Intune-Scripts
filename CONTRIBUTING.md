# Contributing

Thanks for your interest in improving this project.

## Opening an issue

- Open issues at [github.com/mabdulkadr/Intune-Scripts/issues](https://github.com/mabdulkadr/Intune-Scripts/issues).
- Include steps to reproduce, expected vs. actual behaviour, and your Windows and PowerShell versions.

## Code style

- **Windows PowerShell 5.1** compatible code only — no PowerShell 7-only syntax (`??`, ternary, `-Parallel`, ...).
- English comments only, and **no emoji in scripts**.
- Keep the canonical script header (`.SYNOPSIS` / `.DESCRIPTION`), `param()` block, error handling and logging pattern already used in this repository.
- Scripts must parse cleanly: CI runs the PowerShell parser (`[System.Management.Automation.Language.Parser]::ParseFile`) on every push and pull request — make sure your change passes it before pushing.

## Pull requests

- One topic per pull request, with a short description of what changed and why.
- Update the README and [CHANGELOG.md](CHANGELOG.md) when behaviour changes.
