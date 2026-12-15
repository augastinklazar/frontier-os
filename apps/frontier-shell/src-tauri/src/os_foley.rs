use crate::audio_guard;
use rodio::{Decoder, OutputStream, Sink};
use serde::Serialize;
use std::io::Cursor;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{mpsc, Arc, OnceLock};
use std::thread;
use std::time::{Duration, Instant};
use tauri::State;

const FOCUS_DEBOUNCE_MS: u64 = 140;
const PITCH_MIN: f32 = 0.96;
const PITCH_MAX: f32 = 1.04;
const DEFAULT_VOLUME: f32 = 0.45;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum FoleyCue {
    WindowFocus,
    WindowMinimize,
    WindowRestore,
    PowerAcConnect,
    PowerAcDisconnect,
    BatteryLow,
    #[allow(dead_code)]
    UsbConnect,
    #[allow(dead_code)]
    UsbDisconnect,
    #[allow(dead_code)]
    ToastTelegram,
}

impl FoleyCue {
    pub fn bytes(self) -> &'static [u8] {
        match self {
            FoleyCue::WindowFocus => include_bytes!("../resources/foley/window-focus.wav"),
            FoleyCue::WindowMinimize => include_bytes!("../resources/foley/window-minimize.wav"),
            FoleyCue::WindowRestore => include_bytes!("../resources/foley/window-restore.wav"),
            FoleyCue::PowerAcConnect => include_bytes!("../resources/foley/power-ac-connect.wav"),
            FoleyCue::PowerAcDisconnect => {
                include_bytes!("../resources/foley/power-ac-disconnect.wav")
            }
            FoleyCue::BatteryLow => include_bytes!("../resources/foley/battery-low.wav"),
            FoleyCue::UsbConnect => include_bytes!("../resources/foley/usb-connect.wav"),
            FoleyCue::UsbDisconnect => include_bytes!("../resources/foley/usb-disconnect.wav"),
            FoleyCue::ToastTelegram => include_bytes!("../resources/foley/toast-telegram.wav"),
        }
    }
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FoleyStateSnapshot {
    pub muted: bool,
    pub volume: f32,
    pub suppressed: bool,
}

enum AudioCommand {
    Play(FoleyCue),
    Shutdown,
}

struct SharedFoley {
    muted: AtomicBool,
    volume_bits: AtomicU32,
    hook_thread_id: AtomicU32,
    rng_state: AtomicU32,
}

#[derive(Clone)]
pub struct OsFoleyState {
    shared: Arc<SharedFoley>,
    tx: mpsc::Sender<AudioCommand>,
}

static HOOK_DISPATCH: OnceLock<OsFoleyState> = OnceLock::new();

impl OsFoleyState {
    pub fn new() -> Self {
        let shared = Arc::new(SharedFoley {
            muted: AtomicBool::new(false),
            volume_bits: AtomicU32::new(DEFAULT_VOLUME.to_bits()),
            hook_thread_id: AtomicU32::new(0),
            rng_state: AtomicU32::new(0x1899_0411),
        });

        let (tx, rx) = mpsc::channel::<AudioCommand>();
        let worker_shared = Arc::clone(&shared);

        thread::spawn(move || {
            let Ok((_stream, stream_handle)) = OutputStream::try_default() else {
                // Drain channel without panicking if host has no active audio output device
                while let Ok(cmd) = rx.recv() {
                    if matches!(cmd, AudioCommand::Shutdown) {
                        break;
                    }
                }
                return;
            };

            while let Ok(cmd) = rx.recv() {
                match cmd {
                    AudioCommand::Shutdown => break,
                    AudioCommand::Play(cue) => {
                        let user_muted = worker_shared.muted.load(Ordering::Relaxed);
                        if audio_guard::should_suppress_os_foley(user_muted) {
                            continue;
                        }

                        let vol = f32::from_bits(worker_shared.volume_bits.load(Ordering::Relaxed));
                        if vol <= 0.001 {
                            continue;
                        }

                        let speed = next_pitch_factor(&worker_shared.rng_state);
                        let buf: &'static [u8] = cue.bytes();
                        if let Ok(source) = Decoder::new_wav(Cursor::new(buf)) {
                            if let Ok(sink) = Sink::try_new(&stream_handle) {
                                sink.set_volume(vol);
                                sink.set_speed(speed);
                                sink.append(source);
                                sink.detach();
                            }
                        }
                    }
                }
            }
        });

        Self { shared, tx }
    }

