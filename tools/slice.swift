// ✂️ cuts a magenta sprite sheet into transparent PNG frames
// usage: swift tools/slice.swift <sheet> <outDir> [row1,row2,...] [strict]
//   no names → just prints the rows it found
//   "-" as a name → skip that row
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: slice.swift <sheet> <outDir> [names]"); exit(1) }
let sheetPath = args[1]
let outDir = args[2]
let names = args.count > 3 ? args[3].split(separator: ",").map(String.init) : []

// 📥 load image as RGBA bytes
guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: sheetPath) as CFURL, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    print("❌ can't read \(sheetPath)"); exit(1)
}
let W = img.width, H = img.height
let rgb = CGColorSpaceCreateDeviceRGB()
let info = CGImageAlphaInfo.premultipliedLast.rawValue
var px = [UInt8](repeating: 0, count: W * H * 4)
px.withUnsafeMutableBytes { buf in
    let ctx = CGContext(data: buf.baseAddress, width: W, height: H, bitsPerComponent: 8,
                        bytesPerRow: W * 4, space: rgb, bitmapInfo: info)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
}

// 🟣 magenta → transparent
// m = how magenta a pixel is (red & blue high, green low)
let strict = args.count > 4 && args[4] == "strict"   // purple pets: only remove pure magenta
let solid = strict ? 120 : 50, gone = strict ? 180 : 110  // m below solid = keep, above gone = remove
var alpha = [UInt8](repeating: 0, count: W * H)
for i in 0..<(W * H) {
    let r = Int(px[i * 4]), g = Int(px[i * 4 + 1]), b = Int(px[i * 4 + 2])
    let m = min(r, b) - g
    let a = m >= gone ? 0 : (m <= solid ? 255 : (gone - m) * 255 / (gone - solid))
    if a > 0 && a < 255 {                // soft edge: remove pink tint
        px[i * 4] = UInt8(min(r, g + 40))
        px[i * 4 + 2] = UInt8(min(b, g + 40))
    }
    alpha[i] = UInt8(a)
}

// 🔲 coarse grid of "something here" cells (faster than per-pixel)
let cell = 4
let gw = (W + cell - 1) / cell, gh = (H + cell - 1) / cell
var fg = [Bool](repeating: false, count: gw * gh)
for y in 0..<H {
    for x in 0..<W where alpha[y * W + x] > 128 { fg[(y / cell) * gw + x / cell] = true }
}

// grow cells a bit so whiskers/feet stay attached
let grow = 1
var grown = fg
for y in 0..<gh {
    for x in 0..<gw where fg[y * gw + x] {
        for dy in -grow...grow {
            for dx in -grow...grow {
                let nx = x + dx, ny = y + dy
                if nx >= 0, ny >= 0, nx < gw, ny < gh { grown[ny * gw + nx] = true }
            }
        }
    }
}

// 🧩 find connected blobs (= frames)
struct Blob { var minX = Int.max, minY = Int.max, maxX = 0, maxY = 0, area = 0
    var src = 0                           // label it came from (differs after a split)
    var midY: Int { (minY + maxY) / 2 }
    var h: Int { maxY - minY }
}
var label = [Int](repeating: -1, count: gw * gh)
var blobs: [Blob] = []
for start in 0..<(gw * gh) where grown[start] && label[start] < 0 {
    let id = blobs.count
    var b = Blob()
    b.src = id
    var stack = [start]
    label[start] = id
    while let c = stack.popLast() {
        let cx = c % gw, cy = c / gw
        if fg[c] {                        // only real pixels count for the box
            b.minX = min(b.minX, cx * cell); b.maxX = max(b.maxX, min(W - 1, cx * cell + cell - 1))
            b.minY = min(b.minY, cy * cell); b.maxY = max(b.maxY, min(H - 1, cy * cell + cell - 1))
            b.area += 1
        }
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let nx = cx + dx, ny = cy + dy
            guard nx >= 0, ny >= 0, nx < gw, ny < gh else { continue }
            let n = ny * gw + nx
            if grown[n] && label[n] < 0 { label[n] = id; stack.append(n) }
        }
    }
    blobs.append(b)
}

// 🧹 small bits (Zzz, sparkles) join the nearest big blob, or get dropped
let areas = blobs.map(\.area).sorted()
let median = areas.isEmpty ? 0 : areas[areas.count / 2]
var owner = Array(blobs.indices)          // which blob each blob belongs to
var big = blobs.indices.filter { blobs[$0].area >= median / 4 }
for i in blobs.indices where !big.contains(i) {
    let s = blobs[i]
    func gap(_ b: Blob) -> Int {          // distance between boxes
        max(0, max(b.minX - s.maxX, s.minX - b.maxX)) + max(0, max(b.minY - s.maxY, s.minY - b.maxY))
    }
    if let j = big.min(by: { gap(blobs[$0]) < gap(blobs[$1]) }), gap(blobs[j]) < 80 {
        owner[i] = j
        blobs[j].minX = min(blobs[j].minX, s.minX); blobs[j].maxX = max(blobs[j].maxX, s.maxX)
        blobs[j].minY = min(blobs[j].minY, s.minY); blobs[j].maxY = max(blobs[j].maxY, s.maxY)
    } else {
        owner[i] = -1                     // too far → drop
    }
}

// pixel is part of blob id?
func belongs(_ x: Int, _ y: Int, _ id: Int) -> Bool {
    let l = label[(y / cell) * gw + x / cell]
    let b = blobs[id]
    return l >= 0 && (l == b.src || owner[l] == b.src) && y >= b.minY && y <= b.maxY
}

