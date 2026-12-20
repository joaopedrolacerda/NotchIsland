import Foundation
import Testing
@testable import NotchIslandCore

@Suite("LaunchAgentPlistBuilder")
struct LaunchAtLoginTests {
    @Test("Generates valid XML plist with expected LaunchAgent keys")
    func validPlistGeneration() throws {
        let xml = LaunchAgentPlistBuilder.makePlistXML(
            label: "com.joao.NotchIsland",
            appBundlePath: "/Applications/NotchIsland.app"
        )
        let data = try #require(xml.data(using: .utf8))
        let plist = try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )

        #expect(plist["Label"] as? String == "com.joao.NotchIsland")
        #expect(plist["RunAtLoad"] as? Bool == true)
        #expect(plist["ProcessType"] as? String == "Interactive")
        #expect(
            plist["ProgramArguments"] as? [String] == [
                "/usr/bin/open",
                "-a",
                "/Applications/NotchIsland.app"
            ]
        )
    }

    @Test("Escapes XML special characters safely in app path and label")
    func escapesSpecialXMLCharacters() throws {
        let xml = LaunchAgentPlistBuilder.makePlistXML(
            label: "com.test.App&One",
            appBundlePath: "/Users/joao/Apps & Tools/<Notch>/NotchIsland.app"
        )
        let data = try #require(xml.data(using: .utf8))
        let plist = try #require(
            try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )

        #expect(plist["Label"] as? String == "com.test.App&One")
        let args = try #require(plist["ProgramArguments"] as? [String])
        #expect(args == ["/usr/bin/open", "-a", "/Users/joao/Apps & Tools/<Notch>/NotchIsland.app"])
    }
}
