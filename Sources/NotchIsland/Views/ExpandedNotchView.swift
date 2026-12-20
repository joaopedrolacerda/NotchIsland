import NotchIslandCore
import SwiftUI

struct ExpandedNotchView: View {
    @Bindable var viewModel: NotchViewModel

    private var headerHeight: CGFloat {
        max(32, viewModel.metrics.notchHeight)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
                .frame(height: headerHeight)

            if let message = viewModel.bannerMessage {
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.orange)
                    Text(message)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal, 14)
                .padding(.top, 2)
                .padding(.bottom, 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            Group {
                switch viewModel.selectedTab {
                case .overview:
                    OverviewTabView(viewModel: viewModel)
                case .pomodoro:
                    PomodoroTabView(pomodoro: viewModel.pomodoro)
                case .calendar:
                    CalendarTabView(calendar: viewModel.calendar)
                case .notes:
                    NotesTabView(viewModel: viewModel)
                case .stickies:
                    StickiesTabView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .frame(
            width: NotchScreenMetrics.defaultExpandedSize.width,
            height: NotchScreenMetrics.defaultExpandedSize.height
        )
    }

    private var headerBar: some View {
        HStack(spacing: 0) {
            // Left flank: Compact icon+label pills (active shows title, inactive shows icon)
            HStack(spacing: 3) {
                ForEach(NotchTab.allCases) { tab in
                    let isSelected = viewModel.selectedTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            viewModel.selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: tab.iconName)
                                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                            if isSelected {
                                Text(tab.title)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.58))
                        .padding(.horizontal, isSelected ? 8 : 0)
                        .frame(width: isSelected ? nil : 24, height: 22)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color.white.opacity(0.18) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                    .help(tab.title)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 10)

            // Center spacer matching hardware notch / camera
            Color.clear
                .frame(width: min(viewModel.metrics.notchWidth, 185), height: headerHeight)

            // Right flank: Pin and collapse controls
            HStack(spacing: 6) {
                Button {
                    viewModel.togglePin()
                } label: {
                    Image(systemName: viewModel.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(viewModel.isPinned ? Color.orange : .white.opacity(0.65))
                        .frame(width: 24, height: 24)
                        .background(
                            Circle().fill(viewModel.isPinned ? Color.orange.opacity(0.18) : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .help(viewModel.isPinned ? "Desafixar ilha" : "Fixar ilha aberta")

                Button {
                    viewModel.isPinned = false
                    viewModel.collapse()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.68))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help("Recolher ilha")
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 12)
        }
    }
}
