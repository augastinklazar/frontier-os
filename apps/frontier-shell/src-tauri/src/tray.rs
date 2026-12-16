use crate::actions::ActionsState;
use crate::os_foley::OsFoleyState;
use serde::Serialize;
use tauri::menu::{Menu, MenuItem, PredefinedMenuItem};
use tauri::tray::TrayIconBuilder;
use tauri::{AppHandle, Emitter, Manager};
use tauri_plugin_global_shortcut::GlobalShortcutExt;

#[derive(Clone, Serialize)]
struct TrayToastPayload<'a> {
    kicker: &'a str,
    title: String,
    detail: String,
    tone: &'a str,
}

pub fn build_tray(app: &AppHandle) -> tauri::Result<()> {
    let toggle_camp = MenuItem::with_id(
        app,
        "toggle_camp",
        "Toggle Living Camp (Alt+C)",
        true,
        None::<&str>,
    )?;
    let toggle_hud = MenuItem::with_id(app, "toggle_hud", "Show / Hide HUD", true, None::<&str>)?;
    let toggle_mute = MenuItem::with_id(app, "toggle_mute", "Toggle Foley Mute", true, None::<&str>)?;
    let reload_cfg = MenuItem::with_id(
        app,
        "reload_actions",
        "Reload Actions Config",
        true,
        None::<&str>,
    )?;
    let sep = PredefinedMenuItem::separator(app)?;
    let quit = MenuItem::with_id(app, "quit", "Quit FrontierShell", true, None::<&str>)?;

    let menu = Menu::with_items(
        app,
        &[&toggle_camp, &toggle_hud, &toggle_mute, &reload_cfg, &sep, &quit],
    )?;

    let mut builder = TrayIconBuilder::with_id("frontier-shell-tray")
        .menu(&menu)
        .tooltip("FrontierShell — FrontierOS v2.0")
        .show_menu_on_left_click(true)
        .on_menu_event(|app, event| match event.id.as_ref() {
            "toggle_camp" => {
                let _ = app.emit("frontier:toggle-camp", ());
            }
            "toggle_hud" => {
                let _ = app.emit("frontier:toggle-hud", ());
            }
            "toggle_mute" => {
                let foley = app.state::<OsFoleyState>();
                let now_muted = foley.toggle_muted();
                let _ = app.emit("frontier:toggle-mute", ());
                let _ = app.emit(
                    "frontier:toast",
                    TrayToastPayload {
                        kicker: "PROVISIONS",
                        title: if now_muted {
                            "OS Foley Muted".to_string()
                        } else {
                            "OS Foley Active".to_string()
                        },
                        detail: "System Tray audio guard updated.".to_string(),
                        tone: "brass",
                    },
                );
            }
            "reload_actions" => {
                let state = app.state::<ActionsState>();
                match state.reload() {
                    Ok(count) => {
                        let _ = app.emit(
                            "frontier:toast",
                            TrayToastPayload {
                                kicker: "CONFIG RELOADED",
                                title: format!("Loaded {count} Frontier Actions"),
                                detail: state.config_path_display(),
                                tone: "brass",
                            },
                        );
                    }
                    Err(err) => {
                        let _ = app.emit(
                            "frontier:toast",
                            TrayToastPayload {
                                kicker: "CONFIG ERROR",
                                title: "Failed to Reload Actions".to_string(),
                                detail: err,
                                tone: "crimson",
                            },
                        );
                    }
                }
            }
            "quit" => {
                app.state::<OsFoleyState>().shutdown();
                let _ = app.global_shortcut().unregister_all();
                app.exit(0);
            }
            _ => {}
        });

    if let Some(icon) = app.default_window_icon().cloned() {
        builder = builder.icon(icon);
    }

    builder.build(app)?;
    Ok(())
}
