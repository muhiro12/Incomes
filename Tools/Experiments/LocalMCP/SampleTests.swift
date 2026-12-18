import Foundation
import XCTest

final class SampleTests: XCTestCase {
    // Allow the runner's 45-second client deadline plus process startup and port checks.
    private static let clientWindow: Duration = .seconds(55)
    private static let attempts = 25
    private static let unauthorized = 401
    private static let retryDelay: Duration = .milliseconds(200)

    func testLocalSampleOnMac() async throws {
        let process = ProcessInfo.processInfo
        XCTAssertTrue(process.isiOSAppOnMac)
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.example.IncomesMCPSample")
        XCTAssertTrue(process.arguments.contains("--incomes-local-mcp-probe"))
        XCTAssertNotNil(process.environment["INCOMES_MCP_TOKEN"])
        let endpoint = try XCTUnwrap(URL(string: "http://127.0.0.1:18765/mcp"))
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 2
        for _ in 0..<Self.attempts {
            if let (_, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse,
               http.statusCode == Self.unauthorized {
                print("Incomes sample ready \(process.processIdentifier)")
                // The Mac runs both Codex clients while XCTest owns the iOS app's lifetime.
                try await Task.sleep(for: Self.clientWindow)
                return
            }
            try await Task.sleep(for: Self.retryDelay)
        }
        XCTFail("The sample did not reject the unauthenticated request.")
    }
}