    pub fn play(&self, cue: FoleyCue) {
        let _ = self.tx.send(AudioCommand::Play(cue));
    }

    pub fn is_muted(&self) -> bool {
        self.shared.muted.load(Ordering::Relaxed)
    }

    pub fn set_muted(&self, muted: bool) {
        self.shared.muted.store(muted, Ordering::Relaxed);
    }

    pub fn toggle_muted(&self) -> bool {
        let prev = self.shared.muted.fetch_xor(true, Ordering::Relaxed);
        !prev
    }

    pub fn volume(&self) -> f32 {
        f32::from_bits(self.shared.volume_bits.load(Ordering::Relaxed))
    }

    pub fn set_volume(&self, volume: f32) {
        let clamped = volume.clamp(0.0, 1.0);
        self.shared
            .volume_bits
            .store(clamped.to_bits(), Ordering::Relaxed);
    }

    pub fn snapshot(&self) -> FoleyStateSnapshot {
        let muted = self.is_muted();
        FoleyStateSnapshot {
            muted,
            volume: self.volume(),
            suppressed: audio_guard::should_suppress_os_foley(muted),
        }
    }

    pub fn start_win_event_hook(&self) {
        let _ = HOOK_DISPATCH.set(self.clone());

        #[cfg(windows)]
        {
            let shared = Arc::clone(&self.shared);
            thread::spawn(move || {
                use windows::Win32::System::Threading::GetCurrentThreadId;
                use windows::Win32::UI::Accessibility::{SetWinEventHook, UnhookWinEvent};
                use windows::Win32::UI::WindowsAndMessaging::{
                    DispatchMessageW, GetMessageW, TranslateMessage, MSG,
                };

                const EVENT_SYSTEM_FOREGROUND: u32 = 0x0003;
                const EVENT_SYSTEM_MINIMIZESTART: u32 = 0x0016;
                const EVENT_SYSTEM_MINIMIZEEND: u32 = 0x0017;
                const WINEVENT_OUTOFCONTEXT: u32 = 0x0000;
                const WINEVENT_SKIPOWNPROCESS: u32 = 0x0002;

                let tid = unsafe { GetCurrentThreadId() };
                shared.hook_thread_id.store(tid, Ordering::Relaxed);

                let flags = WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS;
                let hook_fg = unsafe {
                    SetWinEventHook(
                        EVENT_SYSTEM_FOREGROUND,
                        EVENT_SYSTEM_FOREGROUND,
                        None,
                        Some(win_event_callback),
                        0,
                        0,
                        flags,
                    )
                };
                let hook_min = unsafe {
                    SetWinEventHook(
                        EVENT_SYSTEM_MINIMIZESTART,
                        EVENT_SYSTEM_MINIMIZEEND,
                        None,
                        Some(win_event_callback),
                        0,
                        0,
                        flags,
                    )
                };

                let mut msg = MSG::default();
                while unsafe { GetMessageW(&mut msg, None, 0, 0) }.as_bool() {
                    unsafe {
                        let _ = TranslateMessage(&msg);
                        DispatchMessageW(&msg);
                    }
                }

                if !hook_fg.is_invalid() {
                    unsafe {
                        let _ = UnhookWinEvent(hook_fg);
                    }
                }
                if !hook_min.is_invalid() {
                    unsafe {
                        let _ = UnhookWinEvent(hook_min);
                    }
                }
            });
        }
    }

    pub fn shutdown(&self) {
        #[cfg(windows)]
        {
            use windows::Win32::Foundation::{LPARAM, WPARAM};
            use windows::Win32::UI::WindowsAndMessaging::{PostThreadMessageW, WM_QUIT};

            let tid = self.shared.hook_thread_id.swap(0, Ordering::Relaxed);
            if tid != 0 {
                unsafe {
                    let _ = PostThreadMessageW(tid, WM_QUIT, WPARAM(0), LPARAM(0));
                }
            }
        }
        let _ = self.tx.send(AudioCommand::Shutdown);
    }
}

