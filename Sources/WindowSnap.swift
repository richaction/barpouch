import AppKit
import ApplicationServices

final class WindowSnap {
    private static let preference = "snapWindowToTop"
    private static let edgeDistance: CGFloat = 8
    private let desktop = AXUIElementCreateSystemWide()
    private var monitor: Any?
    private var drag: Drag?

    private struct Drag {
        let window: AXUIElement
        let initialFrame: CGRect
        var sawDrag = false
        var windowMoved = false
        var lastFrameCheck: TimeInterval = 0
    }

    var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.preference)
    }

    var hasAccessibilityAccess: Bool {
        AXIsProcessTrusted()
    }

    func start() {
        guard isEnabled, monitor == nil else { return }
        AXUIElementSetMessagingTimeout(desktop, 0.2)
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) {
            [weak self] event in self?.handle(event)
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        drag = nil
    }

    func toggle() {
        let enabled = !isEnabled
        UserDefaults.standard.set(enabled, forKey: Self.preference)
        if enabled {
            requestAccessibilityAccess()
            start()
        } else {
            stop()
        }
    }

    func requestAccessibilityAccess() {
        let option = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([option: true] as CFDictionary)
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            drag = nil
            guard hasAccessibilityAccess, let point = event.cgEvent?.location,
                  let window = window(at: point), let initialFrame = frame(of: window),
                  initialFrame.contains(point) else { return }
            drag = Drag(window: window, initialFrame: initialFrame)
        case .leftMouseDragged:
            guard var drag else { return }
            drag.sawDrag = true
            // Once movement is confirmed, avoid querying the target app for every mouse event.
            if !drag.windowMoved, event.timestamp - drag.lastFrameCheck >= 0.03 {
                drag.lastFrameCheck = event.timestamp
                drag.windowMoved = didMove(drag, to: frame(of: drag.window))
            }
            self.drag = drag
        case .leftMouseUp:
            let finishedDrag = drag
            drag = nil
            guard let finishedDrag, finishedDrag.sawDrag, let point = event.cgEvent?.location else { return }
            let screens = NSScreen.screens.map { (frame: $0.frame, visibleFrame: $0.visibleFrame) }
            guard let target = Self.targetFrame(at: point, screens: screens), let current = frame(of: finishedDrag.window),
                  finishedDrag.windowMoved || didMove(finishedDrag, to: current) else { return }
            maximize(finishedDrag.window, from: current, to: target)
        default:
            break
        }
    }

    private func window(at point: CGPoint) -> AXUIElement? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(desktop, Float(point.x), Float(point.y), &hit) == .success,
              let hit else { return nil }
        var window = hit
        if attribute(kAXRoleAttribute, of: hit) as? String != kAXWindowRole {
            var parent = attribute(kAXWindowAttribute, of: hit)
            if parent == nil {
                // Some apps expose the window chrome only through the application element.
                var pid: pid_t = 0
                guard AXUIElementGetPid(hit, &pid) == .success, pid > 0 else { return nil }
                parent = attribute(kAXFocusedWindowAttribute, of: AXUIElementCreateApplication(pid))
            }
            guard let parent,
                  CFGetTypeID(parent) == AXUIElementGetTypeID() else { return nil }
            window = parent as! AXUIElement
        }
        guard attribute(kAXSubroleAttribute, of: window) as? String == kAXStandardWindowSubrole,
              attribute("AXFullScreen", of: window) as? Bool != true else { return nil }
        return window
    }

    private func didMove(_ drag: Drag, to current: CGRect?) -> Bool {
        guard let current, current.size == drag.initialFrame.size else { return false }
        return abs(current.minX - drag.initialFrame.minX) > 2
            || abs(current.minY - drag.initialFrame.minY) > 2
    }

    static func targetFrame(at point: CGPoint, screens: [(frame: CGRect, visibleFrame: CGRect)]) -> CGRect? {
        // AX and Quartz mouse coordinates measure from the primary display's top edge.
        guard let primaryTop = screens.first?.frame.maxY else { return nil }
        func desktopFrame(_ frame: CGRect) -> CGRect {
            CGRect(x: frame.minX, y: primaryTop - frame.maxY, width: frame.width, height: frame.height)
        }
        let screen = screens.first {
            let frame = desktopFrame($0.frame)
            return frame.contains(point) && point.y - frame.minY < Self.edgeDistance
        }
        return screen.map { desktopFrame($0.visibleFrame) }
    }

    private func maximize(_ window: AXUIElement, from current: CGRect, to target: CGRect) {
        guard current != target,
              attribute("AXFullScreen", of: window) as? Bool != true,
              attribute(kAXMinimizedAttribute, of: window) as? Bool != true,
              canSet(kAXPositionAttribute, on: window), canSet(kAXSizeAttribute, on: window) else { return }

        var origin = target.origin
        var size = target.size
        guard let position = AXValueCreate(.cgPoint, &origin),
              let dimensions = AXValueCreate(.cgSize, &size),
              AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position) == .success else {
            return
        }
        if AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, dimensions) == .success {
            // The initial move can be constrained by the window's old size or display.
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position)
        } else {
            var oldOrigin = current.origin
            if let oldPosition = AXValueCreate(.cgPoint, &oldOrigin) {
                AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, oldPosition)
            }
        }
    }

    private func frame(of window: AXUIElement) -> CGRect? {
        guard let position = attribute(kAXPositionAttribute, of: window),
              let dimensions = attribute(kAXSizeAttribute, of: window),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(dimensions) == AXValueGetTypeID() else {
            return nil
        }
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(dimensions as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func canSet(_ name: String, on element: AXUIElement) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, name as CFString, &settable) == .success && settable.boolValue
    }
}
