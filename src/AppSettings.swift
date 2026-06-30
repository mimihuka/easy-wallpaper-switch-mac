import AppKit
import Combine
import Foundation

enum Corner: String, CaseIterable, Identifiable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .topLeft: return "左上"
        case .topRight: return "右上"
        case .bottomLeft: return "左下"
        case .bottomRight: return "右下"
        }
    }
}

final class AppSettings: ObservableObject {
    private enum Keys {
        static let corner = "drop_zone_corner"
        static let launchAtLogin = "launch_at_login"
    }

    @Published var corner: Corner {
        didSet {
            guard corner != oldValue else { return }
            UserDefaults.standard.set(corner.rawValue, forKey: Keys.corner)
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != oldValue else { return }
            UserDefaults.standard.set(launchAtLogin, forKey: Keys.launchAtLogin)
            do {
                try LaunchAtLogin.set(launchAtLogin)
            } catch {
                NSLog("LaunchAtLogin update failed: \(error)")
            }
        }
    }

    init() {
        let defaults = UserDefaults.standard
        let rawCorner = defaults.string(forKey: Keys.corner) ?? Corner.bottomRight.rawValue
        self.corner = Corner(rawValue: rawCorner) ?? .bottomRight
        self.launchAtLogin = LaunchAtLogin.isEnabled
    }
}
