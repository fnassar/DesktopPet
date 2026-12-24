// 🖼️ makes one image showing every frame of a pet (to check slicing)
// usage: swift tools/preview.swift Sprites/hamster preview.png
import Foundation
import CoreGraphics
import ImageIO
import AppKit
import UniformTypeIdentifiers

let args = CommandLine.arguments
let dir = args[1], outPath = args[2]
let fm = FileManager.default
let cellW = 140, cellH = 140, labelW = 90           // frame box size

// load folders → frames (sorted 0,1,2…)
let anims = try! fm.contentsOfDirectory(atPath: dir).filter {
    var isDir: ObjCBool = false
    return fm.fileExists(atPath: "\(dir)/\($0)", isDirectory: &isDir) && isDir.boolValue
}.sorted()
func load(_ p: String) -> CGImage? {
    guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}
let frames = anims.map { a in
    (try! fm.contentsOfDirectory(atPath: "\(dir)/\(a)"))
        .filter { $0.hasSuffix(".png") }
        .sorted { Int($0.dropLast(4))! < Int($1.dropLast(4))! }
        .compactMap { load("\(dir)/\(a)/\($0)") }
}

// canvas
let cols = frames.map(\.count).max() ?? 1
let W = labelW + cols * cellW, H = anims.count * cellH
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0.16, green: 0.17, blue: 0.2, alpha: 1))   // dark bg shows halos
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

for (r, imgs) in frames.enumerated() {
    let y = H - (r + 1) * cellH                       // CG origin is bottom-left
    // name label
    let name = anims[r] as NSString
    let attrs: [NSAttributedString.Key: Any] = [
        .font: CTFontCreateWithName("Helvetica-Bold" as CFString, 15, nil),
        .foregroundColor: CGColor(gray: 0.9, alpha: 1)]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: name as String, attributes: attrs))
    ctx.textPosition = CGPoint(x: 10, y: y + cellH / 2)
    CTLineDraw(line, ctx)
    // frames scaled to fit, bottom-aligned
    let scale = min(1, Double(cellH - 10) / Double(imgs.map(\.height).max() ?? 1))
    for (c, img) in imgs.enumerated() {
        let w = Double(img.width) * scale, h = Double(img.height) * scale
        let x = Double(labelW + c * cellW) + (Double(cellW) - w) / 2
        ctx.draw(img, in: CGRect(x: x, y: Double(y) + 5, width: w, height: h))
    }
}

let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL,
                                           UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("✅ \(outPath)")
