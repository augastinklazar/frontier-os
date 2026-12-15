# Nilesoft Shell — Wheeler, Rawson & Co. Context Menu (Phase 3)

Declarative `.nss` configuration restyling the Windows 11 26H2 right-click menu with FrontierOS design tokens (`docs/DESIGN_TOKENS.md`).

## Files
- [`theme.nss`](theme.nss) — Ink Black (`#11100E` at `94%` opacity), `1px` Burnished Brass (`#C89F5D` at `45%`) border, Aged Parchment (`#E6D9BE`) text, Charcoal Slate (`#1D1A17`) hover fill, and `Crimson Pro` typography.
- [`shell.nss`](shell.nss) — Declutters stock Windows 11 menu bloat (hold `Shift` + Right-Click to temporarily reveal hidden items), tints `Delete` in Dead Eye Crimson (`#B81D24`), and adds *Open in Terminal*, *Copy Path*, *Frontier Ledger*, and the *FrontierOS* utility submenu.

## Install & Apply
Run the Phase 3 apply script from an **Administrator** PowerShell prompt:

```powershell
powershell -ExecutionPolicy Bypass -File .\system\scripts\03-apply-native-shell.ps1
```

Or manually after installing `winget install Nilesoft.Shell`:
1. Copy `shell.nss` and `theme.nss` into `C:\Program Files\Nilesoft Shell\`.
2. Reload Explorer integration:
   ```powershell
   & "C:\Program Files\Nilesoft Shell\shell.exe" -r
   ```

## Rollback
To unregister Nilesoft Shell cleanly and restore the stock Windows 11 menu:

```powershell
& "C:\Program Files\Nilesoft Shell\shell.exe" -u
```
