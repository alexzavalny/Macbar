import AppKit
import CoreGraphics

/// Window-list bounds use the same top-left coordinate system as display bounds.
enum FullScreenDetection {
    static func coversDisplay(_ window: CGRect, display: CGRect) -> Bool {
        guard !display.isEmpty, !window.isEmpty else { return false }
        let tolerance: CGFloat = 2
        return window.minX <= display.minX + tolerance && window.maxX >= display.maxX - tolerance &&
            window.minY <= display.minY + tolerance && window.maxY >= display.maxY - tolerance
    }

    static func isCovered(display: CGRect, windows: [CGRect]) -> Bool {
        // Ignore small floating windows over a video, but let a substantial window
        // in front of it determine the visible state of the display.
        guard let foremost = windows.first(where: {
            let intersection = $0.intersection(display)
            return !intersection.isNull && intersection.width >= display.width * 0.8 &&
                intersection.height >= display.height * 0.8
        }) else { return false }
        return coversDisplay(foremost, display: display)
    }

    /// Windows above the bar cover it themselves if opaque; transparent ones, such as
    /// drag-and-drop overlays (layer 500), must not hide it.
    static func isBelowBar(layer: Int) -> Bool {
        (0..<NSWindow.Level.statusBar.rawValue).contains(layer)
    }

    static func isMainDisplayCovered() -> Bool {
        isCovered(display: CGDisplayBounds(CGMainDisplayID()), windows: visibleWindowFrames())
    }

    /// Diagnostics only: every on-screen window covering `display`, unfiltered.
    static func coveringWindowDescriptions(display: CGRect) -> [String] {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.compactMap { info in
            guard let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  coversDisplay(frame, display: display) else { return nil }
            return "\(info[kCGWindowOwnerName as String] as? String ?? "?") '\(info[kCGWindowName as String] as? String ?? "")' layer \(info[kCGWindowLayer as String] as? Int ?? -1) alpha \(info[kCGWindowAlpha as String] as? Double ?? -1)"
        }
    }

    static func visibleWindowFrames() -> [CGRect] {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return windows.compactMap { info -> CGRect? in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != ownPID,
                  let layer = info[kCGWindowLayer as String] as? Int, isBelowBar(layer: layer),
                  let alpha = info[kCGWindowAlpha as String] as? Double, alpha > 0,
                  let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return nil }
            return frame
        }
    }
}
