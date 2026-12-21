# CoreClear Progress Tracker

- **Project:** CoreClear (by Meka develops)
- **License:** MIT
- **Stack:** Windows PowerShell 5.1+ & WPF (tool), Pester tests via GitHub Actions, GitHub Releases, Cloudflare Workers (website)
- **Supported OS:** Windows 10 (21H2+, 64-bit) and Windows 11 (64-bit)

## 1.0 Milestones
- [ ] Repo setup (`PROGRESS.md`, `.gitignore`, `LICENSE`, `README.md`)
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

## Notes & Decisions
- Workflow stays inside GitHub (file creation, Pester tests in Actions, releases).
- Original first snapshot must never be overwritten; Normal mode always restores original pre-CoreClear settings.
- Extreme mode background features & app allowlist must be reviewed and approved before coding.
