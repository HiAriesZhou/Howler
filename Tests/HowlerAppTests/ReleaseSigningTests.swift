import Foundation
import XCTest

final class ReleaseSigningTests: XCTestCase {
    /// Execute the actual workflow's import preflight with no credentials. Its early
    /// exit must protect tagged releases while allowing ordinary ad-hoc builds.
    func testMissingCertificateRejectsTagsButAllowsOrdinaryBuilds() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let workflow = try String(contentsOf: root.appendingPathComponent(".github/workflows/release.yml"))
        let step = try XCTUnwrap(workflow.components(separatedBy: "      - name: Import signing certificate").last)
            .components(separatedBy: "      - name: Build app bundle")[0]
        let body = try XCTUnwrap(step.components(separatedBy: "        run: |\n").last)
            .components(separatedBy: "\n").map { String($0.dropFirst(10)) }.joined(separator: "\n")
        func run(_ ref: String) throws -> Int32 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-e", "-u", "-o", "pipefail", "-c", body]
            process.environment = ["PATH": "/usr/bin:/bin", "GITHUB_REF": ref, "CERT_P12_BASE64": ""]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        }
        XCTAssertEqual(try run("refs/heads/fixture"), 0)
        XCTAssertNotEqual(try run("refs/tags/v0.1.99"), 0)
    }

    func testMissingNotarizationCredentialsRejectsSignedRelease() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let workflow = try String(contentsOf: root.appendingPathComponent(".github/workflows/release.yml"))
        for (start, end) in [
            ("      - name: Notarize app", "      - name: Build disk image"),
            ("      - name: Notarize disk image", "      - name: Inspect bundle"),
        ] {
            let step = try XCTUnwrap(workflow.components(separatedBy: start).last)
                .components(separatedBy: end)[0]
            let body = try XCTUnwrap(step.components(separatedBy: "        run: |\n").last)
                .components(separatedBy: "\n").map { String($0.dropFirst(10)) }.joined(separator: "\n")
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-e", "-u", "-o", "pipefail", "-c", body]
            process.environment = [
                "PATH": "/usr/bin:/bin",
                "NOTARY_KEY_P8_BASE64": "",
                "NOTARY_KEY_ID": "",
                "NOTARY_ISSUER_ID": "",
            ]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try process.run()
            process.waitUntilExit()
            XCTAssertNotEqual(process.terminationStatus, 0, start)
        }
    }
}
