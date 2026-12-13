import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output_icns_path> [preview_png_path]\n", stderr)
    exit(1)
}

let outputIcnsURL = URL(fileURLWithPath: CommandLine.arguments[1])
let previewPngURL = CommandLine.arguments.count >= 3 ? URL(fileURLWithPath: CommandLine.arguments[2]) : nil
try FileManager.default.createDirectory(at: outputIcnsURL.deletingLastPathComponent(), withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Inset slightly for standard macOS icon visual weight
    let inset = size * 0.08
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Drop shadow behind tile
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.02), blur: size * 0.045, color: CGColor(red: 0.04, green: 0.04, blue: 0.10, alpha: 0.55))
    ctx.addPath(squircle)
    ctx.setFillColor(CGColor(red: 0.059, green: 0.067, blue: 0.102, alpha: 1.0)) // #0F111A
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for Aurora Titanium interior
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Base dark titanium diagonal gradient
    let baseColors = [
        CGColor(red: 0.075, green: 0.082, blue: 0.145, alpha: 1.0),
        CGColor(red: 0.045, green: 0.055, blue: 0.098, alpha: 1.0)
    ] as CFArray
    if let baseGrad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            baseGrad,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
    }

    // Aurora Violet Radial Glow (top-left)
    let violetColors = [
        CGColor(red: 0.659, green: 0.333, blue: 0.969, alpha: 0.78), // #A855F7
        CGColor(red: 0.659, green: 0.333, blue: 0.969, alpha: 0.0)
    ] as CFArray
    if let g1 = CGGradient(colorsSpace: colorSpace, colors: violetColors, locations: [0.0, 1.0]) {
        let c1 = CGPoint(x: rect.minX + rect.width * 0.22, y: rect.maxY - rect.height * 0.18)
        ctx.drawRadialGradient(g1, startCenter: c1, startRadius: 0, endCenter: c1, endRadius: rect.width * 0.72, options: [])
    }

    // Aurora Teal Radial Glow (bottom-right)
    let tealColors = [
        CGColor(red: 0.176, green: 0.831, blue: 0.749, alpha: 0.72), // #2DD4BF
        CGColor(red: 0.176, green: 0.831, blue: 0.749, alpha: 0.0)
    ] as CFArray
    if let g2 = CGGradient(colorsSpace: colorSpace, colors: tealColors, locations: [0.0, 1.0]) {
        let c2 = CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.minY + rect.height * 0.20)
        ctx.drawRadialGradient(g2, startCenter: c2, startRadius: 0, endCenter: c2, endRadius: rect.width * 0.70, options: [])
    }

    // Aurora Cobalt subtle center highlight
    let blueColors = [
        CGColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 0.36), // #3B82F6
        CGColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 0.0)
    ] as CFArray
    if let g3 = CGGradient(colorsSpace: colorSpace, colors: blueColors, locations: [0.0, 1.0]) {
        let c3 = CGPoint(x: rect.midX, y: rect.midY)
        ctx.drawRadialGradient(g3, startCenter: c3, startRadius: 0, endCenter: c3, endRadius: rect.width * 0.55, options: [])
    }

    // Frosted center glass medallion
    let ringRadius = rect.width * 0.295
    let ringRect = CGRect(
        x: rect.midX - ringRadius,
        y: rect.midY - ringRadius,
        width: ringRadius * 2,
        height: ringRadius * 2
    )
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.08))
    ctx.fillEllipse(in: ringRect)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.28))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokeEllipse(in: ringRect)

    // Luminous Checkmark
    let checkPath = CGMutablePath()
    let p1 = CGPoint(x: rect.midX - rect.width * 0.135, y: rect.midY - rect.height * 0.005)
    let p2 = CGPoint(x: rect.midX - rect.width * 0.035, y: rect.midY - rect.height * 0.105)
    let p3 = CGPoint(x: rect.midX + rect.width * 0.155, y: rect.midY + rect.height * 0.105)
    checkPath.move(to: p1)
    checkPath.addLine(to: p2)
    checkPath.addLine(to: p3)

    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.035, color: CGColor(red: 0.176, green: 0.831, blue: 0.749, alpha: 0.75))
    ctx.addPath(checkPath)
    ctx.setStrokeColor(CGColor(red: 0.97, green: 0.98, blue: 1.0, alpha: 1.0))
    ctx.setLineWidth(max(1.5, size * 0.068))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()
    ctx.restoreGState()

    // Specular metallic titanium rim stroke
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.24))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()

    ctx.restoreGState()

    guard let cgImage = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

// Standard macOS PNG-backed ICNS chunk OSTypes:
// icp4=16, icp5=32, icp6=64, ic07=128, ic08=256, ic09=512, ic10=1024,
// ic11=32(16@2x), ic12=64(32@2x), ic13=256(128@2x), ic14=512(256@2x)
let icnsChunks: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("icp6", 64),
    ("ic12", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic13", 256),
    ("ic09", 512),
    ("ic14", 512),
    ("ic10", 1024)
]

var renderedCache: [Int: Data] = [:]
var bodyData = Data()

for (tag, px) in icnsChunks {
    let pngData: Data
    if let cached = renderedCache[px] {
        pngData = cached
    } else {
        guard let rendered = renderIcon(pixelSize: px) else {
            fputs("Failed to render \(px)px icon\n", stderr)
            exit(1)
        }
        renderedCache[px] = rendered
        pngData = rendered
    }

    bodyData.append(contentsOf: tag.utf8)
    var chunkLength = UInt32(8 + pngData.count).bigEndian
    withUnsafeBytes(of: &chunkLength) { bodyData.append(contentsOf: $0) }
    bodyData.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
var totalLength = UInt32(8 + bodyData.count).bigEndian
withUnsafeBytes(of: &totalLength) { icnsData.append(contentsOf: $0) }
icnsData.append(bodyData)

try icnsData.write(to: outputIcnsURL)
if let previewPngURL, let preview = renderedCache[512] {
    try preview.write(to: previewPngURL)
}

print("Generated Aurora Titanium ICNS at \(outputIcnsURL.path) (\(icnsData.count) bytes)")
