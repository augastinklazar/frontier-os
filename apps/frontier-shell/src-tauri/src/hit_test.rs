use serde::Deserialize;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;
use tauri::{State, WebviewWindow};

#[derive(Debug, Clone, Deserialize)]
pub struct InteractiveRect {
    #[allow(dead_code)]
    pub id: String,
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

#[derive(Clone)]
pub struct HitTestState {
    rects: Arc<Mutex<Vec<InteractiveRect>>>,
}

impl HitTestState {
    pub fn new() -> Self {
        Self {
            rects: Arc::new(Mutex::new(Vec::new())),
        }
    }

    pub fn update_rects(&self, rects: Vec<InteractiveRect>) {
        if let Ok(mut guard) = self.rects.lock() {
            *guard = rects;
        }
    }

    pub fn start_polling(&self, window: WebviewWindow) {
        let state = self.clone();
        thread::spawn(move || {
            let mut ignoring_cursor = true;
            loop {
                thread::sleep(Duration::from_millis(30));

                let Some((cursor_x, cursor_y)) = read_cursor_logical(&window) else {
                    continue;
                };

                let inside = match state.rects.lock() {
                    Ok(rects) => is_point_in_rects(cursor_x, cursor_y, &rects),
                    Err(_) => false,
                };

                let should_ignore = !inside;
                if should_ignore != ignoring_cursor {
                    if window.set_ignore_cursor_events(should_ignore).is_ok() {
                        ignoring_cursor = should_ignore;
                    }
                }
            }
        });
    }
}

pub fn physical_to_logical(
    cursor_x: i32,
    cursor_y: i32,
    origin_x: i32,
    origin_y: i32,
    scale_factor: f64,
) -> (f64, f64) {
    let scale = scale_factor.max(0.5);
    let logical_x = (cursor_x as f64 - origin_x as f64) / scale;
    let logical_y = (cursor_y as f64 - origin_y as f64) / scale;
    (logical_x, logical_y)
}

pub fn is_point_in_rects(cursor_x: f64, cursor_y: f64, rects: &[InteractiveRect]) -> bool {
    rects.iter().any(|r| {
        cursor_x >= r.x
            && cursor_x <= (r.x + r.width)
            && cursor_y >= r.y
            && cursor_y <= (r.y + r.height)
    })
}

fn read_cursor_logical(window: &WebviewWindow) -> Option<(f64, f64)> {
    #[cfg(windows)]
    {
        use windows::Win32::Foundation::POINT;
        use windows::Win32::UI::WindowsAndMessaging::GetCursorPos;

        let mut pt = POINT::default();
        if unsafe { GetCursorPos(&mut pt) }.is_err() {
            return None;
        }

        let origin = window
            .inner_position()
            .or_else(|_| window.outer_position())
            .ok()?;
        let scale = window.scale_factor().unwrap_or(1.0);
        return Some(physical_to_logical(pt.x, pt.y, origin.x, origin.y, scale));
    }

    #[cfg(not(windows))]
    {
        let _ = window;
        None
    }
}

#[tauri::command]
pub fn report_interactive_rects(state: State<'_, HitTestState>, rects: Vec<InteractiveRect>) {
    state.update_rects(rects);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dpi_scaling_aligns_bottom_left_cores_hud_at_100_125_150_percent() {
        // Logical bottom-left Cores HUD on a 1280x720 logical work area (e.g. 1920x1080 @ 150%)
        let cores_hud = InteractiveRect {
            id: "cores-hud".to_string(),
            x: 20.0,
            y: 590.0,
            width: 190.0,
            height: 110.0,
        };
        let rects = vec![cores_hud];

        // 100% DPI (1.0): physical (100, 640) -> logical (100, 640) inside
        let (lx100, ly100) = physical_to_logical(100, 640, 0, 0, 1.0);
        assert!(is_point_in_rects(lx100, ly100, &rects));

        // 125% DPI (1.25): physical (125, 800) -> logical (100, 640) inside
        let (lx125, ly125) = physical_to_logical(125, 800, 0, 0, 1.25);
        assert!((lx125 - 100.0).abs() < 1e-6 && (ly125 - 640.0).abs() < 1e-6);
        assert!(is_point_in_rects(lx125, ly125, &rects));

        // 150% DPI (1.5) with non-zero work-area offset (0, 60):
        // physical (150, 1020) -> logical (100, 640) inside
        let (lx150, ly150) = physical_to_logical(150, 1020, 0, 60, 1.5);
        assert!((lx150 - 100.0).abs() < 1e-6 && (ly150 - 640.0).abs() < 1e-6);
        assert!(is_point_in_rects(lx150, ly150, &rects));

        // Outside hitbox -> click-through remains enabled
        let (out_x, out_y) = physical_to_logical(600, 400, 0, 0, 1.25);
        assert!(!is_point_in_rects(out_x, out_y, &rects));
    }
}
