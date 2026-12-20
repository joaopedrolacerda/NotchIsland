import Foundation
import Testing
@testable import NotchIslandCore

@Suite("NotchTheme")
struct ThemeTests {
    @Test("All themes have unique raw values, display names, and valid 6-char hex colors")
    func themeDefinitionsValid() {
        let all = NotchTheme.allCases
        #expect(all.count == 5)
        #expect(Set(all.map(\.rawValue)).count == all.count)

        let hexPattern = /^#[0-9A-Fa-f]{6}$/
        for theme in all {
            #expect(!theme.displayName.isEmpty)
            #expect(theme.previewHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.surfaceTopHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.surfaceBottomHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.borderHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.cardFillHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.accentHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.secondaryAccentHex.wholeMatch(of: hexPattern) != nil)
            #expect(theme.borderOpacity > 0 && theme.borderOpacity <= 1)
            #expect(theme.cardFillOpacity > 0 && theme.cardFillOpacity <= 1)
        }
    }

    @Test("fromStorageKey resolves known themes and falls back to obsidian")
    func storageKeyFallback() {
        #expect(NotchTheme.fromStorageKey(nil) == .obsidian)
        #expect(NotchTheme.fromStorageKey("") == .obsidian)
        #expect(NotchTheme.fromStorageKey("unknown-theme") == .obsidian)
        #expect(NotchTheme.fromStorageKey("aurora") == .aurora)
        #expect(NotchTheme.fromStorageKey("midnight") == .midnight)
        #expect(NotchTheme.fromStorageKey("sunset") == .sunset)
        #expect(NotchTheme.fromStorageKey("graphite") == .graphite)
    }
}
