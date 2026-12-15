use windows::core::PWSTR;
use windows::Win32::Foundation::CloseHandle;
use windows::Win32::System::Threading::{
    OpenProcess, QueryFullProcessImageNameW, PROCESS_NAME_WIN32, PROCESS_QUERY_LIMITED_INFORMATION,
};
use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowThreadProcessId};

use crate::api::usage::ForegroundApp;

pub fn foreground_app() -> Option<ForegroundApp> {
    let mut path = [0u16; 1024];
    let mut length = path.len() as u32;
    // SAFETY: the pointers outlive each call, `length` matches the buffer, and
    // the process handle is closed before returning.
    unsafe {
        let window = GetForegroundWindow();
        if window.is_invalid() {
            return None;
        }
        let mut process_id = 0;
        GetWindowThreadProcessId(window, Some(&mut process_id));
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, process_id).ok()?;
        let result = QueryFullProcessImageNameW(
            process,
            PROCESS_NAME_WIN32,
            PWSTR(path.as_mut_ptr()),
            &mut length,
        );
        let _ = CloseHandle(process);
        result.ok()?;
    }
    app_from_path(&String::from_utf16_lossy(&path[..length as usize]))
}

fn app_from_path(path: &str) -> Option<ForegroundApp> {
    let id = path.rsplit('\\').next().filter(|id| !id.is_empty())?;
    Some(ForegroundApp {
        id: id.to_owned(),
        name: id.strip_suffix(".exe").unwrap_or(id).to_owned(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_the_app_after_its_executable() {
        let app = app_from_path(r"C:\Program Files\Mozilla Firefox\firefox.exe").unwrap();
        assert_eq!(
            (app.id.as_str(), app.name.as_str()),
            ("firefox.exe", "firefox")
        );
    }
}
