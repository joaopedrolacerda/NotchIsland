import Foundation

public enum StickyColor: String, CaseIterable, Sendable, Codable, Equatable {
    case yellow
    case pink
    case blue
    case green
    case purple

    public var displayName: String {
        switch self {
        case .yellow:
            return "Amarelo"
        case .pink:
            return "Rosa"
        case .blue:
            return "Azul"
        case .green:
            return "Verde"
        case .purple:
            return "Roxo"
        }
    }

    public var accentHex: String {
        switch self {
        case .yellow:
            return "#FACC15"
        case .pink:
            return "#F472B6"
        case .blue:
            return "#38BDF8"
        case .green:
            return "#4ADE80"
        case .purple:
            return "#C084FC"
        }
    }

    public var paperHex: String {
        switch self {
        case .yellow:
            return "#FEF08A"
        case .pink:
            return "#FBCFE8"
        case .blue:
            return "#BAE6FD"
        case .green:
            return "#BBF7D0"
        case .purple:
            return "#E9D5FF"
        }
    }
}

public struct StickyNoteItem: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public var text: String
    public var color: StickyColor
    public var isCompleted: Bool
    public var isPinned: Bool
    public var isFloating: Bool
    public var windowX: Double?
    public var windowY: Double?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        text: String,
        color: StickyColor = .yellow,
        isCompleted: Bool = false,
        isPinned: Bool = false,
        isFloating: Bool = false,
        windowX: Double? = nil,
        windowY: Double? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.color = color
        self.isCompleted = isCompleted
        self.isPinned = isPinned
        self.isFloating = isFloating
        self.windowX = windowX
        self.windowY = windowY
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct StickyNotesBoard: Sendable, Equatable, Codable {
    public private(set) var items: [StickyNoteItem]

    public init(items: [StickyNoteItem] = []) {
        self.items = items
    }

    /// Incomplete before completed; among incomplete, pinned first; then newest `createdAt` descending.
    public var orderedItems: [StickyNoteItem] {
        items.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            if !lhs.isCompleted && lhs.isPinned != rhs.isPinned {
                return lhs.isPinned
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt > rhs.createdAt
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public var activeCount: Int {
        items.reduce(0) { $0 + ($1.isCompleted ? 0 : 1) }
    }

    public var completedCount: Int {
        items.reduce(0) { $0 + ($1.isCompleted ? 1 : 0) }
    }

    public func note(id: UUID) -> StickyNoteItem? {
        items.first { $0.id == id }
    }

    @discardableResult
    public mutating func add(
        text: String,
        color: StickyColor,
        now: Date = Date()
    ) -> StickyNoteItem? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = StickyNoteItem(
            text: trimmed,
            color: color,
            createdAt: now,
            updatedAt: now
        )
        items.append(item)
        return item
    }

    public mutating func updateText(id: UUID, text: String, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].text = text
        items[index].updatedAt = now
    }

    public mutating func toggleCompleted(id: UUID, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isCompleted.toggle()
        items[index].updatedAt = now
    }

    public mutating func togglePinned(id: UUID, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        items[index].updatedAt = now
    }

    public mutating func setColor(id: UUID, color: StickyColor, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].color = color
        items[index].updatedAt = now
    }

    public mutating func setFloating(id: UUID, isFloating: Bool, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isFloating = isFloating
        items[index].updatedAt = now
    }

    public mutating func updatePosition(id: UUID, x: Double, y: Double) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].windowX = x
        items[index].windowY = y
    }

    public mutating func delete(id: UUID) {
        items.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func clearCompleted() -> Int {
        let before = items.count
        items.removeAll { $0.isCompleted }
        return before - items.count
    }

    public func encodeJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    public static func decodeJSON(_ data: Data) throws -> StickyNotesBoard {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(StickyNotesBoard.self, from: data)
    }
}
