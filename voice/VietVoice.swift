// VietVoice: giữ ⌥ phải để nói, thả ra thì chữ được dán vào ô đang gõ.
// Nhận giọng chạy trên máy (worker.py), âm thanh không gửi đi đâu.
import AVFoundation
import Cocoa

let support = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Library/Application Support/VietVoice")

// MARK: - Tiến trình nhận giọng

final class Worker {
    private let process = Process()
    private let input = Pipe()
    private var buffer = Data()
    private var waiting: [(Result<String, Error>) -> Void] = []
    private(set) var ready = false
    var onReady: () -> Void = {}
    var onExit: () -> Void = {}

    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    func start() throws {
        let output = Pipe()
        process.executableURL = support.appendingPathComponent("venv/bin/python")
        process.arguments = [Bundle.main.path(forResource: "worker", ofType: "py")!]
        process.standardInput = input
        process.standardOutput = output
        let log = support.appendingPathComponent("worker.log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        process.standardError = try FileHandle(forWritingTo: log)
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            DispatchQueue.main.async { self?.receive(data) }
        }
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.ready = false
                self.waiting.forEach { $0(.failure(Failure(errorDescription: "Bộ nhận giọng đã dừng"))) }
                self.waiting = []
                self.onExit()
            }
        }
        try process.run()
    }

    private func receive(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 0x0A) {
            let line = Data(buffer[buffer.startIndex..<end])
            buffer = Data(buffer[buffer.index(after: end)...])
            guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if obj["ready"] != nil {
                ready = true
                onReady()
            } else if !waiting.isEmpty {
                let done = waiting.removeFirst()
                if let text = obj["text"] as? String {
                    done(.success(text))
                } else {
                    done(.failure(Failure(errorDescription: obj["error"] as? String ?? "Lỗi không rõ")))
                }
            }
        }
    }

    func transcribe(_ samples: [Float], done: @escaping (Result<String, Error>) -> Void) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("vietvoice-\(UUID().uuidString).pcm")
        do {
            try samples.withUnsafeBufferPointer { Data(buffer: $0) }.write(to: file)
        } catch {
            return done(.failure(error))
        }
        waiting.append { result in
            try? FileManager.default.removeItem(at: file)   // không giữ ghi âm
            done(result)
        }
        input.fileHandleForWriting.write(Data((file.path + "\n").utf8))
    }
}

// MARK: - Ghi âm

final class Recorder {
    private var engine: AVAudioEngine?
    private var samples: [Float] = []
    private let lock = NSLock()
    private let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!

    func start() throws {
        let engine = AVAudioEngine()   // tạo mới mỗi lần để theo đúng mic đang chọn
        let node = engine.inputNode
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, let converter = AVAudioConverter(from: format, to: target) else {
            throw Worker.Failure(errorDescription: "Không mở được mic")
        }
        samples = []
        node.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buf, _ in
            guard let self else { return }
            let capacity = AVAudioFrameCount(Double(buf.frameLength) * 16000 / format.sampleRate) + 64
            guard let out = AVAudioPCMBuffer(pcmFormat: self.target, frameCapacity: capacity) else { return }
            var given = false
            converter.convert(to: out, error: nil) { _, status in
                status.pointee = given ? .noDataNow : .haveData
                if given { return nil }
                given = true
                return buf
            }
            guard let data = out.floatChannelData else { return }
            self.lock.lock()
            self.samples.append(contentsOf: UnsafeBufferPointer(start: data[0], count: Int(out.frameLength)))
            self.lock.unlock()
        }
        engine.prepare()
        try engine.start()
        self.engine = engine
    }

    func stop() -> [Float] {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        lock.lock()
        defer { lock.unlock() }
        return samples
    }
}

// MARK: - Bảng nhỏ báo trạng thái, không giành focus

final class HUD {
    private let panel: NSPanel
    private let label = NSTextField(labelWithString: "")
    private var timer: Timer?

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 44),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let box = NSView(frame: panel.contentLayoutRect)
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor(white: 0.08, alpha: 0.9).cgColor
        box.layer?.cornerRadius = 12
        label.frame = NSRect(x: 12, y: 12, width: 396, height: 20)
        label.alignment = .center
        label.textColor = .white
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.lineBreakMode = .byTruncatingTail
        box.addSubview(label)
        panel.contentView = box
    }

    func show(_ text: String, for seconds: TimeInterval? = nil) {
        timer?.invalidate()
        label.stringValue = text
        if let screen = NSScreen.main {
            panel.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - 210, y: screen.visibleFrame.minY + 80))
        }
        panel.orderFrontRegardless()
        if let seconds {
            timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in self?.hide() }
        }
    }

    func hide() { panel.orderOut(nil) }
}

// MARK: - Dán vào ô đang gõ

