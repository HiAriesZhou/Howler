import XCTest

final class CaptureLinkBundleTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func generatedPlist() throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [root.appendingPathComponent("scripts/info-plist.sh").path]
        process.currentDirectoryURL = URL(fileURLWithPath: NSTemporaryDirectory())
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0,
                       String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
        return data
    }

    func testTheAppBundleRegistersTheCaptureLink() throws {
        let data = try generatedPlist()
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(plist["CFBundlePackageType"] as? String, "APPL")
        let name = try XCTUnwrap(plist["CFBundleName"] as? String)
        XCTAssertFalse(name.isEmpty)
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, name)
        XCTAssertEqual(plist["LSUIElement"] as? Bool, true)
        let types = try XCTUnwrap(plist["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertEqual(types.count, 1)
        XCTAssertEqual(types.first?["CFBundleURLName"] as? String, plist["CFBundleIdentifier"] as? String)
        XCTAssertEqual(types.first?["CFBundleURLSchemes"] as? [String], ["howler"])
    }
}
