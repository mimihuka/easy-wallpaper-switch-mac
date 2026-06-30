import AppKit
import Foundation
import UniformTypeIdentifiers

enum WallpaperServiceError: Error {
    case notAnImage
}

enum WallpaperService {
    static func apply(_ url: URL, to screen: NSScreen) throws {
        let values = try url.resourceValues(forKeys: [.contentTypeKey])
        guard let type = values.contentType, type.conforms(to: .image) else {
            throw WallpaperServiceError.notAnImage
        }
        try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [:])
    }

    /// Screen currently under the mouse cursor, fallback to main.
    static func screenUnderCursor() -> NSScreen {
        let location = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(location, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}
