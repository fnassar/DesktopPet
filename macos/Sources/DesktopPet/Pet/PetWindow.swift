import AppKit
import SwiftUI

// 🪟 invisible floating window the pet lives in
final class PetWindow: NSPanel {
    var onClick: ((NSEvent, NSView) -> Void)?

    init(brain: PetBrain) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Config.windowW, height: Config.windowH),
            styleMask: [.borderless, .nonactivatingPanel],  // no frame, no focus steal
            backing: .buffered, defer: false)

        isOpaque = false                   // allow see-through
        backgroundColor = .clear           // fully transparent
        hasShadow = false                  // no box shadow
        level = .floating                  // above normal windows
        hidesOnDeactivate = false          // stay visible
        ignoresMouseEvents = true          // clicks pass through (brain toggles this)
        collectionBehavior = [
            .canJoinAllSpaces,             // every desktop
            .stationary,                   // ignore Mission Control
            .fullScreenAuxiliary,          // over fullscreen apps
            .ignoresCycle                  // skip in cmd+`
        ]

        let host = PetHostView(rootView: PetView(brain: brain))
        host.onClick = { [weak self] event, view in self?.onClick?(event, view) }
        host.onDrag = { [weak brain] origin in brain?.dragTo(origin) }
        host.onDrop = { [weak brain] in brain?.drop() }
        contentView = host
    }

    override var canBecomeKey: Bool { false }   // never take keyboard
    override func constrainFrameRect(_ r: NSRect, to screen: NSScreen?) -> NSRect { r }  // may stand high up (macOS would push it down)
}

// 🖱️ SwiftUI host that reports clicks + drags
final class PetHostView: NSHostingView<PetView> {
    var onClick: ((NSEvent, NSView) -> Void)?
    var onDrag: ((CGPoint) -> Void)?       // new window origin
    var onDrop: (() -> Void)?

    private var downEvent: NSEvent?        // the press (menu shows here)
    private var grab = CGPoint.zero        // where in the window you grabbed
    private var start = CGPoint.zero       // mouse at press (screen)
    private var dragging = false

    required init(rootView: PetView) { super.init(rootView: rootView) }
    required init?(coder: NSCoder) { fatalError("not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }  // 1st click works

    override func mouseDown(with event: NSEvent) {
        downEvent = event
        grab = event.locationInWindow
        start = NSEvent.mouseLocation
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let m = NSEvent.mouseLocation
        if !dragging && hypot(m.x - start.x, m.y - start.y) < 4 { return }  // tiny wobble ≠ drag
        dragging = true
        onDrag?(CGPoint(x: m.x - grab.x, y: m.y - grab.y))  // keep grab point under cursor
    }

    override func mouseUp(with event: NSEvent) {
        if dragging { onDrop?() }                            // dropped → new rest spot
        else if let e = downEvent { onClick?(e, self) }      // plain click → menu
        dragging = false
    }

    override func rightMouseDown(with event: NSEvent) { onClick?(event, self) }
}
