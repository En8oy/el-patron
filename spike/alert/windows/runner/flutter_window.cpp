#include "flutter_window.h"

#include <optional>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr UINT_PTR kStayOnTopTimer = 1;

// The monitor count and the alerts must use the same list, so that every index
// refers to the same monitor.
std::vector<RECT> Monitors() {
  std::vector<RECT> monitors;
  ::EnumDisplayMonitors(
      nullptr, nullptr,
      [](HMONITOR, HDC, LPRECT bounds, LPARAM data) -> BOOL {
        reinterpret_cast<std::vector<RECT>*>(data)->push_back(*bounds);
        return TRUE;
      },
      reinterpret_cast<LPARAM>(&monitors));
  return monitors;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::CoverMonitor(int index) {
  const std::vector<RECT> monitors = Monitors();
  if (index < 0 || static_cast<size_t>(index) >= monitors.size()) {
    return false;
  }
  monitor_ = monitors[index];
  is_alert_ = true;

  // The window is still hidden, so its borders never show.
  ::SetWindowLongPtr(GetHandle(), GWL_STYLE, WS_POPUP);
  ::SetWindowLongPtr(GetHandle(), GWL_EXSTYLE,
                     WS_EX_TOPMOST | WS_EX_TOOLWINDOW);
  StayOnTop();
  return ::SetTimer(GetHandle(), kStayOnTopTimer, 1000, nullptr) != 0;
}

void FlutterWindow::StayOnTop() {
  ::SetWindowPos(GetHandle(), HWND_TOPMOST, monitor_.left, monitor_.top,
                 monitor_.right - monitor_.left, monitor_.bottom - monitor_.top,
                 SWP_NOACTIVATE | SWP_FRAMECHANGED);
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  platform_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "elpatron/platform",
          &flutter::StandardMethodCodec::GetInstance());
  platform_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "monitorCount") {
          result->Success(
              flutter::EncodableValue(static_cast<int>(Monitors().size())));
        } else {
          result->NotImplemented();
        }
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  platform_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (is_alert_) {
    switch (message) {
      case WM_CLOSE:
        return 0;
      case WM_TIMER:
        if (wparam == kStayOnTopTimer) {
          // The monitor was unplugged. Exiting lets the supervisor decide.
          if (!::MonitorFromRect(&monitor_, MONITOR_DEFAULTTONULL)) {
            ::ExitProcess(EXIT_FAILURE);
          }
          StayOnTop();
          return 0;
        }
        break;
      case WM_DPICHANGED:
        // Windows suggests a scaled size, but the alert must fill the monitor.
        StayOnTop();
        return 0;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
