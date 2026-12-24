import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import VisionKit

@Observable
final class ImageTextScanner {
    #if os(macOS)
    typealias ReceiptImage = NSImage
    #else
    typealias ReceiptImage = UIImage
    #endif

    var recognizedText = String()
    var isScanning = false

    func scan(_ image: ReceiptImage) async throws {
        isScanning = true
        defer {
            isScanning = false
        }

        let analyzer: ImageAnalyzer = .init()
        let configuration: ImageAnalyzer.Configuration = .init([.text])
        #if os(macOS)
        let analysis = try await analyzer.analyze(image, orientation: .up, configuration: configuration)
        #else
        let analysis = try await analyzer.analyze(image, configuration: configuration)
        #endif
        recognizedText = analysis.transcript
    }
}
