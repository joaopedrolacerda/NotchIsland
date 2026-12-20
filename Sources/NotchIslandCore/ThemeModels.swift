import Foundation

public enum NotchTheme: String, CaseIterable, Identifiable, Sendable, Codable, Equatable {
    case obsidian
    case midnight
    case aurora
    case sunset
    case graphite

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .obsidian:
            return "Obsidiana"
        case .midnight:
            return "Meia-Noite"
        case .aurora:
            return "Aurora"
        case .sunset:
            return "Pôr do Sol"
        case .graphite:
            return "Grafite"
        }
    }

    public var previewHex: String {
        switch self {
        case .obsidian:
            return "#94A3B8"
        case .midnight:
            return "#38BDF8"
        case .aurora:
            return "#10B981"
        case .sunset:
            return "#FB7185"
        case .graphite:
            return "#D4D4D8"
        }
    }

    public var surfaceTopHex: String {
        switch self {
        case .obsidian:
            return "#000000"
        case .midnight:
            return "#040814"
        case .aurora:
            return "#030F0D"
        case .sunset:
            return "#12060A"
        case .graphite:
            return "#0B0C0F"
        }
    }

    public var surfaceBottomHex: String {
        switch self {
        case .obsidian:
            return "#0B0B0F"
        case .midnight:
            return "#0F1B33"
        case .aurora:
            return "#0A2622"
        case .sunset:
            return "#29101C"
        case .graphite:
            return "#1F2229"
        }
    }

    public var borderHex: String {
        switch self {
        case .obsidian:
            return "#FFFFFF"
        case .midnight:
            return "#60A5FA"
        case .aurora:
            return "#2DD4BF"
        case .sunset:
            return "#FB7185"
        case .graphite:
            return "#E4E4E7"
        }
    }

    public var borderOpacity: Double {
        switch self {
        case .obsidian:
            return 0.12
        case .midnight, .aurora, .sunset:
            return 0.24
        case .graphite:
            return 0.18
        }
    }

    public var cardFillHex: String {
        switch self {
        case .obsidian:
            return "#FFFFFF"
        case .midnight:
            return "#60A5FA"
        case .aurora:
            return "#2DD4BF"
        case .sunset:
            return "#FB7185"
        case .graphite:
            return "#E4E4E7"
        }
    }

    public var cardFillOpacity: Double {
        switch self {
        case .obsidian:
            return 0.06
        case .midnight, .aurora, .sunset:
            return 0.09
        case .graphite:
            return 0.08
        }
    }

    public var accentHex: String {
        switch self {
        case .obsidian:
            return "#F97316"
        case .midnight:
            return "#38BDF8"
        case .aurora:
            return "#10B981"
        case .sunset:
            return "#FB923C"
        case .graphite:
            return "#F59E0B"
        }
    }

    public var secondaryAccentHex: String {
        switch self {
        case .obsidian:
            return "#34D399"
        case .midnight:
            return "#A78BFA"
        case .aurora:
            return "#22D3EE"
        case .sunset:
            return "#F472B6"
        case .graphite:
            return "#A1A1AA"
        }
    }

    public static func fromStorageKey(_ raw: String?) -> NotchTheme {
        guard let raw, let theme = NotchTheme(rawValue: raw) else {
            return .obsidian
        }
        return theme
    }
}