// 🔪 split blobs where two frames are stacked (too tall)
let tall = big.map { blobs[$0].h }.sorted()
let medH = tall.isEmpty ? 0 : tall[tall.count / 2]
for i in big where blobs[i].h * 10 >= medH * 17 {
    let b = blobs[i]
    var cut = b.midY, least = Int.max
    for y in (b.minY + b.h / 3)...(b.maxY - b.h / 3) {   // emptiest row in the middle third
        var count = 0
        for x in b.minX...b.maxX where alpha[y * W + x] > 128 && belongs(x, y, i) { count += 1 }
        if count < least { least = count; cut = y }
    }
    var top = b, bottom = b
    top.maxY = cut
    bottom.minY = cut + 1
    blobs[i] = top
    blobs.append(bottom)
    let j = blobs.count - 1
    big.append(j)
    for k in [i, j] {                                   // shrink x-range to real pixels
        var lo = Int.max, hi = 0
        for y in blobs[k].minY...blobs[k].maxY {
            for x in b.minX...b.maxX where alpha[y * W + x] > 128 && belongs(x, y, k) {
                lo = min(lo, x); hi = max(hi, x)
            }
        }
        if lo <= hi { blobs[k].minX = lo; blobs[k].maxX = hi }
    }
}

// 📏 group blobs into rows (top → bottom), frames left → right
let heights = big.map { blobs[$0].h }.sorted()
let rowGap = heights.isEmpty ? 0 : heights[heights.count / 2] / 2
var rows: [[Int]] = []
for i in big.sorted(by: { blobs[$0].midY < blobs[$1].midY }) {
    if let last = rows.last, let ref = last.first, blobs[i].midY - blobs[ref].midY < rowGap {
        rows[rows.count - 1].append(i)
    } else {
        rows.append([i])
    }
}
rows = rows.map { $0.sorted { blobs[$0].minX < blobs[$1].minX } }

// 🔪 split blobs where frames touch (too wide = several frames)
struct Frame { let id: Int; let x0: Int; let x1: Int }
var frameRows: [[Frame]] = []
for row in rows {
    let widths = row.map { blobs[$0].maxX - blobs[$0].minX }
    let unit = max(widths.min()!, 1)                    // narrowest = one frame
    var frames: [Frame] = []
    for id in row {
        let b = blobs[id]
        let w = b.maxX - b.minX
        let ratio = Double(w) / Double(unit)
        guard ratio >= 1.7 else { frames.append(Frame(id: id, x0: b.minX, x1: b.maxX)); continue }
        let n = Int(ratio.rounded())                    // how many frames inside
        var cuts = [b.minX]
        for k in 1..<n {
            let guess = b.minX + k * w / n               // even split…
            let r = unit / 4                             // …nudged to the emptiest column
            var best = guess, bestCount = Int.max
            for x in max(b.minX, guess - r)...min(b.maxX, guess + r) {
                var count = 0
                for y in b.minY...b.maxY where alpha[y * W + x] > 128 && belongs(x, y, id) { count += 1 }
                if count < bestCount { bestCount = count; best = x }
            }
            cuts.append(best)
        }
        cuts.append(b.maxX)
        for k in 0..<n { frames.append(Frame(id: id, x0: cuts[k], x1: cuts[k + 1])) }
    }
    frameRows.append(frames)
}

// 💾 save one RGBA buffer as PNG
func savePNG(_ data: inout [UInt8], w: Int, h: Int, to path: String) {
    data.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                            bytesPerRow: w * 4, space: rgb, bitmapInfo: info)!
        let out = ctx.makeImage()!
        let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL,
                                                   UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, out, nil)
        CGImageDestinationFinalize(dest)
    }
}

// 📋 print what was found
for (r, row) in frameRows.enumerated() {
    let sizes = row.map { "\($0.x1 - $0.x0)×\(blobs[$0.id].h)" }
    let name = r < names.count ? names[r] : "-"
    print("row \(r): \(row.count) frames  [\(sizes.joined(separator: " "))]  → \(name)")
}

// 🔗 rows with the same name = one animation (e.g. a jump arc split in two)
var animNames: [String] = []
for n in names where n != "-" && !animNames.contains(n) { animNames.append(n) }

// ✂️ cut + save
let pad = 4
for name in animNames {
    let row = frameRows.indices
        .filter { $0 < names.count && names[$0] == name }
        .flatMap { frameRows[$0] }
        .sorted { $0.x0 < $1.x0 }                             // left → right
    let top = row.map { blobs[$0.id].minY }.min()! - pad      // shared top/bottom
    let bottom = row.map { blobs[$0.id].maxY }.max()! + pad   // keeps jump heights right

    let dir = "\(outDir)/\(name)"
    try? FileManager.default.removeItem(atPath: dir)        // fresh folder
    try! FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

    for (f, fr) in row.enumerated() {
        let id = fr.id
        let split = blobs[id].maxX - blobs[id].minX > fr.x1 - fr.x0  // was cut from a wider blob
        let x0 = max(0, fr.x0 - (split ? 0 : pad)), x1 = min(W - 1, fr.x1 + (split ? 0 : pad))
        let y0 = max(0, top), y1 = min(H - 1, bottom)
        let w = x1 - x0 + 1, h = y1 - y0 + 1
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in y0...y1 {
            for x in x0...x1 {
                let i = y * W + x
                guard belongs(x, y, id) else { continue }  // skip neighbors' pixels
                let a = Int(alpha[i])
                let o = ((y - y0) * w + (x - x0)) * 4
                out[o] = UInt8(Int(px[i * 4]) * a / 255)              // premultiply
                out[o + 1] = UInt8(Int(px[i * 4 + 1]) * a / 255)
                out[o + 2] = UInt8(Int(px[i * 4 + 2]) * a / 255)
                out[o + 3] = UInt8(a)
            }
        }
        savePNG(&out, w: w, h: h, to: "\(dir)/\(f).png")
    }
}
