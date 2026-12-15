#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <cstdlib>
#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

// Returns the monitor given by --monitor when --alert is present, or -1 when
// the app should open as an ordinary window.
static int AlertMonitor(const std::vector<std::string>& arguments) {
  if (std::find(arguments.begin(), arguments.end(), "--alert") ==
      arguments.end()) {
    return -1;
  }
  const std::string prefix = "--monitor=";
  for (const std::string& argument : arguments) {
    if (argument.rfind(prefix, 0) == 0) {
      return std::atoi(argument.c_str() + prefix.size());
    }
  }
  return 0;
}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  const int alert_monitor = AlertMonitor(command_line_arguments);

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"El Patr\u00f3n", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);
  if (alert_monitor >= 0 && !window.CoverMonitor(alert_monitor)) {
    return EXIT_FAILURE;
  }

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
