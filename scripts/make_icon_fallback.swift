#!/usr/bin/env swift
// Renders the PNG app icon fallback (for Xcode older than 26, which can't read AppIcon.icon).
//
// Draws the icon from a built GitStreak.app's asset catalog. Xcode 26+ compiles it from
// GitStreak/AppIcon.icon (never from these PNGs), so the fallback gets the same margin,
// shape, shadow and colors.
// Run with `make icons` after changing AppIcon.icon.
//
// Usage: swift scripts/make_icon_fallback.swift <GitStreak.app> <AppIcon.appiconset> [<more.appiconset> ...]

import AppKit

let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write("usage: make_icon_fallback.swift <GitStreak.app> <appiconset>...\n".data(using: .utf8)!)
    exit(1)
}

// Not NSWorkspace.icon(forFile:): build copies are unregistered from Launch Services
// (see Makefile), and then macOS returns a blank placeholder icon.
guard let icon = Bundle(url: URL(fileURLWithPath: args[1]))?.image(forResource: "AppIcon") else {
    FileHandle.standardError.write("no AppIcon in \(args[1])\n".data(using: .utf8)!)
    exit(1)
}

for folder in args.dropFirst(2) {
    for px in [16, 32, 64, 128, 256, 512, 1024] {
        let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let rep = canvas.retagging(with: .sRGB)!  // PNGs are read as sRGB
        rep.size = NSSize(width: px, height: px)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .copy, fraction: 1,
                  respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!
            .write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(px).png"))
    }
    print("wrote \(folder)")
}
