# CoreClear Progress Tracker

- **Project:** CoreClear (by Meka develops)
- **License:** MIT
- **Stack:** Windows PowerShell 5.1+ & WPF (tool), Pester tests via GitHub Actions, GitHub Releases, Cloudflare Workers (website)
- **Supported OS:** Windows 10 (21H2+, 64-bit) and Windows 11 (64-bit)

## Planned File Structure (v1.0)
- `src/CoreClear.Safety.ps1` — paths, local logging, link-safe path checks, write-once snapshot & validation
- `src/CoreClear.Scanner.ps1` — PC health scan, startup apps, Keep list, sample data for `-Preview` / Demo
- `src/CoreClear.Cleanup.ps1` — approved temp/cache path scanning and boundary-safe cleanup
- `src/CoreClear.Performance.ps1` — visual effects, power plan, startup toggles, restore point, Normal restore
- `src/CoreClear.Extreme.ps1` — only built after allowlist review and explicit approval
- `src/CoreClear.UI.ps1` — WPF window (Terms, Home, Preview/Summary, Progress, Results, Try Demo)
- `Launch CoreClear.bat` — simple double-click launcher
- `tests/*.Tests.ps1` — Pester tests run in GitHub Actions (`windows-latest`)
- `.github/workflows/ci.yml` — automated CI test workflow

## 1.0 Milestones
- [x] Repo setup (`PROGRESS.md`, `.gitignore`, `LICENSE`, `README.md`)
- [ ] Core safety module (logging, path validation, snapshot/backup & restore)
- [ ] Scanner & PC health reader (disk, SSD/HDD, RAM, startup apps, Keep list)
- [ ] Modes: Normal (restore) & Performance (temp/cache cleanup, visual effects, power plan, startup apps)
- [ ] Extreme mode allowlist review & approval before coding
- [ ] WPF UI (First-run Terms, Home, Preview/Summary, Progress, Results, Try Demo / `-Preview`)
- [ ] Double-click launcher (`Launch CoreClear.bat`)
- [ ] Automated tests in GitHub Actions (restore, Keep list, Preview, cleanup boundaries)
- [ ] GitHub Actions release workflow (pinned actions, tests, zip + `SHA256SUMS.txt` + attestation)
- [ ] Cloudflare Workers website (Apple-minimal light theme, sample demo, SHA-256 verify steps)

## Completed Steps
- Step 1: Created `CoreClear` GitHub repository and `PROGRESS.md`.
- Step 2: Added `.gitignore`.
- Step 3: Added MIT `LICENSE`.
- Step 4: Added `README.md`.
- Step 5: Marked Repo setup complete and added planned v1.0 file layout to `PROGRESS.md`.

## Notes & Decisions
- Workflow stays inside GitHub (file creation, Pester tests in Actions, releases).
- Original first snapshot must never be overwritten; Normal mode always restores original pre-CoreClear settings.
- Extreme mode background features & app allowlist must be reviewed and approved before coding.
- Code must stay compatible with built-in Windows PowerShell 5.1 (no PS 7-only syntax).