fn next_pitch_factor(rng_state: &AtomicU32) -> f32 {
    // Atomic xorshift32 PRNG in [PITCH_MIN, PITCH_MAX]
    let mut x = rng_state.load(Ordering::Relaxed);
    if x == 0 {
        x = 0x1899_0411;
    }
    x ^= x << 13;
    x ^= x >> 17;
    x ^= x << 5;
    rng_state.store(x, Ordering::Relaxed);

    let unit = (x as f32) / (u32::MAX as f32);
    PITCH_MIN + unit * (PITCH_MAX - PITCH_MIN)
}

#[derive(Debug)]
pub struct FocusDebouncer {
    last_focus_at: Option<Instant>,
    cooldown: Duration,
}

impl FocusDebouncer {
    pub fn new(cooldown_ms: u64) -> Self {
        Self {
            last_focus_at: None,
            cooldown: Duration::from_millis(cooldown_ms),
        }
    }

    pub fn should_fire(&mut self, now: Instant) -> bool {
        if let Some(prev) = self.last_focus_at {
            if now.duration_since(prev) < self.cooldown {
                return false;
            }
        }
        self.last_focus_at = Some(now);
        true
    }
}

#[derive(Debug, Default)]
pub struct PowerCueTracker {
    prev_charging: Option<bool>,
    low_battery_alerted: bool,
}

impl PowerCueTracker {
    pub fn evaluate(&mut self, battery_percent: u8, battery_charging: bool) -> Vec<FoleyCue> {
        let mut cues = Vec::new();

        if let Some(was_charging) = self.prev_charging {
            if !was_charging && battery_charging {
                cues.push(FoleyCue::PowerAcConnect);
            } else if was_charging && !battery_charging {
                cues.push(FoleyCue::PowerAcDisconnect);
            }
        }
        self.prev_charging = Some(battery_charging);

        if battery_charging || battery_percent >= 25 {
            self.low_battery_alerted = false;
        } else if !battery_charging && battery_percent < 20 && !self.low_battery_alerted {
            self.low_battery_alerted = true;
            cues.push(FoleyCue::BatteryLow);
        }

        cues
    }
}

#[cfg(windows)]
unsafe extern "system" fn win_event_callback(
    _hook: windows::Win32::UI::Accessibility::HWINEVENTHOOK,
    event: u32,
    hwnd: windows::Win32::Foundation::HWND,
    id_object: i32,
    id_child: i32,
    _id_event_thread: u32,
    _dwms_event_time: u32,
) {
    use std::cell::RefCell;
    use windows::Win32::UI::WindowsAndMessaging::{
        GetAncestor, GetWindowThreadProcessId, IsWindowVisible, GA_ROOT, OBJID_WINDOW,
    };

    const EVENT_SYSTEM_FOREGROUND: u32 = 0x0003;
    const EVENT_SYSTEM_MINIMIZESTART: u32 = 0x0016;
    const EVENT_SYSTEM_MINIMIZEEND: u32 = 0x0017;

    if hwnd.0.is_null() || id_object != OBJID_WINDOW.0 || id_child != 0 {
        return;
    }

    if !IsWindowVisible(hwnd).as_bool() || GetAncestor(hwnd, GA_ROOT) != hwnd {
        return;
    }

    let mut win_pid: u32 = 0;
    GetWindowThreadProcessId(hwnd, Some(&mut win_pid));
    if win_pid == 0 || win_pid == std::process::id() {
        return;
    }

    let Some(foley) = HOOK_DISPATCH.get() else {
        return;
    };

    thread_local! {
        static DEBOUNCER: RefCell<FocusDebouncer> = RefCell::new(FocusDebouncer::new(FOCUS_DEBOUNCE_MS));
    }

    match event {
        EVENT_SYSTEM_FOREGROUND => {
            let allow = DEBOUNCER.with(|d| d.borrow_mut().should_fire(Instant::now()));
            if allow {
                foley.play(FoleyCue::WindowFocus);
            }
        }
        EVENT_SYSTEM_MINIMIZESTART => {
            foley.play(FoleyCue::WindowMinimize);
        }
        EVENT_SYSTEM_MINIMIZEEND => {
            foley.play(FoleyCue::WindowRestore);
        }
        _ => {}
    }
}

