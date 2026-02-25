#!/usr/bin/env swift
import AppKit

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let iconsetPath = "\(outputDir)/AppIcon.iconset"

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

try! FileManager.default.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

for (size, name) in sizes {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s))
    image.lockFocus()

    // 背景: 青グラデーション角丸
    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.05
    let path = NSBezierPath(
        roundedRect: rect.insetBy(dx: inset, dy: inset),
        xRadius: s * 0.2, yRadius: s * 0.2
    )
    let gradient = NSGradient(
        starting: NSColor(red: 0.25, green: 0.55, blue: 0.95, alpha: 1.0),
        ending: NSColor(red: 0.15, green: 0.30, blue: 0.70, alpha: 1.0)
    )!
    gradient.draw(in: path, angle: -45)

    // "G" の文字
    let fontSize = s * 0.55
    let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
    ]
    let text = "G"
    let textSize = text.size(withAttributes: attrs)
    text.draw(
        at: NSPoint(x: (s - textSize.width) / 2, y: (s - textSize.height) / 2),
        withAttributes: attrs
    )

    image.unlockFocus()

    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let png = bitmap.representation(using: .png, properties: [:]) else { continue }

    try! png.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(name)"))
}

// iconutil で .icns に変換
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", "-o", "\(outputDir)/AppIcon.icns", iconsetPath]
try! process.run()
process.waitUntilExit()

// iconset を削除
try? FileManager.default.removeItem(atPath: iconsetPath)

print("Created AppIcon.icns")
