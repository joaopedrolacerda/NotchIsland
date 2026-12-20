import Foundation

enum AppleScriptRunner {
    enum ScriptResult: Sendable {
        case success(String)
        case failure(String)
    }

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
}
