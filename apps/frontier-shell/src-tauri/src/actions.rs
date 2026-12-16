use crate::os_foley::OsFoleyState;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::process::Command;
use std::sync::{Arc, Mutex};
use tauri::{AppHandle, Manager, State};
use tauri_plugin_global_shortcut::GlobalShortcutExt;

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ActionResult {
    pub ok: bool,
    pub action_id: String,
    pub message: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CustomActionTarget {
    pub command: String,
    #[serde(default)]
    pub args: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ActionsConfig {
    pub actions: HashMap<String, CustomActionTarget>,
}

#[derive(Clone)]
pub struct ActionsState {
    config: Arc<Mutex<ActionsConfig>>,
    config_path: PathBuf,
}

impl ActionsState {
    pub fn load_or_create() -> Self {
        let config_path = resolve_config_path();
        let config = read_or_seed_config(&config_path);
        Self {
            config: Arc::new(Mutex::new(config)),
            config_path,
        }
    }

    pub fn reload(&self) -> Result<usize, String> {
        let fresh = read_or_seed_config(&self.config_path);
        let count = fresh.actions.len();
        let mut guard = self.config.lock().map_err(|_| "actions mutex poisoned".to_string())?;
        *guard = fresh;
        Ok(count)
    }

    pub fn config_path_display(&self) -> String {
        self.config_path.display().to_string()
    }

    fn lookup(&self, action_id: &str) -> Option<CustomActionTarget> {
        self.config
            .lock()
            .ok()
            .and_then(|cfg| cfg.actions.get(action_id).cloned())
    }
}

fn resolve_config_path() -> PathBuf {
    let base = std::env::var_os("APPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("."));
    base.join("FrontierOS").join("frontier-actions.json")
}

fn default_actions_config() -> ActionsConfig {
    let mut actions = HashMap::new();
    actions.insert(
        "launch:terminal".to_string(),
        CustomActionTarget {
            command: "wt.exe".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:files".to_string(),
        CustomActionTarget {
            command: "explorer.exe".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:browser".to_string(),
        CustomActionTarget {
            command: "https://github.com/augastinklazar/frontier-os".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:antigravity".to_string(),
        CustomActionTarget {
            command: "antigravity".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:spotify".to_string(),
        CustomActionTarget {
            command: "spotify:".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:notes".to_string(),
        CustomActionTarget {
            command: "notepad.exe".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:obs".to_string(),
        CustomActionTarget {
            command: "obs64.exe".to_string(),
            args: vec![],
        },
    );
    actions.insert(
        "launch:settings".to_string(),
        CustomActionTarget {
            command: "ms-settings:".to_string(),
            args: vec![],
        },
    );
    ActionsConfig { actions }
}

fn read_or_seed_config(path: &PathBuf) -> ActionsConfig {
    if let Ok(raw) = fs::read_to_string(path) {
        if let Ok(parsed) = serde_json::from_str::<ActionsConfig>(&raw) {
            return parsed;
        }
    }

    let defaults = default_actions_config();
    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(serialized) = serde_json::to_string_pretty(&defaults) {
        let _ = fs::write(path, serialized);
    }
    defaults
}

pub(crate) fn shell_open(target: &str) -> Result<(), String> {
    #[cfg(windows)]
    {
        use std::os::windows::ffi::OsStrExt;
        use windows::core::PCWSTR;
        use windows::Win32::Foundation::HWND;
        use windows::Win32::UI::Shell::ShellExecuteW;
        use windows::Win32::UI::WindowsAndMessaging::SW_SHOWNORMAL;

        let verb: Vec<u16> = std::ffi::OsStr::new("open")
            .encode_wide()
            .chain(std::iter::once(0))
            .collect();
        let file: Vec<u16> = std::ffi::OsStr::new(target)
            .encode_wide()
            .chain(std::iter::once(0))
            .collect();

        let hinst = unsafe {
            ShellExecuteW(
                HWND::default(),
                PCWSTR(verb.as_ptr()),
                PCWSTR(file.as_ptr()),
                PCWSTR::null(),
                PCWSTR::null(),
                SW_SHOWNORMAL,
            )
        };
        if (hinst.0 as isize) > 32 {
            return Ok(());
        }
        return Err(format!("ShellExecuteW failed for '{target}' (code {})", hinst.0 as isize));
    }

    #[cfg(not(windows))]
    {
        let _ = target;
        Err("Unsupported non-Windows platform".to_string())
    }
}

fn spawn_command(command: &str, args: &[String]) -> Result<(), String> {
    if command.contains("://") || command.ends_with(':') || command.starts_with("ms-") {
        return shell_open(command);
    }

    let mut cmd = Command::new(command);
    cmd.args(args);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        cmd.creation_flags(CREATE_NO_WINDOW);
    }

    match cmd.spawn() {
        Ok(_) => Ok(()),
        Err(_) => shell_open(command),
    }
}

#[tauri::command]
pub fn execute_action(
    app: AppHandle,
    state: State<'_, ActionsState>,
    action_id: String,
    payload: Option<serde_json::Value>,
) -> ActionResult {
    let _ = payload;

    if action_id == "system:kill-switch" {
        app.state::<OsFoleyState>().shutdown();
        let _ = app.global_shortcut().unregister_all();
        app.exit(0);
        return ActionResult {
            ok: true,
            action_id,
            message: "Kill switch activated; exiting FrontierShell.".to_string(),
        };
    }

    if action_id == "system:lock" {
        #[cfg(windows)]
        {
            use windows::Win32::System::Shutdown::LockWorkStation;
            return match unsafe { LockWorkStation() } {
                Ok(()) => ActionResult {
                    ok: true,
                    action_id,
                    message: "Workstation locked.".to_string(),
                },
                Err(e) => ActionResult {
                    ok: false,
                    action_id,
                    message: format!("LockWorkStation failed: {e}"),
                },
            };
        }
    }

    if action_id == "system:sleep" {
        #[cfg(windows)]
        {
            use windows::Win32::Foundation::BOOLEAN;
            use windows::Win32::System::Power::SetSuspendState;
            let ok = unsafe { SetSuspendState(BOOLEAN(0), BOOLEAN(0), BOOLEAN(0)) }.as_bool();
            return ActionResult {
                ok,
                action_id,
                message: if ok {
                    "System sleep requested.".to_string()
                } else {
                    "Sleep request rejected by Windows power policy.".to_string()
                },
            };
        }
    }

    if action_id == "system:screenshot" {
        return match shell_open("ms-screenclip:") {
            Ok(()) => ActionResult {
                ok: true,
                action_id,
                message: "Opened Windows Snipping overlay.".to_string(),
            },
            Err(e) => ActionResult {
                ok: false,
                action_id,
                message: e,
            },
        };
    }

    if action_id == "system:display" {
        return match shell_open("ms-settings:nightlight") {
            Ok(()) => ActionResult {
                ok: true,
                action_id,
                message: "Opened Windows Night Light & Display settings.".to_string(),
            },
            Err(e) => ActionResult {
                ok: false,
                action_id,
                message: e,
            },
        };
    }

    if action_id == "system:eco-mode" {
        return ActionResult {
            ok: true,
            action_id,
            message: "Iris Xe Eco Mode profile noted.".to_string(),
        };
    }

    if let Some(custom) = state.lookup(&action_id) {
        return match spawn_command(&custom.command, &custom.args) {
            Ok(()) => ActionResult {
                ok: true,
                action_id,
                message: format!("Launched {}", custom.command),
            },
            Err(e) => ActionResult {
                ok: false,
                action_id,
                message: e,
            },
        };
    }

    if let Some(repo_name) = action_id.strip_prefix("workspace:") {
        let repo = repo_name.to_string();
        let user_profile = std::env::var_os("USERPROFILE")
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("C:\\"));
        let candidate = user_profile
            .join("OneDrive")
            .join("Documents")
            .join("Antigravity_out")
            .join("frontier OS");
        let target_dir = if candidate.exists() {
            candidate
        } else {
            user_profile
        };
        let target_str = target_dir.display().to_string();
        return match spawn_command("explorer.exe", &[target_str]) {
            Ok(()) => ActionResult {
                ok: true,
                action_id,
                message: format!("Opened workspace '{repo}'."),
            },
            Err(e) => ActionResult {
                ok: false,
                action_id,
                message: e,
            },
        };
    }

    ActionResult {
        ok: false,
        action_id: action_id.clone(),
        message: format!(
            "No handler configured for '{action_id}'. Add it to {}",
            state.config_path_display()
        ),
    }
}

#[tauri::command]
pub fn set_focus_assist(_enabled: bool) -> Result<(), String> {
    // Windows 11 Focus Assist programmatic WNF toggles require undocumented APIs;
    // Dead Eye pocket-watch timer & overlay vignette remain active in userspace.
    Ok(())
}
