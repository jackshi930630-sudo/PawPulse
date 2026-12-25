import Foundation
import UIKit
import XCTest
@testable import PawPulse

final class BackgroundSettingsTests: XCTestCase {
    @MainActor
    func testDefaultsAndPersistence() {
        let context = makeTempContext()
        defer { context.cleanup() }

        let placeholder = makeTestImage(color: .systemTeal)
        let settings = BackgroundSettings(
            defaults: context.defaults,
            customImageURL: context.customImageURL,
            bundledImageProvider: { placeholder }
        )

        XCTAssertTrue(settings.isEnabled)
        XCTAssertEqual(settings.source, .bundledDefault)
        XCTAssertEqual(settings.blurRadius, BackgroundSettings.defaultBlurRadius, accuracy: 0.001)
        XCTAssertEqual(settings.dimAmount, BackgroundSettings.defaultDimAmount, accuracy: 0.001)
        XCTAssertNotNil(settings.currentImage)

        settings.blurRadius = 22.0
        settings.dimAmount = 0.5
        settings.usePlainBackground()

        let reloaded = BackgroundSettings(
            defaults: context.defaults,
            customImageURL: context.customImageURL,
            bundledImageProvider: { placeholder }
        )
        XCTAssertFalse(reloaded.isEnabled)
        XCTAssertEqual(reloaded.source, .none)
        XCTAssertEqual(reloaded.blurRadius, 22.0, accuracy: 0.001)
        XCTAssertEqual(reloaded.dimAmount, 0.5, accuracy: 0.001)
        XCTAssertNil(reloaded.currentImage)
    }

    @MainActor
    func testBlurAndDimClamping() {
        let context = makeTempContext()
        defer { context.cleanup() }

        let settings = BackgroundSettings(
            defaults: context.defaults,
            customImageURL: context.customImageURL,
            bundledImageProvider: { nil }
        )

        settings.blurRadius = -10
        XCTAssertEqual(settings.blurRadius, 0.0, accuracy: 0.001)
        settings.blurRadius = 999
        XCTAssertEqual(settings.blurRadius, 30.0, accuracy: 0.001)
        settings.blurRadius = .nan
        XCTAssertEqual(settings.blurRadius, BackgroundSettings.defaultBlurRadius, accuracy: 0.001)

        settings.dimAmount = -0.5
        XCTAssertEqual(settings.dimAmount, 0.0, accuracy: 0.001)
        settings.dimAmount = 1.5
        XCTAssertEqual(settings.dimAmount, 0.7, accuracy: 0.001)
        settings.dimAmount = .infinity
        XCTAssertEqual(settings.dimAmount, BackgroundSettings.defaultDimAmount, accuracy: 0.001)
    }

    @MainActor
    func testCustomImageSaveAndResetToDefault() async throws {
        let context = makeTempContext()
        defer { context.cleanup() }

        let placeholder = makeTestImage(color: .systemOrange)
        let largeImage = makeTestImage(color: .systemBlue, size: CGSize(width: 2400, height: 1200))
        let customData = try XCTUnwrap(largeImage.jpegData(compressionQuality: 0.9))

        let settings = BackgroundSettings(
            defaults: context.defaults,
            customImageURL: context.customImageURL,
            bundledImageProvider: { placeholder }
        )

        await settings.setCustomImage(customData)
        XCTAssertEqual(settings.source, .custom)
        XCTAssertTrue(settings.isEnabled)
        XCTAssertNil(settings.lastError)
        XCTAssertTrue(FileManager.default.fileExists(atPath: context.customImageURL.path))

        let savedImage = try XCTUnwrap(settings.currentImage)
        XCTAssertLessThanOrEqual(
            max(savedImage.size.width, savedImage.size.height),
            BackgroundSettings.maxImageDimension + 1
        )

        settings.resetToDefault()
        XCTAssertEqual(settings.source, .bundledDefault)
        XCTAssertTrue(settings.isEnabled)
        XCTAssertFalse(FileManager.default.fileExists(atPath: context.customImageURL.path))
        XCTAssertNotNil(settings.currentImage)
    }

    private struct TempTestContext {
        let suiteName: String
        let defaults: UserDefaults
        let tempDirectory: URL
        let customImageURL: URL

        func cleanup() {
            defaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDirectory)
        }
    }

    @MainActor
    private func makeTempContext() -> TempTestContext {
        let suiteName = "com.pawpulse.tests.background.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PawPulseBackgroundTests-\(UUID().uuidString)", isDirectory: true)
        let customImageURL = tempDirectory.appendingPathComponent(BackgroundSettings.customFilename)
        return TempTestContext(
            suiteName: suiteName,
            defaults: defaults,
            tempDirectory: tempDirectory,
            customImageURL: customImageURL
        )
    }

    private func makeTestImage(color: UIColor, size: CGSize = CGSize(width: 100, height: 100)) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }
}
