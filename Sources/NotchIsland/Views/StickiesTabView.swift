import NotchIslandCore
import SwiftUI

struct StickiesTabView: View {
    @Bindable var viewModel: NotchViewModel
    @FocusState private var isComposerFocused: Bool

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    private var canAdd: Bool {
        !viewModel.stickies.newNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        @Bindable var stickies = viewModel.stickies

        VStack(spacing: 8) {
            // Top creator bar
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: stickies.selectedColor.accentHex))
                        .frame(width: 8, height: 8)

                    TextField("Novo post-it…", text: $stickies.newNoteText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.95))
                        .focused($isComposerFocused)
                        .onSubmit {
                            stickies.addFromComposer()
                        }
                        .simultaneousGesture(
                            TapGesture().onEnded {
                                viewModel.onRequestKeyFocus?()
                                isComposerFocused = true
                            }
                        )
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(
                                    isComposerFocused
                                        ? Color(hex: stickies.selectedColor.accentHex).opacity(0.75)
                                        : Color.white.opacity(0.1),
                                    lineWidth: 1
                                )
                        )
                )

                // Color picker dots
                HStack(spacing: 4) {
                    ForEach(StickyColor.allCases, id: \.self) { color in
                        Button {
                            stickies.selectedColor = color
                        } label: {
                            Circle()
                                .fill(Color(hex: color.accentHex))
                                .frame(width: 13, height: 13)
                                .overlay(
                                    Circle()
                                        .stroke(
                                            Color.white.opacity(stickies.selectedColor == color ? 0.95 : 0),
                                            lineWidth: 1.5
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help(color.displayName)
                    }
                }

                Button {
                    stickies.addFromComposer()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 24, height: 24)
                        .background(
                            Circle()
                                .fill(
                                    canAdd
                                        ? Color(hex: stickies.selectedColor.accentHex)
                                        : Color(hex: stickies.selectedColor.accentHex).opacity(0.35)
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)
                .help("Adicionar post-it")

                if stickies.completedCount > 0 {
                    Button {
                        stickies.clearCompleted()
                    } label: {
                        Text("Limpar")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.09), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Remover post-its concluídos")
                }
            }

            // Board grid or empty state
            if stickies.orderedItems.isEmpty {
                Spacer(minLength: 0)
                VStack(spacing: 6) {
                    Image(systemName: "square.on.square.dashed")
                        .font(.system(size: 24))
                        .foregroundStyle(.white.opacity(0.35))
                    Text("Nenhum post-it ainda")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("Crie lembretes coloridos aqui ou fixe na tela")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(stickies.orderedItems) { note in
                            stickyCard(note)
                        }
                    }
                    .padding(.bottom, 2)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: viewModel.selectedTheme.cardFillHex).opacity(viewModel.selectedTheme.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            Color(hex: viewModel.selectedTheme.borderHex)
                                .opacity(viewModel.selectedTheme.borderOpacity * 0.7),
                            lineWidth: 1
                        )
                )
        )
        .onChange(of: isComposerFocused) { _, focused in
            viewModel.isEditingText = focused
            if focused {
                viewModel.onRequestKeyFocus?()
            }
        }
        .onDisappear {
            viewModel.isEditingText = false
        }
    }

    private func stickyCard(_ note: StickyNoteItem) -> some View {
        let accent = Color(hex: note.color.accentHex)

        return VStack(alignment: .leading, spacing: 0) {
            // Colored top bar
            accent
                .opacity(note.isCompleted ? 0.35 : 0.9)
                .frame(height: 3)

            VStack(alignment: .leading, spacing: 5) {
                // Micro actions row
                HStack(spacing: 5) {
                    Button {
                        viewModel.stickies.toggleCompleted(id: note.id)
                    } label: {
                        Image(systemName: note.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(note.isCompleted ? accent : .white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .help(note.isCompleted ? "Marcar como pendente" : "Concluir")

                    Button {
                        viewModel.stickies.togglePinned(id: note.id)
                    } label: {
                        Image(systemName: note.isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(note.isPinned ? accent : .white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help(note.isPinned ? "Desafixar do topo" : "Fixar no topo")

                    Spacer(minLength: 0)

                    Button {
                        viewModel.stickies.toggleFloating(id: note.id)
                    } label: {
                        Image(systemName: note.isFloating ? "macwindow" : "arrow.up.right.square")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(note.isFloating ? accent : .white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                    .help(note.isFloating ? "Recolher da tela" : "Fixar na tela")

                    Button {
                        viewModel.stickies.delete(id: note.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .help("Excluir")
                }

                // Body text
                Text(note.text)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(note.isCompleted ? 0.42 : 0.94))
                    .strikethrough(note.isCompleted, color: .white.opacity(0.4))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(minHeight: 74, maxHeight: 82)
        .background(accent.opacity(note.isCompleted ? 0.08 : 0.16))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(accent.opacity(note.isCompleted ? 0.18 : 0.36), lineWidth: 1)
        )
        .contextMenu {
            Button(note.isFloating ? "Recolher da tela" : "Fixar na tela") {
                viewModel.stickies.toggleFloating(id: note.id)
            }
            Button(note.isPinned ? "Desafixar do topo" : "Fixar no topo") {
                viewModel.stickies.togglePinned(id: note.id)
            }
            Menu("Mudar cor") {
                ForEach(StickyColor.allCases, id: \.self) { color in
                    Button(color.displayName) {
                        viewModel.stickies.setColor(id: note.id, color: color)
                    }
                }
            }
            Button("Copiar") {
                viewModel.stickies.copyToClipboard(note)
            }
            Divider()
            Button("Excluir", role: .destructive) {
                viewModel.stickies.delete(id: note.id)
            }
        }
    }
}
