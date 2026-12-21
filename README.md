# CoreClear

**By Meka develops** — A free, open-source (MIT), manual-run tool that helps low-end Windows PCs run smoother.

> **Status:** In development for v1.0. Source files and automated tests are being built step by step.

## Supported Windows Versions
- **Windows 10** (version 21H2 or newer, 64-bit)
- **Windows 11** (64-bit)
- Uses built-in **Windows PowerShell 5.1+** and **WPF** (no heavy runtime downloads).

## Three Modes
Every item can be ticked or unticked before applying changes:
1. **Normal:** Restores the original settings saved before CoreClear made any changes.
2. **Performance:** Cleans approved temp/cache paths, reduces visual effects, switches to the High performance power plan (if available), and disables startup apps you select.
3. **Extreme:** Includes Performance changes plus optional background features and removal of bloatware from a strict, transparent allowlist.

## Safety & Transparency
- **Scan and preview first:** Nothing changes without a one-click **Apply**. The summary screen defaults to **Cancel**.
- **Keep List:** Apps you mark to keep are never touched. CoreClear never force-closes running apps.
- **Snapshot before changes:** Saves your original settings before changing them (and aborts if saving fails). The original first snapshot is never overwritten.
- **Honest about risks:** Deleted temp files and removed apps may not come back. CoreClear makes no "zero risk" or unmeasured speed claims—results show only measured numbers.
- **Manual-run only:** No background services, scheduled tasks, startup entries, telemetry, runtime downloads, or auto-updates.
- **Demo / Preview:** Includes a **Try demo** button and `-Preview` switch using clearly labeled sample data without touching your PC.

## What CoreClear Never Touches
- Microsoft Defender & Windows Firewall
- Windows Update & Windows Recovery
- Drivers & Networking
- Microsoft Store, Microsoft Edge, & WebView2
- Windows Accessibility features
- Laptop maker touchpad, hotkey, audio, or battery software
- BIOS, voltages, or clock speeds

## License
Released under the [MIT License](LICENSE).
