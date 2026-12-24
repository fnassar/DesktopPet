import AppKit

// 🎞️ how one animation plays
struct AnimSpec {
    var fps: Double = 8            // frames per sec
    var loop = true                // false = play once
    var size: CGFloat = 0.45       // screen pts per sprite pixel (filled in per pet)
    var holdLast: Double = 0       // secs to linger on last frame (once only)
    var only: [Int]? = nil         // use just these frames
}

// 🎛️ per-animation settings (tweak freely)
enum SpriteSpecs {
    static let zoom: CGFloat = 0.75          // overall pet size
    static let footPad: CGFloat = 10         // empty sprite pixels under the feet to hide

    // every frame shares one 360×360 canvas at one scale, so one size per pet fits all animations
    static func size(_ c: Critter) -> CGFloat {
        c == .octopus ? 0.42 : 0.40
    }

    // same timing for every pet (a pet just skips animations it has no folder for)
    static let all: [String: AnimSpec] = [
        // 💻 work mode
        "work":    AnimSpec(fps: 6),
        "idle":    AnimSpec(fps: 2),
        "sip":     AnimSpec(fps: 2.5),
        "snack":   AnimSpec(fps: 4),        // 🌻 seed, seaweed, carrot, apple, bamboo, fish
        "cookie":  AnimSpec(fps: 4),
        // 😴 roaming
        "stroll":  AnimSpec(fps: 6),
        "walk":    AnimSpec(fps: 5),        // 🐙
        "hop":     AnimSpec(),
        "flip":    AnimSpec(loop: false, holdLast: 1),
        "jump":    AnimSpec(fps: 7, loop: false, holdLast: 3),
        "sleep":   AnimSpec(fps: 1.2),
        "mug":     AnimSpec(fps: 3),
        "bubbles": AnimSpec(fps: 3),        // 🐙
        "slide":   AnimSpec(fps: 8),        // 🐧
        // 👋 greeting
        "flower":  AnimSpec(fps: 3),        // (🐙 seashell)
        "wait":    AnimSpec(fps: 2, loop: false, holdLast: 4),
        // 🥰 petting
        "happy":   AnimSpec(fps: 4),
        "petting": AnimSpec(fps: 3.5),
        "laugh":   AnimSpec(fps: 6),
        // 😤😭 reactions
        "angry":   AnimSpec(fps: 5),
        "cry":     AnimSpec(fps: 3),
    ]
}

// 📚 loads frames from Sprites/<critter>/<anim>/0.png, 1.png…
final class SpriteLibrary {
    let frames: [String: [CGImage]]
    let size: CGFloat                // screen pts per sprite pixel

    init(_ critter: Critter) {
        size = SpriteSpecs.size(critter)
        var found: [String: [CGImage]] = [:]
        let root = Self.folder.appendingPathComponent(critter.rawValue)
        let fm = FileManager.default
        for anim in (try? fm.contentsOfDirectory(atPath: root.path)) ?? [] {
            let dir = root.appendingPathComponent(anim)
            let files = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? [])
                .filter { $0.hasSuffix(".png") }
                .sorted { Int($0.dropLast(4)) ?? 0 < Int($1.dropLast(4)) ?? 0 }  // 0,1,2…10
            let imgs = files.compactMap { f -> CGImage? in
                NSImage(contentsOf: dir.appendingPathComponent(f))?
                    .cgImage(forProposedRect: nil, context: nil, hints: nil)
            }
            if !imgs.isEmpty { found[anim] = imgs }
        }
        frames = found
    }

    // 📁 inside the .app, or the project folder when run from Xcode
    static var folder: URL {
        if let res = Bundle.main.resourceURL?.appendingPathComponent("Sprites"),
           FileManager.default.fileExists(atPath: res.path) { return res }
        return URL(fileURLWithPath: #filePath)        // …/Sources/DesktopPet/Pet/Sprites.swift
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sprites")
    }

    func has(_ anim: String) -> Bool { frames[anim] != nil }
    func spec(_ anim: String) -> AnimSpec {
        var s = SpriteSpecs.all[anim] ?? AnimSpec()
        s.size = size
        s.fps *= Config.animSpeed                 // 🎞️ overall speed
        return s
    }

    // frames actually used (respects `only`)
    private func used(_ anim: String) -> [CGImage] {
        guard let imgs = frames[anim] else { return [] }
        guard let only = spec(anim).only else { return imgs }
        return only.filter { $0 < imgs.count }.map { imgs[$0] }
    }

    // how many frames one play-through has
    func count(_ anim: String) -> Int { used(anim).count }

    // ⏱️ secs one play-through lasts
    func duration(_ anim: String) -> Double {
        let s = spec(anim)
        return Double(used(anim).count) / s.fps + (s.loop ? 0 : s.holdLast)
    }

    // 🖼️ which frame to show `age` secs into the animation
    func frame(_ anim: String, age: Double, paused: Bool = false, pick: Int? = nil) -> CGImage? {
        let imgs = used(anim)
        guard !imgs.isEmpty else { return nil }
        let s = spec(anim)
        if let p = pick { return imgs[min(p, imgs.count - 1)] }      // fixed frame
        if paused { return imgs[0] }
        let i = Int(age * s.fps)
        return imgs[s.loop ? i % imgs.count : min(i, imgs.count - 1)]
    }
}
