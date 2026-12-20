import Foundation

enum AppleScriptRunner {
    enum ScriptResult: Sendable {
        case success(String)
        case failure(String)
    }

    #if APP_STORE
    private static let scriptQueue = DispatchQueue(
        label: "com.joao.NotchIsland.applescript",
        qos: .utility
    )

    static func run(
        _ script: String,
        arguments: [String] = [],
        timeoutSeconds: Int = 5
    ) async -> ScriptResult {
        await withCheckedContinuation { continuation in
            let preparedSource = inlineArgumentsIfNeeded(script: script, arguments: arguments)
            scriptQueue.async {
                var errorDict: NSDictionary?
                guard let appleScript = NSAppleScript(source: preparedSource) else {
                    continuation.resume(returning: .failure("Script AppleScript inválido."))
                    return
                }

                let descriptor = appleScript.executeAndReturnError(&errorDict)
                if let errorDict {
                    let errorNumber = errorDict[NSAppleScript.errorNumber] as? Int ?? 0
                    if errorNumber == -1743 {
                        continuation.resume(
                            returning: .failure("Permita o controle em Ajustes > Privacidade > Automação.")
                        )
                    } else {
                        let message = (errorDict[NSAppleScript.errorMessage] as? String)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Erro ao executar AppleScript."
                        continuation.resume(returning: .failure(message))
                    }
                    return
                }

                continuation.resume(returning: .success(descriptor.stringValue ?? ""))
            }
        }
    }

    private static func inlineArgumentsIfNeeded(script: String, arguments: [String]) -> String {
        guard !arguments.isEmpty else { return script }
        let escapedItems = arguments.map { item -> String in
            let escaped = item
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
                .replacingOccurrences(of: "\r\n", with: "\\n")
                .replacingOccurrences(of: "\n", with: "\\n")
                .replacingOccurrences(of: "\r", with: "\\n")
            return "\"\(escaped)\""
        }
        let argvDeclaration = "set argv to {\(escapedItems.joined(separator: ", "))}\n"
        var body = script
        if let startRange = body.range(of: "on run argv") {
            body.removeSubrange(startRange)
        }
        if let endRange = body.range(of: "end run", options: .backwards) {
            body.removeSubrange(endRange)
        }
        return argvDeclaration + body
    }
    #else
    static func run(
        _ script: String,
        arguments: [String] = [],
        timeoutSeconds: Int = 5
    ) async -> ScriptResult {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = arguments.isEmpty ? ["-e", script] : ["-e", script, "--"] + arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            final class ResumeOnce: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                private let continuation: CheckedContinuation<ScriptResult, Never>

                init(continuation: CheckedContinuation<ScriptResult, Never>) {
                    self.continuation = continuation
                }

                func resume(with result: ScriptResult) {
                    lock.lock()
                    guard !resumed else {
                        lock.unlock()
                        return
                    }
                    resumed = true
                    lock.unlock()
                    continuation.resume(returning: result)
                }
            }

            let once = ResumeOnce(continuation: continuation)

            process.terminationHandler = { finishedProcess in
                let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

                if finishedProcess.terminationStatus == 0 {
                    let output = String(data: outData, encoding: .utf8) ?? ""
                    once.resume(with: .success(output))
                    return
                }

                let errText = String(data: errData, encoding: .utf8) ?? ""
                if errText.contains("-1743") {
                    once.resume(with: .failure("Permita o controle do Notas em Ajustes > Privacidade > Automação."))
                } else {
                    let firstLine = errText
                        .components(separatedBy: .newlines)
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .first { !$0.isEmpty } ?? ""
                    if firstLine.isEmpty {
                        once.resume(with: .failure("Erro ao comunicar com o app Notas."))
                    } else {
                        let clipped = firstLine.count > 90
                            ? "\(firstLine.prefix(89))…"
                            : firstLine
                        once.resume(with: .failure("Notas: \(clipped)"))
                    }
                }
            }

            do {
                try process.run()
            } catch {
                once.resume(with: .failure("Não foi possível executar osascript."))
                return
            }

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .seconds(timeoutSeconds)) {
                if process.isRunning {
                    process.terminate()
                }
                once.resume(with: .failure("Tempo esgotado ao consultar o app Notas."))
            }
        }
    }
    #endif
}
