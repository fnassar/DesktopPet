// 🎨 makes the app icon from the pets' idle sprites → Assets/AppIcon.icns
// usage: swift tools/make_icon.swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let fm = FileManager.default
let iconset = "Assets/AppIcon.iconset"
try? fm.removeItem(atPath: iconset)
try! fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)

func load(_ path: String) -> CGImage? {
    guard let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(s, 0, nil)
}
let hamster = load("Sprites/hamster/idle/0.png")
let octopus = load("Sprites/octopus/idle/0.png")

// draw the icon at any size
func icon(_ px: Int) -> CGImage {
    let s = CGFloat(px)
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high

    // rounded square (macOS icon shape: ~80% of canvas)
    let inset = s * 0.1
    let box = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let shape = CGPath(roundedRect: box, cornerWidth: box.width * 0.225, cornerHeight: box.width * 0.225, transform: nil)
    ctx.addPath(shape)
    ctx.clip()

    // warm cream → peach background
    let colors = [CGColor(red: 1.0, green: 0.95, blue: 0.86, alpha: 1),
                  CGColor(red: 0.98, green: 0.80, blue: 0.68, alpha: 1)] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

    // pets standing on the bottom: octopus back-left, hamster front-right
    func put(_ img: CGImage?, height: CGFloat, centerX: CGFloat) {
        guard let img else { return }
        let h = box.height * height
        let w = h * CGFloat(img.width) / CGFloat(img.height)
        ctx.draw(img, in: CGRect(x: box.minX + box.width * centerX - w / 2, y: box.minY + box.height * 0.08,
                                 width: w, height: h))
    }
    put(octopus, height: 0.62, centerX: 0.34)
    put(hamster, height: 0.66, centerX: 0.66)
    return ctx.makeImage()!
}

// every size macOS wants
for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
                   ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
                   ("512x512", 512), ("512x512@2x", 1024)] {
    let url = URL(fileURLWithPath: "\(iconset)/icon_\(name).png")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, icon(px), nil)
    CGImageDestinationFinalize(dest)
}
print("✅ \(iconset)")
