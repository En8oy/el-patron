/// An app, without anything about what it is showing.
#[derive(Debug, PartialEq)]
pub struct ForegroundApp {
    pub id: String,
    pub name: String,
}

/// The app the person is using, or `None` if there is none or it is unknown.
pub fn foreground_app() -> Option<ForegroundApp> {
    #[cfg(target_os = "linux")]
    return crate::hyprland::foreground_app();
    #[cfg(target_os = "windows")]
    return crate::windows::foreground_app();
    #[cfg(not(any(target_os = "linux", target_os = "windows")))]
    None
}
