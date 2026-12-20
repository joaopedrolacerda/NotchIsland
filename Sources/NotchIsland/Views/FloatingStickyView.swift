import NotchIslandCore
import SwiftUI

struct FloatingStickyView: View {
    let noteID: UUID
    let controller: StickyNotesController
    let onRequestFocus: () -> Void

    private static let inkColor = Color(hex: "#1C1917")

    var body: some View {
        if let note = controller.note(id: noteID) {
            let paper = Color(hex: note.color.paperHex)
            let strip = Color(hex: note.color.accentHex)

            VStack(spacing: 0) {
                // Draggable colored top bar
                HStack(spacing: 5) {
                    HStack(spacing: 4) {
                        ForEach(StickyColor.allCases, id: \.self) { color in
                            Button {
                                controller.setColor(id: note.id, color: color)
                            } label: {
                                Circle()
                                    .fill(Color(hex: color.accentHex))
                                    .frame(width: 9, height: 9)
                                    .overlay(
                                        Circle()
                                            .stroke(
                                                Self.inkColor.opacity(note.color == color ? 0.75 : 0.2),
                                                lineWidth: note.color == color ? 1.5 : 0.5
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(color.displayName)
                        }
                    }

                    Spacer()

                    Button {
                        controller.toggleCompleted(id: note.id)
                    } label: {
                        Image(systemName: note.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Self.inkColor.opacity(note.isCompleted ? 0.9 : 0.55))
                    }
                    .buttonStyle(.plain)
                    .help(note.isCompleted ? "Marcar como pendente" : "Concluir lembrete")

                    Button {
                        controller.setFloating(id: note.id, isFloating: false)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Self.inkColor.opacity(0.65))
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .help("Recolher para a ilha")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(strip.opacity(0.45))

                // Editable sticky note text
                TextEditor(
                    text: Binding(
                        get: { controller.note(id: noteID)?.text ?? "" },
                        set: { controller.updateText(id: noteID, text: $0) }
                    )
                )
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Self.inkColor.opacity(note.isCompleted ? 0.55 : 0.95))
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .simultaneousGesture(
                    TapGesture().onEnded {
                        onRequestFocus()
                    }
                )
            }
            .background(paper)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Self.inkColor.opacity(0.14), lineWidth: 1)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
