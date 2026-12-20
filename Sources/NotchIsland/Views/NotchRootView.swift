import NotchIslandCore
import SwiftUI

struct NotchRootView: View {
    @Bindable var viewModel: NotchViewModel

    private var currentShape: NotchShape {
        if viewModel.isExpanded {
            return NotchShape(topCornerRadius: 14, bottomCornerRadius: 24)
        }
        return NotchShape(topCornerRadius: 8, bottomCornerRadius: 14)
    }

    private var containerSize: CGSize {
        if viewModel.isExpanded {
            return CGSize(
                width: NotchScreenMetrics.defaultExpandedSize.width + 28,
                height: NotchScreenMetrics.defaultExpandedSize.height
            )
        }
        let width: CGFloat
        if viewModel.hasLiveActivity {
            width = viewModel.metrics.notchWidth + NotchScreenMetrics.defaultWingWidth * 2 + 16
        } else {
            width = viewModel.metrics.notchWidth + 16
        }
        return CGSize(width: width, height: viewModel.metrics.notchHeight)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                if viewModel.isExpanded {
                    let theme = viewModel.selectedTheme
                    currentShape
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: .black, location: 0.0),
                                    .init(color: .black, location: 0.16),
                                    .init(color: Color(hex: theme.surfaceTopHex), location: 0.32),
                                    .init(color: Color(hex: theme.surfaceBottomHex), location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            currentShape
                                .stroke(
                                    Color(hex: theme.borderHex).opacity(theme.borderOpacity),
                                    lineWidth: 1
                                )
                        )
                        .shadow(
                            color: Color.black.opacity(0.55),
                            radius: 18,
                            x: 0,
                            y: 10
                        )
                } else {
                    currentShape
                        .fill(Color.black)
                        .overlay(
                            currentShape
                                .stroke(Color.white.opacity(0.04), lineWidth: 1)
                        )
                }

                Group {
                    if viewModel.isExpanded {
                        ExpandedNotchView(viewModel: viewModel)
                            .padding(.horizontal, 14)
                            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                    } else {
                        CollapsedNotchView(viewModel: viewModel)
                            .padding(.horizontal, 8)
                            .transition(.opacity)
                    }
                }
            }
            .frame(width: containerSize.width, height: containerSize.height)
            .clipShape(currentShape)
            .animation(.spring(response: 0.36, dampingFraction: 0.82), value: viewModel.isExpanded)
            .animation(.spring(response: 0.32, dampingFraction: 0.84), value: viewModel.hasLiveActivity)

            Spacer(minLength: 0)
        }
        .frame(
            width: NotchScreenMetrics.defaultPanelSize.width,
            height: NotchScreenMetrics.defaultPanelSize.height,
            alignment: .top
        )
        .background(Color.clear)
    }
}