func paste(_ text: String) -> Bool {
    let board = NSPasteboard.general
    let old: [NSPasteboardItem] = (board.pasteboardItems ?? []).map { item in
        let copy = NSPasteboardItem()
        for type in item.types {
            if let data = item.data(forType: type) { copy.setData(data, forType: type) }
        }
        return copy
    }
    board.clearContents()
    board.setString(text, forType: .string)
    guard AXIsProcessTrusted() else { return false }   // chưa có quyền: để trong clipboard
    let mine = board.changeCount
    let source = CGEventSource(stateID: .privateState)
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: source, virtualKey: 9 /* V */, keyDown: down)
        event?.flags = .maskCommand
        event?.post(tap: .cghidEventTap)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        guard board.changeCount == mine, !old.isEmpty else { return }
        board.clearContents()
        board.writeObjects(old)
    }
    return true
}

// MARK: - App

final class App: NSObject, NSApplicationDelegate {
    private let worker = Worker()
    private let recorder = Recorder()
    private let hud = HUD()
    private var status: NSStatusItem!
    private var recording = false
    private var limit: Timer?
    private var trustTimer: Timer?
    private var monitors: [Any] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.title = "🎙…"
        let menu = NSMenu()
        menu.addItem(withTitle: "Giữ ⌥ phải để nói", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Sửa danh sách thuật ngữ", action: #selector(openTerms), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Thoát VietVoice", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        status.menu = menu

        worker.onReady = { [weak self] in
            self?.status.button?.title = "🎙"
            self?.hud.show("VietVoice sẵn sàng: giữ ⌥ phải để nói", for: 3)
        }
        worker.onExit = { [weak self] in self?.status.button?.title = "🎙✕" }
        do { try worker.start() } catch {
            hud.show("Không chạy được bộ nhận giọng: \(error.localizedDescription)", for: 8)
        }

        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(options) {
            listen()
        } else {
            // Người dùng bật quyền Accessibility xong thì mới nghe được phím.
            trustTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
                guard AXIsProcessTrusted() else { return }
                timer.invalidate()
                self?.listen()
            }
        }
    }

    private func listen() {
        let handle: (NSEvent) -> Void = { [weak self] event in
            guard let self else { return }
            if event.type == .flagsChanged, event.keyCode == 61 /* ⌥ phải */ {
                let others: NSEvent.ModifierFlags = [.command, .control, .shift]
                if event.modifierFlags.contains(.option), event.modifierFlags.isDisjoint(with: others) {
                    self.begin()
                } else if !event.modifierFlags.contains(.option) {
                    self.finish()
                }
            } else if event.type == .keyDown, self.recording {
                self.cancel()   // đang dùng ⌥ làm phím tắt hoặc bấm Esc
            }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown], handler: handle) {
            monitors.append(m)
        }
    }

    private func begin() {
        guard !recording else { return }
        guard worker.ready else { return hud.show("Đang nạp model, chờ chút…", for: 2) }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            return hud.show("Chưa có quyền mic: System Settings → Privacy → Microphone", for: 6)
        }
        do { try recorder.start() } catch {
            return hud.show(error.localizedDescription, for: 4)
        }
        recording = true
        status.button?.title = "🔴"
        hud.show("🔴 Đang nghe… thả ⌥ để chèn chữ")
        limit = Timer.scheduledTimer(withTimeInterval: 60, repeats: false) { [weak self] _ in self?.finish() }
    }

    private func stopRecording() -> [Float] {
        recording = false
        limit?.invalidate()
        status.button?.title = "🎙"
        return recorder.stop()
    }

    private func cancel() {
        _ = stopRecording()
        hud.hide()
    }

    private func finish() {
        guard recording else { return }
        let samples = stopRecording()
        hud.show("Đang chép lời…")
        worker.transcribe(samples) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let text) where text.isEmpty:
                self.hud.show("Không nghe thấy tiếng nói", for: 2)
            case .success(let text):
                if paste(text + " ") {
                    self.hud.hide()
                } else {
                    self.hud.show("Đã chép vào clipboard, bấm ⌘V", for: 4)
                }
            case .failure(let error):
                self.hud.show("Lỗi: \(error.localizedDescription)", for: 6)
            }
        }
    }

    @objc private func openTerms() {
        NSWorkspace.shared.open(support.appendingPathComponent("terms.txt"))
    }
}

// VietVoice --transcribe file.pcm : thử đường app → worker mà không cần mic.
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--transcribe" {
    let worker = Worker()
    let data = try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
    let samples = data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    worker.onReady = {
        let start = Date()
        worker.transcribe(samples) { result in
            print(String(format: "%.2fs", Date().timeIntervalSince(start)), result)
            exit(0)
        }
    }
    try! worker.start()
    RunLoop.main.run(until: Date().addingTimeInterval(120))
    exit(1)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
app.run()
