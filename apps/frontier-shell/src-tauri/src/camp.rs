use crate::actions::shell_open;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CampVault {
    pub id: String,
    pub name: String,
    pub path: String,
    pub item_count: usize,
    pub category: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CampRecentFile {
    pub id: String,
    pub name: String,
    pub path: String,
    pub vault: String,
    pub modified: String,
    pub size: String,
    pub kind: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CampGitRepo {
    pub id: String,
    pub name: String,
    pub branch: String,
    pub status: String,
    pub path: String,
    pub stack: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CampBookmark {
    pub id: String,
    pub title: String,
    pub url: String,
    pub domain: String,
    pub category: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CampMediaTrack {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub duration_sec: u32,
    pub elapsed_sec: u32,
    pub playing: bool,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CampActionResult {
    pub ok: bool,
    pub message: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct CampConfig {
    workspace_roots: Vec<String>,
    bookmarks: Vec<CampBookmark>,
}

fn camp_config_path() -> PathBuf {
    let base = std::env::var_os("APPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("."));
    base.join("FrontierOS").join("camp-config.json")
}

fn user_profile_dir() -> PathBuf {
    std::env::var_os("USERPROFILE")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from("C:\\"))
}

fn preferred_user_folder(folder_name: &str) -> PathBuf {
    let profile = user_profile_dir();
    let direct = profile.join(folder_name);
    let onedrive = profile.join("OneDrive").join(folder_name);

    if folder_name.eq_ignore_ascii_case("Documents") || folder_name.eq_ignore_ascii_case("Desktop")
    {
        if onedrive.exists() {
            let direct_count = count_dir_entries(&direct);
            let onedrive_count = count_dir_entries(&onedrive);
            if onedrive_count > direct_count || !direct.exists() {
                return onedrive;
            }
        }
    }
    direct
}

fn default_workspace_roots() -> Vec<String> {
    let profile = user_profile_dir();
    let candidates = [
        profile.join("OneDrive").join("Documents").join("Antigravity_out"),
        profile.join("source").join("repos"),
        profile.join("Projects"),
        profile.join("Dev"),
        preferred_user_folder("Documents"),
    ];

    let mut roots = Vec::new();
    let mut seen = HashSet::new();
    for dir in candidates {
        if dir.is_dir() {
            let s = dir.display().to_string();
            let key = s.to_ascii_lowercase();
            if seen.insert(key) {
                roots.push(s);
            }
        }
    }
    roots
}

fn default_bookmarks() -> Vec<CampBookmark> {
    vec![
        CampBookmark {
            id: "bm-1".to_string(),
            title: "FrontierOS Repository".to_string(),
            url: "https://github.com/augastinklazar/frontier-os".to_string(),
            domain: "github.com".to_string(),
            category: "Repo".to_string(),
        },
        CampBookmark {
            id: "bm-2".to_string(),
            title: "Tauri v2 Reference".to_string(),
            url: "https://v2.tauri.app".to_string(),
            domain: "v2.tauri.app".to_string(),
            category: "Docs".to_string(),
        },
        CampBookmark {
            id: "bm-3".to_string(),
            title: "Three.js Manual".to_string(),
            url: "https://threejs.org/docs/".to_string(),
            domain: "threejs.org".to_string(),
            category: "WebGL".to_string(),
        },
        CampBookmark {
            id: "bm-4".to_string(),
            title: "Rust Standard Library".to_string(),
            url: "https://doc.rust-lang.org/std/".to_string(),
            domain: "doc.rust-lang.org".to_string(),
            category: "Rust".to_string(),
        },
    ]
}

fn load_or_seed_camp_config() -> CampConfig {
    let path = camp_config_path();
    if let Ok(raw) = fs::read_to_string(&path) {
        if let Ok(parsed) = serde_json::from_str::<CampConfig>(&raw) {
            return parsed;
        }
    }

    let cfg = CampConfig {
        workspace_roots: default_workspace_roots(),
        bookmarks: default_bookmarks(),
    };

    if let Some(parent) = path.parent() {
        let _ = fs::create_dir_all(parent);
    }
    if let Ok(json) = serde_json::to_string_pretty(&cfg) {
        let _ = fs::write(&path, json);
    }
    cfg
}

fn count_dir_entries(path: &Path) -> usize {
    let Ok(rd) = fs::read_dir(path) else {
        return 0;
    };
    rd.filter_map(|e| e.ok()).count()
}

pub fn format_file_size(bytes: u64) -> String {
    const KB: f64 = 1024.0;
    const MB: f64 = KB * 1024.0;
    const GB: f64 = MB * 1024.0;
    let b = bytes as f64;
    if bytes < 1024 {
        format!("{bytes} B")
    } else if b < MB {
        format!("{:.1} KB", b / KB)
    } else if b < GB {
        format!("{:.1} MB", b / MB)
    } else {
        format!("{:.1} GB", b / GB)
    }
}

pub fn format_relative_age(elapsed_secs: u64) -> String {
    if elapsed_secs < 60 {
        "Just now".to_string()
    } else if elapsed_secs < 3600 {
        format!("{}m ago", elapsed_secs / 60)
    } else if elapsed_secs < 86400 {
        format!("{}h ago", elapsed_secs / 3600)
    } else {
        format!("{}d ago", elapsed_secs / 86400)
    }
}

pub fn classify_file_kind(name: &str) -> &'static str {
    let ext = Path::new(name)
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    match ext.as_str() {
        "glsl" | "vert" | "frag" | "hlsl" | "wgsl" => "shader",
        "json" | "toml" | "yaml" | "yml" | "ini" | "nss" | "conf" | "env" => "config",
        "png" | "jpg" | "jpeg" | "webp" | "svg" | "ico" | "cur" | "ani" | "wav" | "mp3"
        | "mp4" | "mkv" => "media",
        "md" | "txt" | "pdf" | "docx" | "doc" | "rtf" | "csv" => "doc",
        _ => "code",
    }
}

pub fn parse_git_head_branch(head_content: &str) -> String {
    let trimmed = head_content.trim();
    if let Some(rest) = trimmed.strip_prefix("ref: refs/heads/") {
        return rest.trim().to_string();
    }
    if let Some(rest) = trimmed.strip_prefix("ref:") {
        return rest
            .trim()
            .rsplit('/')
            .next()
            .unwrap_or("HEAD")
            .to_string();
    }
    if trimmed.len() >= 7 {
        return trimmed[..7].to_string();
    }
    "HEAD".to_string()
}

pub fn normalize_http_url(raw: &str) -> Result<String, String> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Err("URL cannot be empty.".to_string());
    }
    if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
        return Ok(trimmed.to_string());
    }
    if trimmed.contains("://") || trimmed.starts_with("javascript:") || trimmed.starts_with("file:")
    {
        return Err("Only http:// or https:// URLs are supported.".to_string());
    }
    Ok(format!("https://{trimmed}"))
}

#[tauri::command]
pub fn camp_get_pinned_vaults() -> Vec<CampVault> {
    let cfg = load_or_seed_camp_config();
    let mut vaults = Vec::new();
    let mut seen = HashSet::new();

    let mut push_vault = |id: &str, name: &str, dir: PathBuf, category: &str| {
        if !dir.is_dir() {
            return;
        }
        let path_str = dir.display().to_string();
        if !seen.insert(path_str.to_ascii_lowercase()) {
            return;
        }
        vaults.push(CampVault {
            id: id.to_string(),
            name: name.to_string(),
            path: path_str,
            item_count: count_dir_entries(&dir),
            category: category.to_string(),
        });
    };

    push_vault("v-desktop", "Desktop", preferred_user_folder("Desktop"), "Desktop");
    push_vault("v-docs", "Documents", preferred_user_folder("Documents"), "Documents");
    push_vault("v-downloads", "Downloads", preferred_user_folder("Downloads"), "Downloads");

    for (idx, root) in cfg.workspace_roots.iter().take(2).enumerate() {
        let p = PathBuf::from(root);
        let name = p
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("Workspace")
            .to_string();
        push_vault(&format!("v-ws-{}", idx + 1), &name, p, "Workspace");
    }

    vaults
}

#[tauri::command]
pub fn camp_get_recent_files() -> Vec<CampRecentFile> {
    let scan_dirs = [
        ("Downloads", preferred_user_folder("Downloads")),
        ("Documents", preferred_user_folder("Documents")),
        ("Desktop", preferred_user_folder("Desktop")),
    ];

    let now = SystemTime::now();
    let mut entries: Vec<(u64, String, PathBuf, String, u64)> = Vec::new();
    let mut seen_dirs = HashSet::new();

    for (vault_label, dir) in scan_dirs {
        if !dir.is_dir() || !seen_dirs.insert(dir.display().to_string().to_ascii_lowercase()) {
            continue;
        }
        let Ok(rd) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in rd.filter_map(|e| e.ok()).take(200) {
            let path = entry.path();
            let Ok(meta) = entry.metadata() else {
                continue;
            };
            if !meta.is_file() {
                continue;
            }
            let Some(name) = path.file_name().and_then(|n| n.to_str()) else {
                continue;
            };
            if name.eq_ignore_ascii_case("desktop.ini")
                || name.starts_with("~$")
                || name.starts_with('.')
                || name.ends_with(".tmp")
            {
                continue;
            }
            let modified_secs = meta
                .modified()
                .ok()
                .and_then(|m| m.duration_since(UNIX_EPOCH).ok())
                .map(|d| d.as_secs())
                .unwrap_or(0);
            entries.push((
                modified_secs,
                name.to_string(),
                path,
                vault_label.to_string(),
                meta.len(),
            ));
        }
    }

    entries.sort_by(|a, b| b.0.cmp(&a.0));

    let now_secs = now
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    entries
        .into_iter()
        .take(8)
        .enumerate()
        .map(|(idx, (mod_secs, name, path, vault, len))| {
            let age_secs = now_secs.saturating_sub(mod_secs);
            CampRecentFile {
                id: format!("rf-{}", idx + 1),
                kind: classify_file_kind(&name).to_string(),
                name,
                path: path.display().to_string(),
                vault,
                modified: format_relative_age(age_secs),
                size: format_file_size(len),
            }
        })
        .collect()
}

fn detect_repo_stack(repo_dir: &Path) -> &'static str {
    let has_cargo = repo_dir.join("Cargo.toml").exists()
        || repo_dir.join("src-tauri").join("Cargo.toml").exists()
        || repo_dir.join("apps").join("frontier-shell").join("src-tauri").join("Cargo.toml").exists();
    let has_pkg = repo_dir.join("package.json").exists()
        || repo_dir.join("apps").join("frontier-shell").join("package.json").exists();
    if has_cargo && has_pkg {
        "Tauri · Rust"
    } else if has_cargo {
        "Rust"
    } else if has_pkg {
        "TypeScript"
    } else if repo_dir.join("pyproject.toml").exists() || repo_dir.join("requirements.txt").exists()
    {
        "Python"
    } else {
        "Git"
    }
}

fn read_git_dirty_status(repo_dir: &Path) -> String {
    let mut cmd = Command::new("git");
    cmd.args([
        "-C",
        &repo_dir.display().to_string(),
        "status",
        "--porcelain",
        "--untracked-files=no",
    ]);

    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        cmd.creation_flags(CREATE_NO_WINDOW);
    }

    match cmd.output() {
        Ok(out) if out.status.success() => {
            let text = String::from_utf8_lossy(&out.stdout);
            let dirty_count = text.lines().filter(|l| !l.trim().is_empty()).count();
            if dirty_count == 0 {
                "clean".to_string()
            } else {
                format!("{dirty_count} modified")
            }
        }
        _ => "unknown".to_string(),
    }
}

