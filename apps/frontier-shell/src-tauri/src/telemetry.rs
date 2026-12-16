use crate::os_foley::{OsFoleyState, PowerCueTracker};
use serde::Serialize;
use std::collections::VecDeque;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;
use sysinfo::{Networks, System};
use tauri::{AppHandle, Emitter, State};

const HISTORY_LEN: usize = 20;

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct TelemetryHistory {
    pub cpu: Vec<u8>,
    pub ram: Vec<u8>,
    pub battery: Vec<u8>,
    pub network: Vec<u8>,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ShellTelemetry {
    pub cpu_usage: u8,
    pub ram_usage: u8,
    pub ram_used_gb: f64,
    pub ram_total_gb: f64,
    pub battery_percent: u8,
    pub battery_charging: bool,
    pub network_mbps: u8,
    pub gpu_frame_ms: f64,
    pub history: TelemetryHistory,
}

struct CollectorInner {
    system: System,
    networks: Networks,
    cpu_hist: VecDeque<u8>,
    ram_hist: VecDeque<u8>,
    bat_hist: VecDeque<u8>,
    net_hist: VecDeque<u8>,
    latest: ShellTelemetry,
}

#[derive(Clone)]
pub struct TelemetryState {
    inner: Arc<Mutex<CollectorInner>>,
}

impl TelemetryState {
    pub fn new() -> Self {
        let mut system = System::new();
        system.refresh_cpu_usage();
        system.refresh_memory();
        let networks = Networks::new_with_refreshed_list();

        let initial = sample_snapshot(
            &mut system,
            &networks,
            &mut VecDeque::from([20; HISTORY_LEN]),
            &mut VecDeque::from([50; HISTORY_LEN]),
            &mut VecDeque::from([85; HISTORY_LEN]),
            &mut VecDeque::from([8; HISTORY_LEN]),
        );

        let inner = CollectorInner {
            system,
            networks,
            cpu_hist: VecDeque::from(initial.history.cpu.clone()),
            ram_hist: VecDeque::from(initial.history.ram.clone()),
            bat_hist: VecDeque::from(initial.history.battery.clone()),
            net_hist: VecDeque::from(initial.history.network.clone()),
            latest: initial,
        };

        Self {
            inner: Arc::new(Mutex::new(inner)),
        }
    }

    pub fn current(&self) -> ShellTelemetry {
        let guard = self.inner.lock().expect("telemetry mutex poisoned");
        guard.latest.clone()
    }

    pub fn refresh(&self) -> ShellTelemetry {
        let mut guard = self.inner.lock().expect("telemetry mutex poisoned");
        let CollectorInner {
            system,
            networks,
            cpu_hist,
            ram_hist,
            bat_hist,
            net_hist,
            latest,
        } = &mut *guard;

        system.refresh_cpu_usage();
        system.refresh_memory();
        networks.refresh(true);

        *latest = sample_snapshot(system, networks, cpu_hist, ram_hist, bat_hist, net_hist);
        latest.clone()
    }

    pub fn start_streaming(&self, app: AppHandle, foley: OsFoleyState) {
        let state = self.clone();
        thread::spawn(move || {
            let mut power_tracker = PowerCueTracker::default();
            let initial = state.current();
            let _ = power_tracker.evaluate(initial.battery_percent, initial.battery_charging);
            let mut last_ducked: Option<bool> = None;

            loop {
                thread::sleep(Duration::from_millis(1500));
                let snapshot = state.refresh();
                for cue in power_tracker.evaluate(snapshot.battery_percent, snapshot.battery_charging) {
                    foley.play(cue);
                }

                let ducked = crate::audio_guard::should_duck_camp_ambience(
                    foley.is_muted(),
                    crate::camp::is_external_media_playing(),
                );
                if last_ducked != Some(ducked) {
                    last_ducked = Some(ducked);
                    let _ = app.emit("frontier:ambience-duck", ducked);
                }

                if app.emit("frontier:telemetry", &snapshot).is_err() {
                    break;
                }
            }
        });
    }
}

fn push_bounded(queue: &mut VecDeque<u8>, value: u8) -> Vec<u8> {
    if queue.len() >= HISTORY_LEN {
        queue.pop_front();
    }
    queue.push_back(value);
    queue.iter().copied().collect()
}

fn read_battery_status() -> (u8, bool) {
    #[cfg(windows)]
    {
        use windows::Win32::System::Power::{GetSystemPowerStatus, SYSTEM_POWER_STATUS};
        let mut status = SYSTEM_POWER_STATUS::default();
        if unsafe { GetSystemPowerStatus(&mut status) }.is_ok() {
            let charging = status.ACLineStatus == 1 || (status.BatteryFlag & 8) != 0;
            let pct = if status.BatteryLifePercent <= 100 {
                status.BatteryLifePercent
            } else {
                100
            };
            return (pct, charging);
        }
    }
    (100, true)
}

fn sample_snapshot(
    system: &mut System,
    networks: &Networks,
    cpu_hist: &mut VecDeque<u8>,
    ram_hist: &mut VecDeque<u8>,
    bat_hist: &mut VecDeque<u8>,
    net_hist: &mut VecDeque<u8>,
) -> ShellTelemetry {
    let cpu_raw = system.global_cpu_usage().clamp(0.0, 100.0);
    let cpu_usage = cpu_raw.round() as u8;

    let total_bytes = system.total_memory().max(1);
    let used_bytes = system.used_memory();
    let ram_pct = ((used_bytes as f64 / total_bytes as f64) * 100.0).clamp(0.0, 100.0);
    let ram_usage = ram_pct.round() as u8;

    let bytes_per_gb = 1024.0 * 1024.0 * 1024.0;
    let ram_total_gb = ((total_bytes as f64 / bytes_per_gb) * 10.0).round() / 10.0;
    let ram_used_gb = ((used_bytes as f64 / bytes_per_gb) * 10.0).round() / 10.0;

    let (battery_percent, battery_charging) = read_battery_status();

    // sysinfo Networks::received() / transmitted() return bytes since last refresh (~1.5s)
    let total_net_bytes: u64 = networks
        .iter()
        .map(|(_, data)| data.received() + data.transmitted())
        .sum();
    let mbps = ((total_net_bytes as f64 * 8.0) / (1_500_000.0)).clamp(0.0, 100.0);
    let network_mbps = mbps.round() as u8;

    // Lightweight estimated compositing frame-time metric for Intel Iris Xe HUD display
    let gpu_frame_ms = ((6.4 + (cpu_raw as f64 / 100.0) * 5.6) * 10.0).round() / 10.0;

    let history = TelemetryHistory {
        cpu: push_bounded(cpu_hist, cpu_usage),
        ram: push_bounded(ram_hist, ram_usage),
        battery: push_bounded(bat_hist, battery_percent),
        network: push_bounded(net_hist, network_mbps),
    };

    ShellTelemetry {
        cpu_usage,
        ram_usage,
        ram_used_gb,
        ram_total_gb,
        battery_percent,
        battery_charging,
        network_mbps,
        gpu_frame_ms,
        history,
    }
}

#[tauri::command]
pub fn get_telemetry(state: State<'_, TelemetryState>) -> ShellTelemetry {
    state.current()
}
