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
                currentShape
                    .fill(Color.black)
                    .overlay(
                        currentShape
                            .stroke(
                                Color.white.opacity(viewModel.isExpanded ? 0.12 : 0.04),
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: Color.black.opacity(viewModel.isExpanded ? 0.52 : 0.0),
                        radius: viewModel.isExpanded ? 18 : 0,
                        x: 0,
                        y: viewModel.isExpanded ? 10 : 0
                    )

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