fn collect_git_repos_in_dir(
    dir: &Path,
    depth: usize,
    max_depth: usize,
    seen: &mut HashSet<String>,
    out: &mut Vec<PathBuf>,
) {
    if out.len() >= 12 {
        return;
    }
    if dir.join(".git").exists() {
        let key = dir.display().to_string().to_ascii_lowercase();
        if seen.insert(key) {
            out.push(dir.to_path_buf());
        }
        return;
    }
    if depth >= max_depth {
        return;
    }
    let Ok(rd) = fs::read_dir(dir) else {
        return;
    };
    for entry in rd.filter_map(|e| e.ok()).take(64) {
        if out.len() >= 12 {
            break;
        }
        let sub = entry.path();
        if !sub.is_dir() {
            continue;
        }
        let name = sub.file_name().and_then(|n| n.to_str()).unwrap_or("");
        if name.starts_with('.')
            || matches!(name, "node_modules" | "target" | "dist" | "build")
        {
            continue;
        }
        collect_git_repos_in_dir(&sub, depth + 1, max_depth, seen, out);
    }
}

#[tauri::command]
pub fn camp_get_git_repos() -> Vec<CampGitRepo> {
    let cfg = load_or_seed_camp_config();
    let mut repo_dirs = Vec::new();
    let mut seen = HashSet::new();

    for root in &cfg.workspace_roots {
        let p = PathBuf::from(root);
        if p.is_dir() {
            collect_git_repos_in_dir(&p, 0, 2, &mut seen, &mut repo_dirs);
        }
        if repo_dirs.len() >= 12 {
            break;
        }
    }

    repo_dirs
        .into_iter()
        .enumerate()
        .map(|(idx, repo_dir)| {
            let name = repo_dir
                .file_name()
                .and_then(|n| n.to_str())
                .unwrap_or("repo")
                .to_string();
            let head_path = repo_dir.join(".git").join("HEAD");
            let branch = fs::read_to_string(head_path)
                .map(|c| parse_git_head_branch(&c))
                .unwrap_or_else(|_| "main".to_string());
            let status = read_git_dirty_status(&repo_dir);
            let stack = detect_repo_stack(&repo_dir).to_string();
            CampGitRepo {
                id: format!("repo-{}", idx + 1),
                name,
                branch,
                status,
                path: repo_dir.display().to_string(),
                stack,
            }
        })
        .collect()
}

