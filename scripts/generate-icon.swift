#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

let fileManager = FileManager.default
let projectRoot = URL(fileURLWithPath: fileManager.currentDirectoryPath)
let iconsetDir = projectRoot.appendingPathComponent("build/AppIcon.iconset")
let resourcesDir = projectRoot.appendingPathComponent("Resources")
let outputICNS = resourcesDir.appendingPathComponent("AppIcon.icns")

try? fileManager.removeItem(at: iconsetDir)
try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
try fileManager.createDirectory(at: resourcesDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        return nil
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    let s = CGFloat(pixelSize)

    // macOS standard icon inset (~8% margin inside canvas)
    let inset = s * 0.08
    let iconRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = iconRect.width * 0.225

    // Outer subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.04,
        color: NSColor.black.withAlphaComponent(0.32).cgColor
    )
    let bgPath = CGPath(roundedRect: iconRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    ctx.addPath(bgPath)
    ctx.setFillColor(NSColor(calibratedRed: 0.10, green: 0.14, blue: 0.34, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and draw indigo -> cobalt -> cyan gradient
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(calibratedRed: 0.09, green: 0.12, blue: 0.32, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.13, green: 0.31, blue: 0.72, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.08, green: 0.68, blue: 0.85, alpha: 1.0).cgColor
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.52, 1.0]
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: iconRect.minX, y: iconRect.maxY),
            end: CGPoint(x: iconRect.maxX, y: iconRect.minY),
            options: []
        )
    }

    // Subtle top radial glow
    let glowColors = [
        NSColor.white.withAlphaComponent(0.24).cgColor,
        NSColor.white.withAlphaComponent(0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: iconRect.midX, y: iconRect.maxY * 0.92),
            startRadius: 0,
            endCenter: CGPoint(x: iconRect.midX, y: iconRect.maxY * 0.92),
            endRadius: iconRect.width * 0.65,
            options: []
        )
    }

    // Stylized translucent trackpad plate
    let padW = iconRect.width * 0.70
    let padH = iconRect.height * 0.50
    let padRect = CGRect(
        x: iconRect.midX - padW / 2,
        y: iconRect.minY + iconRect.height * 0.17,
        width: padW,
        height: padH
    )
    let padRadius = padW * 0.12
    let padPath = CGPath(roundedRect: padRect, cornerWidth: padRadius, cornerHeight: padRadius, transform: nil)
    ctx.addPath(padPath)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.14).cgColor)
    ctx.fillPath()
    ctx.addPath(padPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.45).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.016))
    ctx.strokePath()

    // Anchor finger dot (left side of trackpad)
    let anchorCenter = CGPoint(x: padRect.minX + padW * 0.30, y: padRect.midY)
    let anchorR = padW * 0.115
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.28).cgColor)
    ctx.fillEllipse(in: CGRect(x: anchorCenter.x - anchorR * 1.45, y: anchorCenter.y - anchorR * 1.45, width: anchorR * 2.9, height: anchorR * 2.9))
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillEllipse(in: CGRect(x: anchorCenter.x - anchorR, y: anchorCenter.y - anchorR, width: anchorR * 2, height: anchorR * 2))

    // Double-tap finger concentric ripple rings (right side of trackpad)
    let tapCenter = CGPoint(x: padRect.minX + padW * 0.69, y: padRect.midY)
    let tapR = padW * 0.085

    // Outer ripple (tap 2)
    ctx.setStrokeColor(NSColor(calibratedRed: 0.65, green: 0.96, blue: 1.0, alpha: 0.55).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.014))
    let r2 = tapR * 2.45
    ctx.strokeEllipse(in: CGRect(x: tapCenter.x - r2, y: tapCenter.y - r2, width: r2 * 2, height: r2 * 2))

    // Inner ripple (tap 1)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.016))
    let r1 = tapR * 1.65
    ctx.strokeEllipse(in: CGRect(x: tapCenter.x - r1, y: tapCenter.y - r1, width: r1 * 2, height: r1 * 2))

    // Solid tap center dot
    ctx.setFillColor(NSColor(calibratedRed: 0.72, green: 0.99, blue: 1.0, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: tapCenter.x - tapR, y: tapCenter.y - tapR, width: tapR * 2, height: tapR * 2))

    // Top floating clipboard pill accent
    let clipW = iconRect.width * 0.34
    let clipH = iconRect.height * 0.12
    let clipRect = CGRect(
        x: iconRect.midX - clipW / 2,
        y: padRect.maxY + iconRect.height * 0.065,
        width: clipW,
        height: clipH
    )
    let clipPath = CGPath(roundedRect: clipRect, cornerWidth: clipH / 2, cornerHeight: clipH / 2, transform: nil)
    ctx.addPath(clipPath)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
    ctx.fillPath()

    // Two tiny dots inside the top pill representing Copy / Paste
    let miniR = clipH * 0.22
    ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.34, blue: 0.76, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: clipRect.midX - clipW * 0.22 - miniR, y: clipRect.midY - miniR, width: miniR * 2, height: miniR * 2))
    ctx.setFillColor(NSColor(calibratedRed: 0.07, green: 0.62, blue: 0.78, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: CGRect(x: clipRect.midX + clipW * 0.22 - miniR, y: clipRect.midY - miniR, width: miniR * 2, height: miniR * 2))

    // Subtle inner highlight border
    let strokeRect = iconRect.insetBy(dx: max(0.5, s * 0.008), dy: max(0.5, s * 0.008))
    let strokePath = CGPath(roundedRect: strokeRect, cornerWidth: cornerRadius - s * 0.008, cornerHeight: cornerRadius - s * 0.008, transform: nil)
    ctx.addPath(strokePath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

let sizes: [(name: String, pixels: Int)] = [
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

for item in sizes {
    guard let png = renderIcon(pixelSize: item.pixels) else {
        fputs("Failed to render \(item.name)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetDir.appendingPathComponent(item.name))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNS.path]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

try? fileManager.removeItem(at: iconsetDir)
print("Generated \(outputICNS.path)")
