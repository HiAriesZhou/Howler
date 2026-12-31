import Foundation
import XCTest

final class ReleaseSigningTests: XCTestCase {
    private struct WorkflowExtractionError: LocalizedError {
        let errorDescription: String?
    }

    private func extractRunBody(
        from workflow: String,
        after startMarker: String,
        before endMarker: String
    ) throws -> String {
        let afterStart = workflow.components(separatedBy: startMarker)
        guard afterStart.count == 2 else {
            throw WorkflowExtractionError(errorDescription: "Expected unique marker: \(startMarker)")
        }
        let beforeEnd = afterStart[1].components(separatedBy: endMarker)
        guard beforeEnd.count >= 2 else {
            throw WorkflowExtractionError(errorDescription: "Expected end marker: \(endMarker)")
        }
        let runSplit = beforeEnd[0].components(separatedBy: "        run: |\n")
        guard runSplit.count == 2 else {
            throw WorkflowExtractionError(errorDescription: "Expected unique run block for: \(startMarker)")
        }
        return runSplit[1]
            .components(separatedBy: "\n")
            .map { String($0.dropFirst(10)) }
            .joined(separator: "\n")
    }

    private func runBash(_ script: String, env: [String: String]) throws -> (status: Int32, stderr: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = ["-e", "-u", "-o", "pipefail", "-c", script]
        process.environment = env
        let errPipe = Pipe()
        process.standardOutput = Pipe()
        process.standardError = errPipe
        try process.run()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: errData, as: UTF8.self))
    }

    /// Execute the actual workflow's import preflight with no credentials. Its early
    /// exit must protect tagged releases while allowing ordinary ad-hoc builds.
    func testMissingCertificateRejectsTagsButAllowsOrdinaryBuilds() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let workflow = try String(contentsOf: root.appendingPathComponent(".github/workflows/release.yml"))
        let body = try extractRunBody(
            from: workflow,
            after: "      - name: Import signing certificate",
            before: "      - name: Build app bundle"
        )
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        let branch = try runBash(body, env: [
            "PATH": "/usr/bin:/bin",
            "RUNNER_TEMP": temp.path,
            "GITHUB_REF": "refs/heads/fixture",
            "CERT_P12_BASE64": "",
        ])
        XCTAssertEqual(branch.status, 0, branch.stderr)

        let tag = try runBash(body, env: [
            "PATH": "/usr/bin:/bin",
            "RUNNER_TEMP": temp.path,
            "GITHUB_REF": "refs/tags/v0.1.99",
            "CERT_P12_BASE64": "",
        ])
        XCTAssertNotEqual(tag.status, 0)
        XCTAssertTrue(tag.stderr.contains("tagged releases require a Developer ID signing certificate"), tag.stderr)
    }

    /// Execute each notarization step with any single missing credential and a real
    /// RUNNER_TEMP so the explicit credential guard—not an unbound variable—must fail.
    func testMissingNotarizationCredentialsRejectsSignedRelease() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let workflow = try String(contentsOf: root.appendingPathComponent(".github/workflows/release.yml"))
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        let baseEnv = [
            "PATH": "/usr/bin:/bin",
            "RUNNER_TEMP": temp.path,
            "NOTARY_KEY_P8_BASE64": "ZHVtbXk=",
            "NOTARY_KEY_ID": "KEYID123",
            "NOTARY_ISSUER_ID": "ISSUER123",
        ]
        for (start, end) in [
            ("      - name: Notarize app", "      - name: Build disk image"),
            ("      - name: Notarize disk image", "      - name: Inspect bundle"),
        ] {
            let body = try extractRunBody(from: workflow, after: start, before: end)
            for missingKey in ["NOTARY_KEY_P8_BASE64", "NOTARY_KEY_ID", "NOTARY_ISSUER_ID"] {
                var env = baseEnv
                env[missingKey] = ""
                let result = try runBash(body, env: env)
                XCTAssertNotEqual(result.status, 0, "\(start) missing \(missingKey)")
                XCTAssertTrue(
                    result.stderr.contains("signed release without notarization credentials"),
                    "\(start) missing \(missingKey): \(result.stderr)"
                )
            }
        }
    }
}
