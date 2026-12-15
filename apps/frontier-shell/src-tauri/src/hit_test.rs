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
                    Ok(rects) => rects.iter().any(|r| {
                        cursor_x >= r.x
                            && cursor_x <= (r.x + r.width)
                            && cursor_y >= r.y
                            && cursor_y <= (r.y + r.height)
                    }),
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

fn read_cursor_logical(window: &WebviewWindow) -> Option<(f64, f64)> {
    #[cfg(windows)]
    {
        use windows::Win32::Foundation::POINT;
        use windows::Win32::UI::WindowsAndMessaging::GetCursorPos;

        let mut pt = POINT::default();
        if unsafe { GetCursorPos(&mut pt) }.is_err() {
            return None;
        }

        let origin = window.outer_position().ok()?;
        let scale = window.scale_factor().unwrap_or(1.0).max(0.5);
        let logical_x = (pt.x as f64 - origin.x as f64) / scale;
        let logical_y = (pt.y as f64 - origin.y as f64) / scale;
        return Some((logical_x, logical_y));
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
