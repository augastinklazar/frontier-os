pub const DEFAULT_MUTED_PROCESSES: &[&str] = &[
    "zoom.exe",
    "ms-teams.exe",
    "teams.exe",
    "discord.exe",
    "obs64.exe",
    "audacity.exe",
    "fl64.exe",
];

pub fn is_muted_process_name(process_name: &str) -> bool {
    let lower = process_name.trim().to_ascii_lowercase();
    DEFAULT_MUTED_PROCESSES.iter().any(|&p| p == lower)
}

pub fn is_fullscreen_or_busy() -> bool {
    #[cfg(windows)]
    {
        use windows::Win32::UI::Shell::{
            SHQueryUserNotificationState, QUNS_BUSY, QUNS_PRESENTATION_MODE,
            QUNS_RUNNING_D3D_FULL_SCREEN,
        };

        if let Ok(state) = unsafe { SHQueryUserNotificationState() } {
            return state == QUNS_BUSY
                || state == QUNS_RUNNING_D3D_FULL_SCREEN
                || state == QUNS_PRESENTATION_MODE;
        }
    }
    false
}

pub fn foreground_process_name() -> Option<String> {
    #[cfg(windows)]
    {
        use windows::core::PWSTR;
        use windows::Win32::Foundation::CloseHandle;
        use windows::Win32::System::Threading::{
            OpenProcess, QueryFullProcessImageNameW, PROCESS_NAME_WIN32,
            PROCESS_QUERY_LIMITED_INFORMATION,
        };
        use windows::Win32::UI::WindowsAndMessaging::{
            GetForegroundWindow, GetWindowThreadProcessId,
        };

        let hwnd = unsafe { GetForegroundWindow() };
        if hwnd.0.is_null() {
            return None;
        }

        let mut pid: u32 = 0;
        unsafe { GetWindowThreadProcessId(hwnd, Some(&mut pid)) };
        if pid == 0 {
            return None;
        }

        let handle = unsafe { OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid) }.ok()?;
        let mut buf = [0u16; 260];
        let mut len = buf.len() as u32;
        let query_res = unsafe {
            QueryFullProcessImageNameW(
                handle,
                PROCESS_NAME_WIN32,
                PWSTR(buf.as_mut_ptr()),
                &mut len,
            )
        };
        unsafe {
            let _ = CloseHandle(handle);
        }

        query_res.ok()?;
        let full_path = String::from_utf16_lossy(&buf[..len as usize]);
        let exe_name = full_path.rsplit(['\\', '/']).next()?.to_string();
        return Some(exe_name);
    }

    #[cfg(not(windows))]
    {
        None
    }
}

pub fn should_suppress_os_foley(user_muted: bool) -> bool {
    if user_muted {
        return true;
    }
    if is_fullscreen_or_busy() {
        return true;
    }
    if let Some(proc_name) = foreground_process_name() {
        if is_muted_process_name(&proc_name) {
            return true;
        }
    }
    false
}

pub fn should_duck_camp_ambience(user_muted: bool, external_media_playing: bool) -> bool {
    if user_muted {
        return true;
    }
    if external_media_playing {
        return true;
    }
    if is_fullscreen_or_busy() {
        return true;
    }
    if let Some(proc_name) = foreground_process_name() {
        if is_muted_process_name(&proc_name) {
            return true;
        }
    }
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn muted_process_matching_is_case_insensitive() {
        assert!(is_muted_process_name("Discord.EXE"));
        assert!(is_muted_process_name("obs64.exe"));
        assert!(is_muted_process_name("  MS-TEAMS.EXE "));
        assert!(is_muted_process_name("FL64.exe"));
        assert!(!is_muted_process_name("explorer.exe"));
        assert!(!is_muted_process_name("wt.exe"));
    }

    #[test]
    fn user_mute_always_suppresses() {
        assert!(should_suppress_os_foley(true));
    }

    #[test]
    fn camp_ambience_ducks_for_mute_or_external_media() {
        assert!(should_duck_camp_ambience(true, false));
        assert!(should_duck_camp_ambience(false, true));
    }
}
