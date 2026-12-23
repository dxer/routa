#include "flutter_window.h"

#include <wininet.h>

#include <cstdlib>
#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr wchar_t kShowWindowMessage[] = L"app.routa.SHOW_WINDOW";
constexpr wchar_t kProxyRegPath[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings";

std::wstring Utf8ToWide(const std::string& input) {
  if (input.empty()) return {};
  int size = ::MultiByteToWideChar(CP_UTF8, 0, input.data(),
                                   static_cast<int>(input.size()), nullptr, 0);
  if (size <= 0) return {};
  std::wstring out(static_cast<size_t>(size), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, input.data(),
                        static_cast<int>(input.size()), out.data(), size);
  return out;
}

// Restores system proxy values synchronously on WM_ENDSESSION so shutdown or
// logoff never leaves the user with a stale dead proxy.
void RestoreSystemProxyOnShutdown() {
  wchar_t app_data[MAX_PATH] = {};
  DWORD len = ::GetEnvironmentVariableW(L"APPDATA", app_data, MAX_PATH);
  if (len == 0 || len >= MAX_PATH) return;

  std::wstring runtime_dir = std::wstring(app_data) + L"\\Routa\\runtime";
  std::wstring plain_backup = runtime_dir + L"\\system_proxy_restore.txt";
  std::wstring json_backup = runtime_dir + L"\\system_proxy_backup.json";

  HANDLE file = ::CreateFileW(plain_backup.c_str(), GENERIC_READ,
                              FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                              FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) return;

  char buffer[4096];
  DWORD bytes_read = 0;
  BOOL ok = ::ReadFile(file, buffer, sizeof(buffer) - 1, &bytes_read, nullptr);
  ::CloseHandle(file);
  if (!ok || bytes_read == 0) return;
  buffer[bytes_read] = '\0';

  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kProxyRegPath, 0, KEY_SET_VALUE,
                      &key) != ERROR_SUCCESS) {
    return;
  }

  std::string content(buffer, bytes_read);
  size_t pos = 0;
  while (pos < content.size()) {
    size_t end = content.find('\n', pos);
    if (end == std::string::npos) end = content.size();
    std::string line = content.substr(pos, end - pos);
    if (!line.empty() && line.back() == '\r') line.pop_back();
    pos = end + 1;

    size_t eq = line.find('=');
    if (eq == std::string::npos) continue;
    std::string name = line.substr(0, eq);
    std::string value = line.substr(eq + 1);

    if (name == "ProxyEnable") {
      if (value.empty()) {
        ::RegDeleteValueW(key, L"ProxyEnable");
      } else {
        DWORD dword = static_cast<DWORD>(std::strtoul(value.c_str(), nullptr, 0));
        ::RegSetValueExW(key, L"ProxyEnable", 0, REG_DWORD,
                         reinterpret_cast<const BYTE*>(&dword), sizeof(dword));
      }
    } else if (name == "ProxyServer" || name == "ProxyOverride") {
      std::wstring wname = Utf8ToWide(name);
      if (value.empty()) {
        ::RegDeleteValueW(key, wname.c_str());
      } else {
        std::wstring wval = Utf8ToWide(value);
        DWORD byte_size = static_cast<DWORD>((wval.size() + 1) * sizeof(wchar_t));
        ::RegSetValueExW(key, wname.c_str(), 0, REG_SZ,
                         reinterpret_cast<const BYTE*>(wval.c_str()),
                         byte_size);
      }
    }
  }

  ::RegCloseKey(key);
  ::InternetSetOptionW(nullptr, INTERNET_OPTION_SETTINGS_CHANGED, nullptr, 0);
  ::InternetSetOptionW(nullptr, INTERNET_OPTION_REFRESH, nullptr, 0);
  ::DeleteFileW(plain_backup.c_str());
  ::DeleteFileW(json_backup.c_str());
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             bool start_hidden)
    : project_(project), start_hidden_(start_hidden) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  show_window_message_ = ::RegisterWindowMessageW(kShowWindowMessage);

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

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!this->start_hidden_) {
      this->Show();
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (show_window_message_ != 0 && message == show_window_message_) {
    ::ShowWindow(hwnd, ::IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
    ::SetForegroundWindow(hwnd);
    return 0;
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
    case WM_QUERYENDSESSION:
      return TRUE;
    case WM_ENDSESSION:
      if (wparam == TRUE) {
        RestoreSystemProxyOnShutdown();
      }
      return 0;
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
