import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    print("用法  swift Scripts/GenerateIcon.swift <输出目录.iconset>")
    exit(2)
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.scaleBy(x: CGFloat(pixels)/1024, y: CGFloat(pixels)/1024)
        let panel = NSBezierPath(roundedRect: NSRect(x: 90,y: 90,width: 844,height: 844), xRadius: 197, yRadius: 197)
        NSGradient(starting: NSColor(srgbRed: 0.21, green: 0.37, blue: 0.57, alpha: 1), ending: NSColor(srgbRed: 0.57, green: 0.73, blue: 0.90, alpha: 1))!.draw(in: panel, angle: 85)
        NSColor.white.set()
        ctx.translateBy(x: 512, y: 512)
        for _ in 0..<8 {
            let ray = NSBezierPath(roundedRect: NSRect(x: -25, y: 235, width: 50, height: 91), xRadius: 25, yRadius: 25)
            ray.fill()
            ctx.rotate(by: .pi/4)
        }
        let disc = NSBezierPath(ovalIn: NSRect(x: -172, y: -172, width: 344, height: 344))
        disc.lineWidth = 42
        disc.stroke()
        disc.addClip()
        NSRect(x: -180,y: -180,width: 180,height: 360).fill()
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(points)x\(points)" + (scale == 1 ? "" : "@2x") + ".png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(file))
    }
}