#[tauri::command]
pub fn camp_get_bookmarks() -> Vec<CampBookmark> {
    load_or_seed_camp_config().bookmarks
}

#[tauri::command]
pub fn camp_open_path(path: String) -> CampActionResult {
    let trimmed = path.trim();
    if trimmed.is_empty() {
        return CampActionResult {
            ok: false,
            message: "Path cannot be empty.".to_string(),
        };
    }
    if !Path::new(trimmed).exists() {
        return CampActionResult {
            ok: false,
            message: format!("Path not found: {trimmed}"),
        };
    }
    match shell_open(trimmed) {
        Ok(()) => CampActionResult {
            ok: true,
            message: format!("Opened {trimmed}"),
        },
        Err(err) => CampActionResult {
            ok: false,
            message: err,
        },
    }
}

#[tauri::command]
pub fn camp_open_url(url: String) -> CampActionResult {
    match normalize_http_url(&url) {
        Ok(clean) => match shell_open(&clean) {
            Ok(()) => CampActionResult {
                ok: true,
                message: format!("Opened {clean}"),
            },
            Err(err) => CampActionResult {
                ok: false,
                message: err,
            },
        },
        Err(err) => CampActionResult {
            ok: false,
            message: err,
        },
    }
}

fn idle_media_track() -> CampMediaTrack {
    CampMediaTrack {
        id: "gsmtc-idle".to_string(),
        title: "No Active Camp Gramophone Media".to_string(),
        artist: "Windows Media Session Idle".to_string(),
        album: "Play Spotify, browser, or local audio".to_string(),
        duration_sec: 0,
        elapsed_sec: 0,
        playing: false,
    }
}

