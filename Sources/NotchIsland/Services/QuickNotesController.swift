import AppKit
import Foundation
import NotchIslandCore
import Observation

@MainActor
@Observable
final class QuickNotesController {
    private static let draftDefaultsKey = "NotchIsland.quickNoteDraft"

    var draftText: String {
        didSet {
            UserDefaults.standard.set(draftText, forKey: Self.draftDefaultsKey)
        }
    }

    private(set) var recentNotes: [QuickNoteItem] = []
    private(set) var isLoading: Bool = false
    private(set) var isSaving: Bool = false
    private(set) var hasSyncedOnce: Bool = false
    private(set) var statusMessage: String?
    private(set) var errorMessage: String?

    private var statusClearTask: Task<Void, Never>?

    init() {
        self.draftText = UserDefaults.standard.string(forKey: Self.draftDefaultsKey) ?? ""
    }

    func start() {
        let isNotesRunning = NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == "com.apple.Notes"
        }
        if isNotesRunning {
            Task { await refreshNotes() }
        }
    }

    func stop() {
        statusClearTask?.cancel()
    }

    func clearDraft() {
        draftText = ""
        errorMessage = nil
    }

    func refreshNotes() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let result = await AppleScriptRunner.run(Self.listRecentNotesScript, timeoutSeconds: 8)
        hasSyncedOnce = true

        switch result {
        case .success(let output):
            let parsed = QuickNotesParser.parseAppleNotesListOutput(output)
            recentNotes = parsed.enumerated().sorted { lhs, rhs in
                switch (lhs.element.modifiedAt, rhs.element.modifiedAt) {
                case let (lDate?, rDate?) where lDate != rDate:
                    return lDate > rDate
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    return lhs.offset < rhs.offset
                }
            }.map(\.element)
        case .failure(let message):
            errorMessage = message
        }
    }

    func saveDraftToAppleNotes() async {
        guard !isSaving else { return }
        guard let payload = QuickNotesParser.makeAppleNotesHTML(from: draftText) else {
            return
        }

        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let result = await AppleScriptRunner.run(
            Self.createNoteScript,
            arguments: [payload.htmlBody],
            timeoutSeconds: 8
        )

        switch result {
        case .success(let folderOutput):
            draftText = ""
            let folder = folderOutput.trimmingCharacters(in: .whitespacesAndNewlines)
            if folder.isEmpty {
                showTransientStatus("Salvo no Notas ✓")
            } else {
                showTransientStatus("Salvo em \(folder) ✓")
            }
            await refreshNotes()
        case .failure(let message):
            errorMessage = message
        }
    }

    func appendDraft(to note: QuickNoteItem) async {
        guard !isSaving else { return }
        guard let appendHTML = QuickNotesParser.makeAppendHTML(from: draftText) else {
            return
        }

        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        let result = await AppleScriptRunner.run(
            Self.appendNoteScript,
            arguments: [note.id, appendHTML],
            timeoutSeconds: 8
        )

        switch result {
        case .success:
            draftText = ""
            showTransientStatus("Adicionado à nota ✓")
            await refreshNotes()
        case .failure(let message):
            errorMessage = message
        }
    }

    func openInAppleNotes(_ note: QuickNoteItem) {
        Task { [weak self] in
            let result = await AppleScriptRunner.run(
                Self.openNoteScript,
                arguments: [note.id],
                timeoutSeconds: 5
            )
            if case .failure(let message) = result {
                await MainActor.run {
                    self?.errorMessage = message
                }
            }
        }
    }

    func openNotesApp() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Notes") else {
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }

    func copyToClipboard(_ note: QuickNoteItem) {
        let combined = note.bodyPreview.isEmpty
            ? note.title
            : "\(note.title)\n\(note.bodyPreview)"
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(combined, forType: .string)
        showTransientStatus("Copiado ✓")
    }

    private func showTransientStatus(_ message: String) {
        statusClearTask?.cancel()
        statusMessage = message
        statusClearTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(2500))
            guard let self, !Task.isCancelled else { return }
            self.statusMessage = nil
        }
    }

    private static let listRecentNotesScript = """
    on padTwo(n)
        if n < 10 then return "0" & (n as text)
        return n as text
    end padTwo

    on formatDateNumeric(d)
        set y to year of d as text
        set m to my padTwo((month of d) as integer)
        set dy to my padTwo(day of d)
        set h to my padTwo(hours of d)
        set mi to my padTwo(minutes of d)
        return y & "-" & m & "-" & dy & " " & h & ":" & mi
    end formatDateNumeric

    set recSep to character id 30
    set fldSep to character id 31
    set maxCount to 12
    set maxPerFolder to 15
    set outputRecords to {}
    set seenIDs to {}

    tell application "Notes"
        set candidateFolders to {}

        -- 1. Prioritize "Notas Rápidas" / "Quick Notes" across all accounts
        repeat with a in accounts
            repeat with targetName in {"Notas Rápidas", "Quick Notes"}
                try
                    set end of candidateFolders to (folder (contents of targetName) of a)
                end try
            end repeat
        end repeat

        -- 2. Default folder of default account
        set acc to default account
        try
            set end of candidateFolders to (default folder of acc)
        end try

        -- 3. Remaining folders of default account (skip Deleted folders)
        try
            repeat with f in folders of acc
                set fCheckName to ""
                try
                    set fCheckName to name of f as text
                end try
                if fCheckName is not "Apagadas" and fCheckName is not "Recently Deleted" then
                    set end of candidateFolders to f
                end if
            end repeat
        end try

        repeat with f in candidateFolders
            if (count of outputRecords) >= maxCount then exit repeat
            set fName to ""
            try
                set fName to name of f as text
            end try
            if fName is "Apagadas" or fName is "Recently Deleted" then
                -- skip
            else
                set noteList to {}
                try
                    set noteList to notes of f
                end try

                set folderIndex to 0
                repeat with n in noteList
                    if (count of outputRecords) >= maxCount then exit repeat
                    if folderIndex >= maxPerFolder then exit repeat
                    set folderIndex to folderIndex + 1
                    try
                        set nID to id of n as text
                        if seenIDs does not contain nID then
                            set end of seenIDs to nID
                            set nName to ""
                            set nDate to ""
                            set nBody to ""
                            try
                                set nName to name of n as text
                            end try
                            try
                                set nDate to my formatDateNumeric(modification date of n)
                            end try
                            try
                                set nBody to plaintext of n as text
                            end try
                            if nBody is "" then
                                try
                                    set nBody to body of n as text
                                end try
                            end if
                            if (length of nBody) > 400 then
                                set nBody to text 1 thru 400 of nBody
                            end if
                            set rec to nID & fldSep & nName & fldSep & fName & fldSep & nDate & fldSep & nBody
                            set end of outputRecords to rec
                        end if
                    end try
                end repeat
            end if
        end repeat
    end tell

    set oldTIDs to AppleScript's text item delimiters
    set AppleScript's text item delimiters to recSep
    set resultText to outputRecords as text
    set AppleScript's text item delimiters to oldTIDs
    return resultText
    """

    private static let createNoteScript = """
    on run argv
        set noteBody to item 1 of argv
        set targetFolderName to ""
        tell application "Notes"
            set acc to default account
            set targetFolder to missing value

            -- 1. Look in default account for Notas Rápidas / Quick Notes
            repeat with candidate in {"Notas Rápidas", "Quick Notes"}
                try
                    set targetFolder to folder (contents of candidate) of acc
                    set targetFolderName to (contents of candidate) as text
                    exit repeat
                end try
            end repeat

            -- 2. Look across all accounts for Notas Rápidas / Quick Notes
            if targetFolder is missing value then
                repeat with a in accounts
                    repeat with candidate in {"Notas Rápidas", "Quick Notes"}
                        try
                            set targetFolder to folder (contents of candidate) of a
                            set targetFolderName to (contents of candidate) as text
                            exit repeat
                        end try
                    end repeat
                    if targetFolder is not missing value then exit repeat
                end repeat
            end if

            -- 3. Default folder of default account
            if targetFolder is missing value then
                try
                    set targetFolder to default folder of acc
                    set targetFolderName to name of targetFolder as text
                end try
            end if

            -- 4. Fallback to Notas / Notes
            if targetFolder is missing value then
                repeat with candidate in {"Notas", "Notes"}
                    try
                        set targetFolder to folder (contents of candidate) of acc
                        set targetFolderName to (contents of candidate) as text
                        exit repeat
                    end try
                end repeat
            end if

            if targetFolder is not missing value then
                make new note at targetFolder with properties {body:noteBody}
            else
                make new note with properties {body:noteBody}
            end if
        end tell
        return targetFolderName
    end run
    """

    private static let appendNoteScript = """
    on run argv
        set noteID to item 1 of argv
        set appendHTML to item 2 of argv
        tell application "Notes"
            set targetNote to note id noteID
            set currentBody to body of targetNote as text
            set body of targetNote to currentBody & appendHTML
        end tell
        return "ok"
    end run
    """

    private static let openNoteScript = """
    on run argv
        set noteID to item 1 of argv
        tell application "Notes"
            activate
            show note id noteID
        end tell
        return "ok"
    end run
    """
}
