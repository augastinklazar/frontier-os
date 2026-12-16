#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod actions;
mod audio_guard;
mod camp;
mod hit_test;
mod os_foley;
mod telemetry;
mod tray;

use actions::ActionsState;
use hit_test::HitTestState;
use os_foley::OsFoleyState;
use tauri::{Emitter, Manager, PhysicalPosition, PhysicalSize};
use tauri_plugin_global_shortcut::{Code, GlobalShortcutExt, Modifiers, Shortcut, ShortcutState};
use telemetry::TelemetryState;

fn register_shortcut_safe(app: &tauri::AppHandle, shortcut: Shortcut, label: &str) {
    if let Err(err) = app.global_shortcut().register(shortcut) {
        eprintln!("[FrontierShell] Warning: could not register global shortcut {label}: {err}");
    }
}

fn main() {
    let sc_camp = Shortcut::new(Some(Modifiers::ALT), Code::KeyC);
    let sc_wheel = Shortcut::new(Some(Modifiers::ALT), Code::Space);
    let sc_dead_eye = Shortcut::new(Some(Modifiers::CONTROL | Modifiers::SHIFT), Code::KeyD);
    let sc_ledger = Shortcut::new(Some(Modifiers::CONTROL | Modifiers::SHIFT), Code::KeyJ);
    let sc_kill = Shortcut::new(
        Some(Modifiers::CONTROL | Modifiers::ALT | Modifiers::SHIFT),
        Code::KeyR,
    );

    tauri::Builder::default()
        .manage(TelemetryState::new())
        .manage(ActionsState::load_or_create())
        .manage(HitTestState::new())
        .manage(OsFoleyState::new())
        .plugin(
            tauri_plugin_global_shortcut::Builder::new()
                .with_handler(move |app, shortcut, event| {
                    if event.state() != ShortcutState::Pressed {
                        return;
                    }
                    if shortcut == &sc_camp {
                        let _ = app.emit("frontier:toggle-camp", ());
                    } else if shortcut == &sc_wheel {
                        let _ = app.emit("frontier:toggle-wheel", ());
                    } else if shortcut == &sc_dead_eye {
                        let _ = app.emit("frontier:toggle-dead-eye", ());
                    } else if shortcut == &sc_ledger {
                        let _ = app.emit("frontier:toggle-ledger", ());
                    } else if shortcut == &sc_kill {
                        app.state::<OsFoleyState>().shutdown();
                        let _ = app.global_shortcut().unregister_all();
                        app.exit(0);
                    }
                })
                .build(),
        )
        .setup(move |app| {
            let main_window = app
                .get_webview_window("main")
                .expect("main overlay window missing");

            // Fit transparent overlay precisely to primary monitor work area (leaves taskbar unobstructed)
            if let Ok(Some(monitor)) = main_window.primary_monitor() {
                let area = monitor.work_area();
                let _ = main_window.set_position(PhysicalPosition::new(
                    area.position.x,
                    area.position.y,
                ));
                let _ = main_window.set_size(PhysicalSize::new(
                    area.size.width,
                    area.size.height,
                ));
            }

            let _ = main_window.set_ignore_cursor_events(true);

            let app_handle = app.handle();
            register_shortcut_safe(app_handle, sc_camp, "Alt+C");
            register_shortcut_safe(app_handle, sc_wheel, "Alt+Space");
            register_shortcut_safe(app_handle, sc_dead_eye, "Ctrl+Shift+D");
            register_shortcut_safe(app_handle, sc_ledger, "Ctrl+Shift+J");
            register_shortcut_safe(app_handle, sc_kill, "Ctrl+Alt+Shift+R");

            tray::build_tray(app_handle)?;

            let foley = app.state::<OsFoleyState>();
            foley.start_win_event_hook();

            let telemetry = app.state::<TelemetryState>();
            telemetry.start_streaming(app_handle.clone(), (*foley).clone());

            let hit_test = app.state::<HitTestState>();
            hit_test.start_polling(main_window);

            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            telemetry::get_telemetry,
            actions::execute_action,
            actions::set_focus_assist,
            hit_test::report_interactive_rects,
            os_foley::set_foley_muted,
            os_foley::set_foley_volume,
            os_foley::get_foley_state,
            camp::camp_get_pinned_vaults,
            camp::camp_get_recent_files,
            camp::camp_get_git_repos,
            camp::camp_get_bookmarks,
            camp::camp_open_path,
            camp::camp_open_url,
            camp::camp_get_media_state,
            camp::camp_control_media,
        ])
        .run(tauri::generate_context!())
        .expect("error while running FrontierShell");
}
