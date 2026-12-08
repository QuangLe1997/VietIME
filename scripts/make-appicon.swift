// Vẽ icon app (.icns) cho Finder, Spotlight và các hộp xin quyền.
// swift make-appicon.swift ime|voice <out.icns>
import AppKit

let kind = CommandLine.arguments[1]
let out = URL(fileURLWithPath: CommandLine.arguments[2])
let set = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).iconset")
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

func color(_ r: Int, _ g: Int, _ b: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
}

/// Vẽ trên khung 1024 điểm, hệ thống tự co theo cỡ cần xuất.
func draw() {
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    let colors = kind == "voice"
        ? [color(94, 92, 230), color(40, 38, 140)]
        : [color(235, 64, 52), color(165, 20, 30)]
    NSGradient(colors: colors)!.draw(in: tile, angle: -90)

    if kind == "voice" {
        let config = NSImage.SymbolConfiguration(pointSize: 420, weight: .semibold)
            .applying(.init(paletteColors: [.white]))
        let mic = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)!
            .withSymbolConfiguration(config)!
        let h: CGFloat = 520
        let w = h * mic.size.width / mic.size.height
        mic.draw(in: NSRect(x: 512 - w / 2, y: 512 - h / 2, width: w, height: h))
    } else {
        let text = NSAttributedString(string: "Vi", attributes: [
            .font: NSFont.systemFont(ofSize: 470, weight: .heavy),
            .foregroundColor: NSColor.white,
        ])
        let size = text.size()
        text.draw(at: NSPoint(x: 512 - size.width / 2, y: 512 - size.height / 2))
    }
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: 1024, height: 1024)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try! rep.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
    }
}

let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", out.path]
try! tool.run()
tool.waitUntilExit()
try? FileManager.default.removeItem(at: set)
exit(tool.terminationStatus)
