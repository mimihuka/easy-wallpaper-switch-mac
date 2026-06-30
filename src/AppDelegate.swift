import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let dragMonitor = DragMonitor()
    private let colorSampler = WallpaperColorSampler()
    private let dropZoneModel = DropZoneModel()
    private var dropZonePanel: DropZonePanel!
    private lazy var settingsWindowController = SettingsWindowController(settings: settings)

    private var cancellables = Set<AnyCancellable>()
    /// Screen that the drop zone is currently anchored to.
    private var currentScreen: NSScreen = NSScreen.main ?? NSScreen.screens[0]
    /// True between drag-start and drag-end-or-drop, used to know whether to hide on drag-end.
    private var dropSucceeded = false

    private enum CacheKeys {
        static let palette = "cached_palette_v1"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        dropZonePanel = DropZonePanel(model: dropZoneModel)
        dropZonePanel.onDropCompleted = { [weak self] url, screen in
            self?.handleDrop(url: url, on: screen)
        }

        // Load the palette we sampled at the last successful drop, if any.
        // We deliberately do NOT read the current wallpaper file at launch —
        // that file lives in a TCC-protected folder (Downloads / Documents / ...)
        // and would trigger a permission prompt on every launch.
        if let cached = loadCachedPalette() {
            dropZoneModel.palette = cached
        }

        dragMonitor.onImageDragStarted = { [weak self] in
            self?.showDropZone()
        }
        dragMonitor.onDragEnded = { [weak self] in
            self?.hideDropZoneIfNoDrop()
        }
        dragMonitor.start()

        // When the user changes the corner setting, the panel may already be visible
        // (unlikely during settings session, but harmless). Pre-compute frames.
        settings.$corner
            .dropFirst()
            .sink { [weak self] _ in
                self?.repositionIfVisible()
            }
            .store(in: &cancellables)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        settingsWindowController.show()
        return true
    }

    // MARK: - Drop zone

    private func showDropZone() {
        let screen = WallpaperService.screenUnderCursor()
        currentScreen = screen
        dropSucceeded = false
        dropZonePanel.show(at: settings.corner, on: screen, animated: true)
    }

    private func hideDropZoneIfNoDrop() {
        guard !dropSucceeded else {
            dropSucceeded = false
            return
        }
        dropZonePanel.hide(at: settings.corner, on: currentScreen, animated: true)
    }

    private func handleDrop(url: URL, on screen: NSScreen) {
        dropSucceeded = true
        dragMonitor.markHandled()
        do {
            try WallpaperService.apply(url, to: screen)
            // Sample the palette from the URL the user just dropped — we already
            // have access to this file because the drag delivered it to us.
            colorSampler.refresh(from: url, screen: screen) { [weak self] palette in
                self?.dropZoneModel.palette = palette
                self?.saveCachedPalette(palette)
            }
        } catch {
            NSLog("Failed to set wallpaper: \(error)")
        }
        // Brief delay so user sees the hover-darken state register, then slide out.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self else { return }
            self.dropZonePanel.hide(at: self.settings.corner, on: screen, animated: true)
        }
    }

    private func repositionIfVisible() {
        guard dropZonePanel.isVisible else { return }
        dropZonePanel.show(at: settings.corner, on: currentScreen, animated: true)
    }

    // MARK: - Palette persistence

    private func loadCachedPalette() -> Palette? {
        guard let dict = UserDefaults.standard.dictionary(forKey: CacheKeys.palette) as? [String: [Double]],
              let tint = dict["tint"], tint.count == 4,
              let stroke = dict["stroke"], stroke.count == 4,
              let hover = dict["hover"], hover.count == 4 else {
            return nil
        }
        return Palette(
            tint: Self.color(from: tint),
            stroke: Self.color(from: stroke),
            hoverFill: Self.color(from: hover)
        )
    }

    private func saveCachedPalette(_ palette: Palette) {
        let dict: [String: [Double]] = [
            "tint": Self.rgba(palette.tint),
            "stroke": Self.rgba(palette.stroke),
            "hover": Self.rgba(palette.hoverFill),
        ]
        UserDefaults.standard.set(dict, forKey: CacheKeys.palette)
    }

    private static func rgba(_ color: NSColor) -> [Double] {
        let c = color.usingColorSpace(.sRGB) ?? color
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [Double(r), Double(g), Double(b), Double(a)]
    }

    private static func color(from rgba: [Double]) -> NSColor {
        NSColor(srgbRed: CGFloat(rgba[0]), green: CGFloat(rgba[1]), blue: CGFloat(rgba[2]), alpha: CGFloat(rgba[3]))
    }
}
