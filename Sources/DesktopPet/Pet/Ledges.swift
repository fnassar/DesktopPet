import AppKit

// 🪟 top edges of other apps' windows, so pets can sit on them
// (only window positions; needs no permissions, sees no content)
enum Ledges {
    struct Ledge {
        let id: Int                 // window number (to check it later)
        let minX, maxX: CGFloat     // left/right of the top edge
        let y: CGFloat              // top edge height (AppKit coords, 0 = bottom of main screen)
        var isFloor: Bool { id < 0 }
    }

    // visible window tops, front-most first
    static func all() -> [Ledge] {
        let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let mainH = NSScreen.screens.first?.frame.height ?? 0   // CG coords start top-left of main screen
        let me = getpid()

        var fronts: [CGRect] = []                                // windows in front so far (CG coords)
        var out: [Ledge] = []
        for w in list {
            guard (w[kCGWindowLayer as String] as? Int) == 0,                  // normal app windows
                  (w[kCGWindowOwnerPID as String] as? Int32) != me,            // not our pets
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.1,
                  let b = w[kCGWindowBounds as String],
                  let r = CGRect(dictionaryRepresentation: b as! CFDictionary),
                  let id = w[kCGWindowNumber as String] as? Int
            else { continue }
            defer { fronts.append(r) }
            guard r.width > 200, r.height > 100 else { continue }  // skip tiny windows
            // skip if the middle of its top edge is hidden behind a window in front
            let mid = CGPoint(x: r.midX, y: r.minY + 4)
            if fronts.contains(where: { $0.contains(mid) }) { continue }
            out.append(Ledge(id: id, minX: r.minX, maxX: r.maxX, y: mainH - r.minY))
        }
        return out
    }

    // 🟫 the bottom of a screen, treated like one long window edge (used when no window has room)
    static func floor(_ s: NSScreen) -> Ledge {
        let display = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? Int ?? 0
        let f = s.visibleFrame
        return Ledge(id: -1 - display, minX: f.minX, maxX: f.maxX, y: f.minY + 1)
    }

    // where that window is right now (quick; nil = closed, minimized or on another desktop)
    static func find(_ id: Int) -> Ledge? {
        if id < 0 { return NSScreen.screens.map(floor).first { $0.id == id } }
        guard let w = (CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(id)) as? [[String: Any]])?.first,
              w[kCGWindowIsOnscreen as String] as? Bool == true,
              let b = w[kCGWindowBounds as String],
              let r = CGRect(dictionaryRepresentation: b as! CFDictionary) else { return nil }
        return Ledge(id: id, minX: r.minX, maxX: r.maxX, y: (NSScreen.screens.first?.frame.height ?? 0) - r.minY)
    }
}
