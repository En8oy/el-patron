use std::env;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::Duration;

use serde::Deserialize;

use crate::api::usage::ForegroundApp;

/// Only the class is read from Hyprland's reply, so the window title, which
/// can reveal private content, never reaches the rest of the app.
#[derive(Deserialize)]
struct ActiveWindow {
    class: String,
}

pub fn foreground_app() -> Option<ForegroundApp> {
    parse_active_window(&request("j/activewindow")?)
}

fn request(command: &str) -> Option<String> {
    let socket = PathBuf::from(env::var_os("XDG_RUNTIME_DIR")?)
        .join("hypr")
        .join(env::var_os("HYPRLAND_INSTANCE_SIGNATURE")?)
        .join(".socket.sock");
    let mut stream = UnixStream::connect(socket).ok()?;
    stream.set_read_timeout(Some(Duration::from_secs(1))).ok()?;
    stream.write_all(command.as_bytes()).ok()?;
    let mut reply = String::new();
    stream.read_to_string(&mut reply).ok()?;
    Some(reply)
}

fn parse_active_window(json: &str) -> Option<ForegroundApp> {
    let window: ActiveWindow = serde_json::from_str(json).ok()?;
    if window.class.is_empty() {
        return None;
    }
    Some(ForegroundApp {
        id: window.class.clone(),
        name: window.class,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_app_without_the_title() {
        let app = parse_active_window(r#"{"class":"firefox","title":"My bank"}"#).unwrap();
        assert_eq!((app.id.as_str(), app.name.as_str()), ("firefox", "firefox"));
    }

    #[test]
    fn empty_desktop_or_invalid_reply() {
        assert!(parse_active_window("{}").is_none());
        assert!(parse_active_window("error").is_none());
    }

    #[test]
    fn window_without_a_class() {
        assert!(parse_active_window(r#"{"class":"","title":"My bank"}"#).is_none());
    }
}
