// 📏 measures the pet's body size in each animation (to even out sizes)
// usage: swift tools/measure.swift Sprites/octopus [targetPts]
//   prints body height per animation + the `size:` to use for targetPts tall
import Foundation
import CoreGraphics
import ImageIO

let args = CommandLine.arguments
let dir = args[1]
let target = args.count > 2 ? Double(args[2])! : 100     // wanted body height (pts)
let fm = FileManager.default

// body height of one frame (rows with real body, not stray bits)
func bodyHeight(_ path: String) -> Int? {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    px.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                            bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    // solid pixels per row
    let rows = (0..<h).map { y in (0..<w).filter { px[(y * w + $0) * 4 + 3] > 128 }.count }
    let widest = rows.max() ?? 0
    let body = rows.indices.filter { rows[$0] >= widest / 4 }   // ignore thin bits (Zzz, steam)
    guard let top = body.first, let bottom = body.last else { return nil }
    return bottom - top + 1
}

let anims = (try! fm.contentsOfDirectory(atPath: dir)).filter { !$0.hasPrefix(".") }.sorted()
print("anim       median  min  max   → size for \(Int(target))pt")
for a in anims {
    let frames = ((try? fm.contentsOfDirectory(atPath: "\(dir)/\(a)")) ?? []).filter { $0.hasSuffix(".png") }
    let hs = frames.compactMap { bodyHeight("\(dir)/\(a)/\($0)") }.sorted()
    guard !hs.isEmpty else { continue }
    let med = hs[hs.count / 2]
    let size = target / Double(med)
    print(a.padding(toLength: 10, withPad: " ", startingAt: 0),
          String(format: "%6d %4d %4d   → %.3f", med, hs.first!, hs.last!, size))
}
