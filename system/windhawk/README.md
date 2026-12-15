# Windhawk Customizations (Phase 3)

Versioned Windhawk mod configuration exports (`.json`) for styling native **Windows 11 26H2** shell surfaces using FrontierOS design tokens:
- **Taskbar:** Charcoal Slate (`#1D1A17`) bar, Burnished Brass (`#C89F5D`) active indicator & hairline border, Aged Parchment (`#E6D9BE`) typography.
- **Start Menu & Notification Center:** Ink Black (`#11100E`) backdrop, crimson (`#B81D24`) alert badges, zero heavy acrylic blur passes on Iris Xe.

## Safety Policy
- **Zero system DLL or `uxtheme` patching.** All styling operates strictly through reversible Windhawk userspace hooks.
- Always run `system/scripts/00-backup-windows.ps1` before applying Phase 3 mods.

> Status: Placeholder scaffold (Phase 0). Mod configs added in Phase 3.
