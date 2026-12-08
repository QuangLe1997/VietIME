import Carbon
import Cocoa

/// Người dùng bấm mở VietIME.app (Finder, Spotlight): bộ gõ không có cửa sổ, nên tự chọn
/// VietIME làm nguồn nhập và hiện một bảng nhỏ báo kết quả.
final class Launcher: NSObject, NSApplicationDelegate {
    private var panel: NSPanel?
    private var closeTimer: Timer?

    /// App đã chạy sẵn, người dùng mở lại.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        userOpened()
        return false
    }

    /// App chưa chạy. macOS gọi bộ gõ và người dùng mở app gửi cùng một sự kiện, nên đoán theo
    /// nguồn nhập: macOS gọi khi VietIME đang được chọn. Bỏ qua vài phút đầu sau khi bật máy
    /// để lúc đăng nhập không tự đổi nguồn nhập.
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ProcessInfo.processInfo.systemUptime > 180 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            if !AppState.shared.ourSourceSelected() { self.userOpened() }
        }
    }

    private func userOpened() {
        let ok = selectSelf()
        NSLog("VietIME: mở từ người dùng, chọn nguồn nhập %@", ok ? "được" : "không được")
        AppState.shared.refreshStatus()
        let shortcut = AppState.shared.shortcut.symbol
        if ok {
            show(title: "Đã chuyển sang VietIME",
                 body: "Gõ tiếng Việt ngay được.\n\(shortcut): chuyển Việt/Anh.\nCài đặt: bấm chữ V/E trên thanh menu.")
        } else {
            show(title: "Chưa chọn được VietIME",
                 body: "Vào System Settings → Keyboard → Input Sources\n→ Edit… → + → Vietnamese → VietIME.")
        }
    }

    private func selectSelf() -> Bool {
        let id = Bundle.main.bundleIdentifier ?? "local.inputmethod.VietIME"
        let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
        guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource],
              let source = list.first
        else { return false }
        TISEnableInputSource(source)
        return TISSelectInputSource(source) == noErr
    }

    /// Bảng không giành focus, để ô đang gõ vẫn là ô đang gõ; tự đóng sau vài giây.
    private func show(title: String, body: String) {
        closeTimer?.invalidate()
        panel?.close()

        let heading = NSTextField(labelWithString: title)
        heading.font = .boldSystemFont(ofSize: 15)
        let text = NSTextField(labelWithString: body)
        text.alignment = .center
        let stack = NSStackView(views: [heading, text])
        stack.orientation = .vertical
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 24, bottom: 18, right: 24)

        let p = NSPanel(contentRect: NSRect(origin: .zero, size: stack.fittingSize),
                        styleMask: [.titled, .closable, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.title = "VietIME"
        p.contentView = stack
        p.level = .floating
        p.isReleasedWhenClosed = false
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.center()
        p.orderFrontRegardless()
        panel = p

        closeTimer = Timer.scheduledTimer(withTimeInterval: 6, repeats: false) { [weak self] _ in
            self?.panel?.close()
        }
    }
}
