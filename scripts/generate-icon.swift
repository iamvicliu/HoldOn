#!/usr/bin/env swift
import AppKit
import Foundation

// 生成现代 macOS 圆角图标 (.iconset -> .icns)
let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "dist/AppIcon.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: outDir)
try fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let specs: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func renderIcon(size: CGFloat) -> Data? {
    let intSize = Int(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: intSize,
        pixelsHigh: intSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    let inset = size * 0.08
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = rect.width * 0.225
    let bgPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // 极简工程风深黑渐变底座（#1D1D20 -> #070709）
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.115, green: 0.115, blue: 0.128, alpha: 1.0),
        ending: NSColor(calibratedRed: 0.028, green: 0.028, blue: 0.036, alpha: 1.0)
    )
    gradient?.draw(in: bgPath, angle: -90)

    // 1px 微妙内边缘高光提升质感
    NSColor.white.withAlphaComponent(0.14).setStroke()
    bgPath.lineWidth = max(1, size * 0.012)
    bgPath.stroke()

    // 外圈 270 度圆弧（代表延迟等待）
    let center = CGPoint(x: size / 2, y: size / 2)
    let ringRadius = size * 0.26
    cg.saveGState()
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.92).cgColor)
    cg.setLineWidth(max(1.5, size * 0.068))
    cg.setLineCap(.round)
    cg.addArc(center: center, radius: ringRadius, startAngle: .pi * 0.15, endAngle: .pi * 1.65, clockwise: false)
    cg.strokePath()

    // 中心启动三角箭头
    let triSize = size * 0.16
    let triPath = CGMutablePath()
    triPath.move(to: CGPoint(x: center.x - triSize * 0.35, y: center.y + triSize * 0.65))
    triPath.addLine(to: CGPoint(x: center.x + triSize * 0.72, y: center.y))
    triPath.addLine(to: CGPoint(x: center.x - triSize * 0.35, y: center.y - triSize * 0.65))
    triPath.closeSubpath()
    cg.setFillColor(NSColor.white.cgColor)
    cg.addPath(triPath)
    cg.fillPath()
    cg.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (name, px) in specs {
    if let data = renderIcon(size: px) {
        let target = URL(fileURLWithPath: outDir).appendingPathComponent(name)
        try data.write(to: target)
    }
}
print("Generated iconset at \(outDir)")
