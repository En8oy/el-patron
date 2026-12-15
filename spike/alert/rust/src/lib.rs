pub mod api;
mod frb_generated;
#[cfg(target_os = "linux")]
mod hyprland;
#[cfg(target_os = "windows")]
mod windows;
