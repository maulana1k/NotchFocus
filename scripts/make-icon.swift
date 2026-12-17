#!/usr/bin/env swift
// Draws the app icon (an eclipse: a glowing orange-to-violet disc half covered by a dark one)
// and writes the AppIcon asset set. Run: swift scripts/make-icon.swift
import AppKit
import CoreImage

let out = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "NotchFocus/Resources/Assets.xcassets/AppIcon.appiconset")

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

let space = CGColorSpaceCreateDeviceRGB()
let ground: UInt32 = 0x0C0B12

/// The 1024-point design lives in a y-down box, like the design sketch; `flip` maps it onto CoreGraphics.
func flip(_ y: CGFloat) -> CGFloat { 1024 - y }

/// Fills the disc with the sunset gradient (top-left to bottom-right).
func drawDisc(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat) {
    let gradient = CGGradient(colorsSpace: space, colors: [rgb(0xFFB03D), rgb(0xFF3D81), rgb(0x7A3DFF)] as CFArray,
                              locations: [0, 0.5, 1])!
    ctx.saveGState()
    ctx.addArc(center: CGPoint(x: cx, y: flip(cy)), radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.clip()
    ctx.drawLinearGradient(gradient, start: CGPoint(x: cx - r, y: flip(cy - r)), end: CGPoint(x: cx + r, y: flip(cy + r)),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    ctx.restoreGState()
}

/// The disc, softly blurred, to make it glow.
func drawGlow(_ ctx: CGContext, pixels: Int, scale: CGFloat) {
    let layer = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
    layer.scaleBy(x: scale, y: scale)
    drawDisc(layer, cx: 512, cy: 520, r: 262)
    guard let image = layer.makeImage() else { return }
    let input = CIImage(cgImage: image)
    let blurred = input.clampedToExtent().applyingGaussianBlur(sigma: 50 * Double(scale)).cropped(to: input.extent)
    guard let result = CIContext().createCGImage(blurred, from: input.extent) else { return }
    ctx.saveGState()
    ctx.setAlpha(0.75)
    ctx.scaleBy(x: 1 / scale, y: 1 / scale)
    ctx.draw(result, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    ctx.restoreGState()
}

func draw(_ ctx: CGContext, pixels: Int) {
    let scale = CGFloat(pixels) / 1024
    ctx.scaleBy(x: scale, y: scale)
    ctx.interpolationQuality = .high
    // macOS icons sit in an 824 pt rounded square inside the 1024 pt canvas.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: rgb(0x000000, 0.45))
    ctx.addPath(shape); ctx.setFillColor(rgb(0x000000)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    ctx.setFillColor(rgb(ground)); ctx.fill(body)
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    ctx.scaleBy(x: 1 / scale, y: 1 / scale)  // the glow is rendered at pixel size
    drawGlow(ctx, pixels: pixels, scale: scale)
    ctx.scaleBy(x: scale, y: scale)
    drawDisc(ctx, cx: 512, cy: 520, r: 250)
    // The dark disc that covers part of it.
    ctx.setFillColor(rgb(ground))
    ctx.addArc(center: CGPoint(x: 600, y: flip(460)), radius: 250, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.fillPath()
    ctx.restoreGState()

    // A thin light rim, brighter at the top.
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 2, dy: 2), cornerWidth: 183, cornerHeight: 183, transform: nil))
    ctx.setLineWidth(4)
    ctx.replacePathWithStrokedPath(); ctx.clip()
    let rim = CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.3), rgb(0xFFFFFF, 0.04)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(rim, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
    ctx.restoreGState()
}

func png(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    draw(NSGraphicsContext(bitmapImageRep: rep)!.cgContext, pixels: pixels)
    return rep.representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
var images: [[String: String]] = []
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"
        try png(pixels: base * scale).write(to: out.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(base)x\(base)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: out.appendingPathComponent("Contents.json"))
print("Wrote \(images.count) icons to \(out.path)")