#[cfg(windows)]
fn query_gsmtc_state_sync() -> Option<CampMediaTrack> {
    use windows::Media::Control::{
        GlobalSystemMediaTransportControlsSessionManager,
        GlobalSystemMediaTransportControlsSessionPlaybackStatus,
    };
    use windows::Win32::System::Com::{CoInitializeEx, CoUninitialize, COINIT_MULTITHREADED};

    let com_ok = unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) }.is_ok();

    let result = (|| -> windows::core::Result<Option<CampMediaTrack>> {
        let manager = GlobalSystemMediaTransportControlsSessionManager::RequestAsync()?.get()?;
        let session = match manager.GetCurrentSession() {
            Ok(s) => s,
            Err(_) => return Ok(None),
        };

        let props = session.TryGetMediaPropertiesAsync()?.get()?;
        let title = props.Title()?.to_string_lossy();
        let artist = props.Artist()?.to_string_lossy();
        let album = props.AlbumTitle()?.to_string_lossy();

        let playing = session
            .GetPlaybackInfo()
            .and_then(|info| info.PlaybackStatus())
            .map(|st| st == GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing)
            .unwrap_or(false);

        let (duration_sec, elapsed_sec) = session
            .GetTimelineProperties()
            .map(|tl| {
                let end = tl.EndTime().map(|t| t.Duration).unwrap_or(0);
                let pos = tl.Position().map(|t| t.Duration).unwrap_or(0);
                (
                    (end / 10_000_000).max(0) as u32,
                    (pos / 10_000_000).max(0) as u32,
                )
            })
            .unwrap_or((0, 0));

        let app_id = session
            .SourceAppUserModelId()
            .map(|s| s.to_string_lossy())
            .unwrap_or_else(|_| "gsmtc".to_string());

        let clean_title = if title.trim().is_empty() {
            "Active Audio Session".to_string()
        } else {
            title
        };
        let clean_artist = if artist.trim().is_empty() {
            app_id.clone()
        } else {
            artist
        };

        Ok(Some(CampMediaTrack {
            id: format!("gsmtc:{app_id}"),
            title: clean_title,
            artist: clean_artist,
            album,
            duration_sec,
            elapsed_sec: elapsed_sec.min(duration_sec.max(elapsed_sec)),
            playing,
        }))
    })();

    if com_ok {
        unsafe { CoUninitialize() };
    }

    result.ok().flatten()
}

