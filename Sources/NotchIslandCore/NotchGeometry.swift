import CoreGraphics
import Foundation

public enum NotchDisplayState: Sendable, Equatable {
    case collapsed
    case collapsedWithWings
    case expanded
}

public struct NotchScreenMetrics: Sendable, Equatable {
    public let screenFrame: CGRect
    public let notchWidth: CGFloat
    public let notchHeight: CGFloat
    public let hasHardwareNotch: Bool

    public init(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        auxLeftWidth: CGFloat?,
        auxRightWidth: CGFloat?
    ) {
        self.screenFrame = screenFrame
        if let left = auxLeftWidth, let right = auxRightWidth, safeAreaTop > 0 {
            self.notchWidth = max(160, screenFrame.width - left - right)
            self.notchHeight = max(32, safeAreaTop)
            self.hasHardwareNotch = true
        } else {
            self.notchWidth = 190
            self.notchHeight = 32
            self.hasHardwareNotch = false
        }
    }

    public init(
        screenFrame: CGRect,
        notchWidth: CGFloat,
        notchHeight: CGFloat,
        hasHardwareNotch: Bool
    ) {
        self.screenFrame = screenFrame
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.hasHardwareNotch = hasHardwareNotch
    }

    public static let defaultExpandedSize = CGSize(width: 600, height: 232)
    public static let defaultPanelSize = CGSize(width: 640, height: 276)
    public static let defaultWingWidth: CGFloat = 52

    /// Returns the fixed floating panel frame centered horizontally and flush with the top edge of the screen.
    public func panelFrame(maxExpandedSize: CGSize = Self.defaultPanelSize) -> CGRect {
        let originX = screenFrame.midX - maxExpandedSize.width / 2.0
        let originY = screenFrame.maxY - maxExpandedSize.height
        return CGRect(
            x: originX,
            y: originY,
            width: maxExpandedSize.width,
            height: maxExpandedSize.height
        )
    }

    /// Returns the exact screen-space rectangle occupied by the visible notch pill / card for hit testing.
    public func activeRectInScreen(
        state: NotchDisplayState,
        expandedSize: CGSize = Self.defaultExpandedSize,
        wingWidth: CGFloat = Self.defaultWingWidth
    ) -> CGRect {
        let size: CGSize
        switch state {
        case .collapsed:
            size = CGSize(width: notchWidth, height: notchHeight)
        case .collapsedWithWings:
            size = CGSize(width: notchWidth + wingWidth * 2, height: notchHeight)
        case .expanded:
            size = CGSize(width: expandedSize.width, height: expandedSize.height)
        }

        let originX = screenFrame.midX - size.width / 2.0
        let originY = screenFrame.maxY - size.height
        return CGRect(origin: CGPoint(x: originX, y: originY), size: size)
    }

    public static func containsMouse(_ point: CGPoint, in rect: CGRect, margin: CGFloat = 0) -> Bool {
        rect.insetBy(dx: -margin, dy: -margin).contains(point)
    }
}
