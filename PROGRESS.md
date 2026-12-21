# CoreClear Progress Tracker

- **Project:** CoreClear (by Meka develops)
- **License:** MIT
- **Stack:** Windows PowerShell 5.1+ & WPF (tool), Pester tests via GitHub Actions, GitHub Releases, Cloudflare Workers (website)
- **Supported OS:** Windows 10 (21H2+, 64-bit) and Windows 11 (64-bit)

## Planned File Structure (v1.0)
- `src/CoreClear.Safety.ps1` — paths, local logging, link-safe path checks, write-once snapshot & validation
- `src/CoreClear.Scanner.ps1` — PC health scan, startup apps, Keep list, Never-Touch filter, sample data for `-Preview` / Demo
- `src/CoreClear.Cleanup.ps1` — approved temp/cache path scanning and boundary-safe cleanup
- `src/CoreClear.Performance.ps1` — visual effects, power plan, startup toggles, restore point, Normal restore
- `src/CoreClear.Extreme.ps1` — audited 4-feature / 11-app Extreme mode, write-once Extreme snapshot & restore
- `src/CoreClear.UI.ps1` — WPF window (Terms, Home, Customize, Summary, Progress, Results, Keep List, Try Demo)
- `Launch CoreClear.bat` — simple double-click launcher
- `tests/*.Tests.ps1` — Pester tests run in GitHub Actions (`windows-latest`)
- `.github/workflows/ci.yml` — automated CI test workflow

## 1.0 Milestones
- [x] Repo setup (`PROGRESS.md`, `.gitignore`, `LICENSE`, `README.md`)
- [x] Core safety module (`src/CoreClear.Safety.ps1` + `tests/Safety.Tests.ps1`)
- [x] Scanner, Keep list, Never-Touch & Demo data (`src/CoreClear.Scanner.ps1` + `tests/Scanner.Tests.ps1`)
- [x] Temp/cache cleanup (`src/CoreClear.Cleanup.ps1` + `tests/Cleanup.Tests.ps1`)
- [x] Performance mode & Normal restore (`src/CoreClear.Performance.ps1` + `tests/Performance.Tests.ps1`)
- [x] Extreme mode allowlist & implementation (`src/CoreClear.Extreme.ps1` + `tests/Extreme.Tests.ps1`)
- [ ] WPF UI (First-run Terms, Home, Preview/Summary, Progress, Results, Try Demo / `-Preview`)
- [ ] Double-click launcher (`Launch CoreClear.bat`)
- [ ] GitHub Actions release workflow (pinned actions, tests, zip + `SHA256SUMS.txt` + attestation)
- [ ] Cloudflare Workers website (clean light theme, sample demo, zip download + SHA-256 verify steps)

## Completed Steps
- Step 1–5: Repo setup (`PROGRESS.md`, `.gitignore`, `LICENSE`, `README.md`).
- Step 6–8: `src/CoreClear.Safety.ps1`, `tests/Safety.Tests.ps1`, and `.github/workflows/ci.yml`.
- Step 9–11: `src/CoreClear.Scanner.ps1`, `tests/Scanner.Tests.ps1`, and `src/CoreClear.Cleanup.ps1`.
- Step 12–13: `tests/Cleanup.Tests.ps1` and `PROGRESS.md` update.
- Step 14–16: `src/CoreClear.Performance.ps1`, `tests/Performance.Tests.ps1`, and `PROGRESS.md` update.
- Step 17–20: Audited Extreme allowlist (`Microsoft.GamingApp` removed), `src/CoreClear.Extreme.ps1`, `tests/Extreme.Tests.ps1`, and `PROGRESS.md` update.

## Notes & Decisions
- Tool UI theme: Clean black-and-white light theme (`#F6F6F7` / `#FFFFFF` cards, `#111111` ink-black buttons & text) with subtle semantic tints kept ONLY on risk badges/irreversible warnings for safety.
- Distribution: `.zip` release with `Launch CoreClear.bat` (no `.exe` in v1.0, no `irm | iex`).
- Original first snapshots (`original-snapshot.json` and `original-extreme-snapshot.json`) are write-once and never overwritten.
- Visual verification of WPF UI must be done on a real Windows 10/11 PC because GitHub Actions is headless.
