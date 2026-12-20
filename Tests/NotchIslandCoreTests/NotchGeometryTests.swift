import CoreGraphics
import Testing
@testable import NotchIslandCore

@Suite("NotchGeometry")
struct NotchGeometryTests {
    @Test("Computes hardware notch metrics from auxiliary areas")
    func hardwareNotchMetrics() {
        let frame = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let metrics = NotchScreenMetrics(
            screenFrame: frame,
            safeAreaTop: 38,
            auxLeftWidth: 650,
            auxRightWidth: 650
        )

        #expect(metrics.hasHardwareNotch == true)
        #expect(metrics.notchWidth == 212)
        #expect(metrics.notchHeight == 38)
    }

    @Test("Falls back cleanly when screen has no hardware notch")
    func nonNotchFallbackMetrics() {
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let metrics = NotchScreenMetrics(
            screenFrame: frame,
            safeAreaTop: 0,
            auxLeftWidth: nil,
            auxRightWidth: nil
        )

        #expect(metrics.hasHardwareNotch == false)
        #expect(metrics.notchWidth == 190)
        #expect(metrics.notchHeight == 32)
    }

    @Test("Panel frame stays centered and flush with screen top edge")
    func panelFrameAlignment() {
        let frame = CGRect(x: 100, y: 0, width: 1440, height: 900)
        let metrics = NotchScreenMetrics(
            screenFrame: frame,
            safeAreaTop: 0,
            auxLeftWidth: nil,
            auxRightWidth: nil
        )
        let panel = metrics.panelFrame(maxExpandedSize: CGSize(width: 560, height: 260))

        #expect(panel.midX == frame.midX)
        #expect(panel.maxY == frame.maxY)
        #expect(panel.width == 560)
        #expect(panel.height == 260)
    }

    @Test("Active hit rect expands for wings and expanded state")
    func activeRectStates() {
        let frame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let metrics = NotchScreenMetrics(
            screenFrame: frame,
            notchWidth: 200,
            notchHeight: 36,
            hasHardwareNotch: true
        )

        let collapsed = metrics.activeRectInScreen(state: .collapsed, wingWidth: 50)
        let withWings = metrics.activeRectInScreen(state: .collapsedWithWings, wingWidth: 50)
        let expanded = metrics.activeRectInScreen(state: .expanded, expandedSize: CGSize(width: 520, height: 216), wingWidth: 50)

        #expect(collapsed.width == 200)
        #expect(withWings.width == 300)
        #expect(expanded.width == 520)
        #expect(expanded.height == 216)
        #expect(NotchScreenMetrics.containsMouse(CGPoint(x: 720, y: 890), in: collapsed))
        #expect(!NotchScreenMetrics.containsMouse(CGPoint(x: 500, y: 890), in: collapsed))
        #expect(NotchScreenMetrics.containsMouse(CGPoint(x: 580, y: 890), in: withWings))
    }
}
