import Foundation
import Observation
import UIKit

enum BackgroundSource: String, CaseIterable, Identifiable {
    case bundledDefault = "default"
    case custom = "custom"
    case none = "none"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bundledDefault: return "Default Photo"
        case .custom: return "Custom Photo"
        case .none: return "Plain"
        }
    }
}

@MainActor
@Observable
final class BackgroundSettings {
    static let defaultIsEnabled = true
    static let defaultBlurRadius: Double = 14.0
    static let blurRange: ClosedRange<Double> = 0.0...30.0
    static let defaultDimAmount: Double = 0.35
    static let dimRange: ClosedRange<Double> = 0.0...0.7
    static let maxImageDimension: CGFloat = 1600
    static let bundledAssetName = "DefaultBackground"
    static let customFilename = "custom_background.jpg"

    private enum Keys {
        static let isEnabled = "pawpulse.background.isEnabled"
        static let blurRadius = "pawpulse.background.blurRadius"
        static let dimAmount = "pawpulse.background.dimAmount"
        static let source = "pawpulse.background.source"
    }

    @ObservationIgnored
    private let defaults: UserDefaults

    @ObservationIgnored
    private let customFileURL: URL

    @ObservationIgnored
    private let bundledImageProvider: () -> UIImage?

    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Keys.isEnabled)
            reloadImage()
        }
    }

    var blurRadius: Double {
        didSet {
            let clamped = Self.clampBlur(blurRadius)
            if clamped != blurRadius {
                blurRadius = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.blurRadius)
        }
    }

    var dimAmount: Double {
        didSet {
            let clamped = Self.clampDim(dimAmount)
            if clamped != dimAmount {
                dimAmount = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.dimAmount)
        }
    }

    var source: BackgroundSource {
        didSet {
            defaults.set(source.rawValue, forKey: Keys.source)
            reloadImage()
        }
    }

    var isSavingCustomImage: Bool = false
    var lastError: String?
    private(set) var currentImage: UIImage?

    init(
        defaults: UserDefaults = .standard,
        customImageURL: URL? = nil,
        bundledImageProvider: (() -> UIImage?)? = nil
    ) {
        self.defaults = defaults
        self.customFileURL = customImageURL ?? Self.defaultCustomImageURL()
        self.bundledImageProvider = bundledImageProvider ?? { UIImage(named: Self.bundledAssetName) }

        if let storedEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool {
            self.isEnabled = storedEnabled
        } else {
            self.isEnabled = Self.defaultIsEnabled
        }

        if let storedBlur = defaults.object(forKey: Keys.blurRadius) as? Double {
            self.blurRadius = Self.clampBlur(storedBlur)
        } else {
            self.blurRadius = Self.defaultBlurRadius
        }

        if let storedDim = defaults.object(forKey: Keys.dimAmount) as? Double {
            self.dimAmount = Self.clampDim(storedDim)
        } else {
            self.dimAmount = Self.defaultDimAmount
        }

        if let rawSource = defaults.string(forKey: Keys.source),
           let parsedSource = BackgroundSource(rawValue: rawSource) {
            self.source = parsedSource
        } else {
            self.source = .bundledDefault
        }

        reloadImage()
    }

    func setCustomImage(_ data: Data) async {
        isSavingCustomImage = true
        lastError = nil
        defer { isSavingCustomImage = false }

        let maxLongSide = Self.maxImageDimension
        let encoded = await Task.detached(priority: .userInitiated) {
            Self.resizeAndEncodeJPEG(data: data, maxLongSide: maxLongSide)
        }.value

        guard let encoded else {
            lastError = "Couldn't read that photo. Please choose a different image."
            return
        }

        do {
            let directory = customFileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try encoded.write(to: customFileURL, options: .atomic)
            source = .custom
            isEnabled = true
            reloadImage()
        } catch {
            lastError = "Couldn't save background photo: \(error.localizedDescription)"
        }
    }

    func resetToDefault() {
        lastError = nil
        try? FileManager.default.removeItem(at: customFileURL)
        source = .bundledDefault
        isEnabled = true
        reloadImage()
    }

    func usePlainBackground() {
        lastError = nil
        source = .none
        isEnabled = false
        reloadImage()
    }

    func reloadImage() {
        guard isEnabled else {
            currentImage = nil
            return
        }

        switch source {
        case .none:
            currentImage = nil
        case .bundledDefault:
            currentImage = bundledImageProvider()
        case .custom:
            if let data = try? Data(contentsOf: customFileURL),
               let image = UIImage(data: data) {
                currentImage = image
            } else {
                currentImage = bundledImageProvider()
            }
        }
    }

    static func clampBlur(_ value: Double) -> Double {
        guard value.isFinite else { return defaultBlurRadius }
        return min(blurRange.upperBound, max(blurRange.lowerBound, value))
    }

    static func clampDim(_ value: Double) -> Double {
        guard value.isFinite else { return defaultDimAmount }
        return min(dimRange.upperBound, max(dimRange.lowerBound, value))
    }

    private static func defaultCustomImageURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("PawPulse", isDirectory: true)
            .appendingPathComponent(customFilename)
    }

    nonisolated private static func resizeAndEncodeJPEG(
        data: Data,
        maxLongSide: CGFloat
    ) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return nil }

        let longSide = max(originalSize.width, originalSize.height)
        let scale = longSide > maxLongSide ? (maxLongSide / longSide) : 1.0
        let targetSize = CGSize(
            width: max(1, (originalSize.width * scale).rounded()),
            height: max(1, (originalSize.height * scale).rounded())
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return rendered.jpegData(compressionQuality: 0.82)
    }
}