#[cfg(windows)]
fn send_media_key_fallback(cmd: &str) {
    use windows::Win32::UI::Input::KeyboardAndMouse::{
        SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, KEYBDINPUT, KEYEVENTF_KEYUP, VIRTUAL_KEY,
        VK_MEDIA_NEXT_TRACK, VK_MEDIA_PLAY_PAUSE, VK_MEDIA_PREV_TRACK,
    };

    let vk: VIRTUAL_KEY = match cmd {
        "next" => VK_MEDIA_NEXT_TRACK,
        "prev" => VK_MEDIA_PREV_TRACK,
        _ => VK_MEDIA_PLAY_PAUSE,
    };

    let inputs = [
        INPUT {
            r#type: INPUT_KEYBOARD,
            Anonymous: INPUT_0 {
                ki: KEYBDINPUT {
                    wVk: vk,
                    wScan: 0,
                    dwFlags: Default::default(),
                    time: 0,
                    dwExtraInfo: 0,
                },
            },
        },
        INPUT {
            r#type: INPUT_KEYBOARD,
            Anonymous: INPUT_0 {
                ki: KEYBDINPUT {
                    wVk: vk,
                    wScan: 0,
                    dwFlags: KEYEVENTF_KEYUP,
                    time: 0,
                    dwExtraInfo: 0,
                },
            },
        },
    ];

    unsafe {
        let _ = SendInput(&inputs, std::mem::size_of::<INPUT>() as i32);
    }
}

