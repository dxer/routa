#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {
constexpr wchar_t kSingleInstanceMutex[] = L"Local\\Routa.SingleInstance";
constexpr wchar_t kShowWindowMessage[] = L"app.routa.SHOW_WINDOW";
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  const bool is_relaunch =
      std::find(command_line_arguments.begin(), command_line_arguments.end(),
                "--relaunch") != command_line_arguments.end();
  const bool start_hidden =
      std::find(command_line_arguments.begin(), command_line_arguments.end(),
                "--minimized") != command_line_arguments.end();

  // Single-instance guard: avoid duplicate tray icons and port/store races.
  // When relaunching elevated, briefly wait for the previous instance to exit.
  HANDLE single_instance_mutex =
      ::CreateMutexW(nullptr, TRUE, kSingleInstanceMutex);
  if (single_instance_mutex != nullptr &&
      ::GetLastError() == ERROR_ALREADY_EXISTS) {
    bool acquired = false;
    if (is_relaunch) {
      DWORD wait = ::WaitForSingleObject(single_instance_mutex, 4000);
      acquired = (wait == WAIT_OBJECT_0 || wait == WAIT_ABANDONED);
    }
    if (!acquired) {
      HWND existing = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"Routa");
      if (existing != nullptr) {
        DWORD existing_pid = 0;
        ::GetWindowThreadProcessId(existing, &existing_pid);
        if (existing_pid != 0) {
          ::AllowSetForegroundWindow(existing_pid);
        }
        UINT show_msg = ::RegisterWindowMessageW(kShowWindowMessage);
        if (show_msg != 0) {
          ::PostMessageW(existing, show_msg, 0, 0);
        } else {
          ::ShowWindow(existing, ::IsIconic(existing) ? SW_RESTORE : SW_SHOW);
          ::SetForegroundWindow(existing);
        }
      }
      ::CloseHandle(single_instance_mutex);
      return EXIT_SUCCESS;
    }
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_hidden);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1120, 780);
  if (!window.Create(L"Routa", origin, size)) {
    if (single_instance_mutex != nullptr) {
      ::CloseHandle(single_instance_mutex);
    }
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  if (single_instance_mutex != nullptr) {
    ::CloseHandle(single_instance_mutex);
  }
  return EXIT_SUCCESS;
}
