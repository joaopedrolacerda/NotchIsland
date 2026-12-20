import AppKit
import NotchIslandCore
import SwiftUI

struct CalendarTabView: View {
    let calendar: CalendarController
    var theme: NotchTheme = .obsidian

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: theme.cardFillHex).opacity(theme.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(hex: theme.borderHex).opacity(theme.borderOpacity * 0.7), lineWidth: 1)
                )

            switch calendar.authorizationState {
            case .notDetermined:
                permissionOnboarding
            case .denied:
                permissionDenied
            case .authorized:
                eventsContent
            }
        }
    }

    private var permissionOnboarding: some View {
        VStack(spacing: 10) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 26))
                .foregroundStyle(Color.blue.opacity(0.9))
            Text("Veja seus próximos compromissos")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Text("O NotchIsland lê sua agenda localmente usando o EventKit.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.55))
            Button {
                calendar.requestAccess()
            } label: {
                Text("Permitir acesso ao Calendário")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(Color.blue, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
    }

    private var permissionDenied: some View {
        VStack(spacing: 10) {
            Image(systemName: "lock.shield")
                .font(.system(size: 24))
                .foregroundStyle(Color.orange)
            Text("Acesso ao Calendário bloqueado")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
            Text("Ative a permissão em Ajustes do Sistema > Privacidade > Calendários.")
                .font(.system(size: 10.5))
                .foregroundStyle(.white.opacity(0.58))
                .multilineTextAlignment(.center)
            Button {
                calendar.openSystemCalendarSettings()
            } label: {
                Text("Abrir Ajustes do Sistema")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(Color.orange, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
    }

    @ViewBuilder
    private var eventsContent: some View {
        if calendar.upcomingEvents.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 24))
                    .foregroundStyle(Color.green.opacity(0.85))
                Text("Tudo livre hoje e amanhã!")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                Button {
                    calendar.refresh()
                } label: {
                    Text("Atualizar")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .buttonStyle(.plain)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(calendar.upcomingEvents) { event in
                        eventRow(event)
                    }
                }
                .padding(10)
            }
        }
    }

    private func eventRow(_ event: CalendarEventItem) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(hex: event.calendarColorHex))
                .frame(width: 3.5, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(CalendarTimeFormatter.timeRange(for: event))
                        .font(.system(size: 10.5, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.62))
                    Text("•")
                        .foregroundStyle(.white.opacity(0.35))
                    Text(event.calendarName)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            Text(CalendarTimeFormatter.relativeLabel(for: event))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(event.isStartingSoon() ? Color.orange : .white.opacity(0.75))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(event.isStartingSoon() ? Color.orange.opacity(0.18) : Color.white.opacity(0.1))
                )

            if let url = event.meetingURL {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Text("Entrar")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.blue, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