#[cfg(windows)]
fn control_gsmtc_sync(cmd: &str) -> bool {
    use windows::Media::Control::GlobalSystemMediaTransportControlsSessionManager;
    use windows::Win32::System::Com::{CoInitializeEx, CoUninitialize, COINIT_MULTITHREADED};

    let com_ok = unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) }.is_ok();
    let handled = (|| -> windows::core::Result<bool> {
        let manager = GlobalSystemMediaTransportControlsSessionManager::RequestAsync()?.get()?;
        let session = match manager.GetCurrentSession() {
            Ok(s) => s,
            Err(_) => return Ok(false),
        };
        let ok = match cmd {
            "next" => session.TrySkipNextAsync()?.get()?,
            "prev" => session.TrySkipPreviousAsync()?.get()?,
            _ => session.TryTogglePlayPauseAsync()?.get()?,
        };
        Ok(ok)
    })()
    .unwrap_or(false);

    if com_ok {
        unsafe { CoUninitialize() };
    }
    handled
}

#[tauri::command]
pub fn camp_get_media_state() -> CampMediaTrack {
    #[cfg(windows)]
    {
        // Run WinRT async calls on a clean MTA worker thread so Tauri's main STA thread never deadlocks
        let handle = std::thread::spawn(query_gsmtc_state_sync);
        if let Ok(Some(track)) = handle.join() {
            return track;
        }
    }
    idle_media_track()
}

#[tauri::command]
pub fn camp_control_media(cmd: String) -> CampMediaTrack {
    #[cfg(windows)]
    {
        let cmd_owned = cmd.clone();
        let handled = std::thread::spawn(move || control_gsmtc_sync(&cmd_owned))
            .join()
            .unwrap_or(false);

        if !handled {
            send_media_key_fallback(&cmd);
        }
        std::thread::sleep(Duration::from_millis(120));
    }
    #[cfg(not(windows))]
    {
        let _ = cmd;
    }

    camp_get_media_state()
}

pub fn is_external_media_playing() -> bool {
    #[cfg(windows)]
    {
        return camp_get_media_state().playing;
    }
    #[cfg(not(windows))]
    {
        false
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn classifies_file_kinds_accurately() {
        assert_eq!(classify_file_kind("camp_atmosphere.glsl"), "shader");
        assert_eq!(classify_file_kind("tauri.conf.json"), "config");
        assert_eq!(classify_file_kind("frontier-folder.ico"), "media");
        assert_eq!(classify_file_kind("DESIGN_TOKENS.md"), "doc");
        assert_eq!(classify_file_kind("camp.rs"), "code");
    }

    #[test]
    fn formats_sizes_and_ages_cleanly() {
        assert_eq!(format_file_size(512), "512 B");
        assert_eq!(format_file_size(2048), "2.0 KB");
        assert_eq!(format_file_size(5 * 1024 * 1024), "5.0 MB");

        assert_eq!(format_relative_age(12), "Just now");
        assert_eq!(format_relative_age(240), "4m ago");
        assert_eq!(format_relative_age(7200), "2h ago");
        assert_eq!(format_relative_age(172800), "2d ago");
    }

    #[test]
    fn parses_git_head_branches_and_normalizes_urls() {
        assert_eq!(parse_git_head_branch("ref: refs/heads/main\n"), "main");
        assert_eq!(
            parse_git_head_branch("ref: refs/heads/feature/living-camp"),
            "feature/living-camp"
        );
        assert_eq!(
            parse_git_head_branch("af51a01889900112233445566778899"),
            "af51a01"
        );

        assert_eq!(
            normalize_http_url("github.com/augastinklazar/frontier-os").unwrap(),
            "https://github.com/augastinklazar/frontier-os"
        );
        assert_eq!(
            normalize_http_url("https://v2.tauri.app").unwrap(),
            "https://v2.tauri.app"
        );
        assert!(normalize_http_url("javascript:alert(1)").is_err());
        assert!(normalize_http_url("   ").is_err());
    }
}