#[tauri::command]
pub fn set_foley_muted(state: State<'_, OsFoleyState>, muted: bool) -> FoleyStateSnapshot {
    state.set_muted(muted);
    state.snapshot()
}

#[tauri::command]
pub fn set_foley_volume(state: State<'_, OsFoleyState>, volume: f32) -> FoleyStateSnapshot {
    state.set_volume(volume);
    state.snapshot()
}

#[tauri::command]
pub fn get_foley_state(state: State<'_, OsFoleyState>) -> FoleyStateSnapshot {
    state.snapshot()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pitch_randomization_stays_within_bounds() {
        let seed = AtomicU32::new(0x1899_0411);
        for _ in 0..250 {
            let speed = next_pitch_factor(&seed);
            assert!(
                (PITCH_MIN..=PITCH_MAX).contains(&speed),
                "pitch speed {speed} out of range"
            );
        }
    }

    #[test]
    fn focus_debouncer_blocks_burst_under_140ms() {
        let mut debouncer = FocusDebouncer::new(FOCUS_DEBOUNCE_MS);
        let t0 = Instant::now();
        assert!(debouncer.should_fire(t0));
        assert!(!debouncer.should_fire(t0 + Duration::from_millis(45)));
        assert!(!debouncer.should_fire(t0 + Duration::from_millis(139)));
        assert!(debouncer.should_fire(t0 + Duration::from_millis(140)));
    }

    #[test]
    fn power_tracker_detects_ac_and_low_battery_once() {
        let mut tracker = PowerCueTracker::default();
        assert!(tracker.evaluate(80, false).is_empty());
        assert_eq!(tracker.evaluate(80, true), vec![FoleyCue::PowerAcConnect]);
        assert_eq!(
            tracker.evaluate(80, false),
            vec![FoleyCue::PowerAcDisconnect]
        );
        assert_eq!(tracker.evaluate(18, false), vec![FoleyCue::BatteryLow]);
        assert!(tracker.evaluate(15, false).is_empty());
        assert_eq!(tracker.evaluate(15, true), vec![FoleyCue::PowerAcConnect]);
        assert_eq!(
            tracker.evaluate(15, false),
            vec![FoleyCue::PowerAcDisconnect, FoleyCue::BatteryLow]
        );
    }

    #[test]
    fn embedded_wav_buffers_are_valid_48khz_mono_40_to_220ms() {
        let cues = [
            FoleyCue::WindowFocus,
            FoleyCue::WindowMinimize,
            FoleyCue::WindowRestore,
            FoleyCue::PowerAcConnect,
            FoleyCue::PowerAcDisconnect,
            FoleyCue::BatteryLow,
            FoleyCue::UsbConnect,
            FoleyCue::UsbDisconnect,
            FoleyCue::ToastTelegram,
        ];

        for cue in cues {
            let raw = cue.bytes();
            assert_eq!(&raw[0..4], b"RIFF");
            assert_eq!(&raw[8..12], b"WAVE");
            let channels = u16::from_le_bytes([raw[22], raw[23]]);
            let sample_rate = u32::from_le_bytes([raw[24], raw[25], raw[26], raw[27]]);
            let bits = u16::from_le_bytes([raw[34], raw[35]]);
            let data_bytes = u32::from_le_bytes([raw[40], raw[41], raw[42], raw[43]]);
            let duration_ms = (data_bytes as f64 / 2.0 / sample_rate as f64) * 1000.0;
            assert_eq!(channels, 1);
            assert_eq!(sample_rate, 48_000);
            assert_eq!(bits, 16);
            assert!(
                (40.0..=220.0).contains(&duration_ms),
                "duration {duration_ms}ms outside 40..220ms"
            );
        }
    }
}
