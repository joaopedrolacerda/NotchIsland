import NotchIslandCore
import SwiftUI

struct NotesTabView: View {
    @Bindable var viewModel: NotchViewModel
    @FocusState private var isEditorFocused: Bool

    private var hasDraft: Bool {
        !viewModel.notes.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(spacing: 10) {
            composerCard
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)

            recentNotesCard
                .frame(width: 215)
        }
        .onAppear {
            if !viewModel.notes.hasSyncedOnce && !viewModel.notes.isLoading {
                Task { await viewModel.notes.refreshNotes() }
            }
        }
        .onChange(of: isEditorFocused) { _, focused in
            viewModel.isEditingText = focused
            if focused {
                viewModel.onRequestKeyFocus?()
            }
        }
        .onDisappear {
            viewModel.isEditingText = false
        }
    }

    private var composerCard: some View {
        @Bindable var notes = viewModel.notes

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Nota Rápida", systemImage: "square.and.pencil")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.88))

                Spacer()

                if hasDraft {
                    Button {
                        notes.clearDraft()
                    } label: {
                        Text("Limpar")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }

            ZStack(alignment: .topLeading) {
                if notes.draftText.isEmpty {
                    Text("Escreva uma nota rápida… (⌘↵ para salvar)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.32))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $notes.draftText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.95))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
                    .focused($isEditorFocused)
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            viewModel.onRequestKeyFocus?()
                            isEditorFocused = true
                        }
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.black.opacity(0.34))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(
                                isEditorFocused ? Color.yellow.opacity(0.55) : Color.white.opacity(0.08),
                                lineWidth: 1
                            )
                    )
            )

            HStack(spacing: 8) {
                Button {
                    Task { await viewModel.notes.saveDraftToAppleNotes() }
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.notes.isSaving {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(.black)
                        } else {
                            Image(systemName: "arrow.up.doc.fill")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        Text("Salvar no Notas")
                            .font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(hasDraft && !viewModel.notes.isSaving ? Color.yellow : Color.yellow.opacity(0.35))
                    )
                }
                .buttonStyle(.plain)
                .disabled(!hasDraft || viewModel.notes.isSaving)
                .keyboardShortcut(.return, modifiers: .command)

                Button {
                    viewModel.notes.openNotesApp()
                } label: {
                    Text("Abrir Notas")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.09), in: Capsule())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if let status = viewModel.notes.statusMessage {
                    Text(status)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Color.green)
                        .lineLimit(1)
                } else if let error = viewModel.notes.errorMessage {
                    Text(error)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(Color.orange)
                        .lineLimit(1)
                        .help(error)
                }
            }
        }
        .padding(10)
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
    }

    private var recentNotesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NOTAS RECENTES")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.45))

                Spacer()

                Button {
                    Task { await viewModel.notes.refreshNotes() }
                } label: {
                    if viewModel.notes.isLoading {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                }
                .buttonStyle(.plain)
                .disabled(viewModel.notes.isLoading)
                .help("Atualizar notas do app Notas")
            }

            if viewModel.notes.isLoading && viewModel.notes.recentNotes.isEmpty {
                Spacer()
                HStack {
                    Spacer()
                    ProgressView()
                        .controlSize(.small)
                    Spacer()
                }
                Spacer()
            } else if viewModel.notes.recentNotes.isEmpty {
                Spacer()
                VStack(spacing: 6) {
                    Image(systemName: "note.text")
                        .font(.system(size: 18))
                        .foregroundStyle(.white.opacity(0.35))
                    if let error = viewModel.notes.errorMessage {
                        Text(error)
                            .font(.system(size: 9.5))
                            .foregroundStyle(Color.orange)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                    } else {
                        Text(viewModel.notes.hasSyncedOnce ? "Nenhuma nota encontrada" : "Conecte ao app Notas")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.5))
                            .multilineTextAlignment(.center)
                    }
                    Button {
                        Task { await viewModel.notes.refreshNotes() }
                    } label: {
                        Text("Sincronizar Notas")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.yellow.opacity(0.9), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 5) {
                        ForEach(viewModel.notes.recentNotes) { note in
                            noteRow(note)
                        }
                    }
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
    }

    private func noteRow(_ note: QuickNoteItem) -> some View {
        HStack(spacing: 6) {
            Button {
                viewModel.notes.openInAppleNotes(note)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(note.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if !note.bodyPreview.isEmpty {
                        Text(note.bodyPreview)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.52))
                            .lineLimit(1)
                    }

                    Text(note.folderName)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(Color.yellow.opacity(0.8))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Abrir no app Notas")

            if hasDraft {
                Button {
                    Task { await viewModel.notes.appendDraft(to: note) }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Color.yellow.opacity(0.92)))
                }
                .buttonStyle(.plain)
                .help("Anexar rascunho a esta nota")
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contextMenu {
            Button("Abrir no Notas") {
                viewModel.notes.openInAppleNotes(note)
            }
            Button("Copiar") {
                viewModel.notes.copyToClipboard(note)
            }
        }
    }
}
