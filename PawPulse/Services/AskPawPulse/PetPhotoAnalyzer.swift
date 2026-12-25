import Foundation
import UIKit

#if canImport(FirebaseCore)
import FirebaseCore
#endif

#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
#endif

#if canImport(FirebaseAILogic)
import FirebaseAILogic
#endif

// MARK: - Protocol & Result Types

struct PetPhotoAnalysis: Equatable, Sendable {
    let answerMarkdown: String
    let modelName: String
    let createdAt: Date

    init(answerMarkdown: String, modelName: String, createdAt: Date = Date()) {
        self.answerMarkdown = answerMarkdown
        self.modelName = modelName
        self.createdAt = createdAt
    }
}

protocol PetPhotoAnalyzing {
    func analyze(
        image: UIImage,
        question: String,
        context: DogHealthContext?
    ) async throws -> PetPhotoAnalysis
}

enum PetPhotoAnalyzerError: LocalizedError, Equatable {
    case notConfigured(message: String)
    case offline
    case blocked(reason: String)
    case quotaExceeded
    case imageTooLarge
    case invalidImage
    case generic(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured(let message):
            return message
        case .offline:
            return "You appear to be offline. Check your internet connection and try again."
        case .blocked(let reason):
            return reason.isEmpty
                ? "This photo or question couldn't be answered under safety guidelines. Try a different angle or rephrase your question."
                : reason
        case .quotaExceeded:
            return "Ask PawPulse has hit its temporary request limit. Please wait a minute and try again."
        case .imageTooLarge:
            return "This photo is too large to analyze. Try cropping it or choosing a smaller image."
        case .invalidImage:
            return "Couldn't read that photo. Please try taking or picking a different image."
        case .generic(let message):
            return message.isEmpty
                ? "Something went wrong while analyzing your photo. Please try again."
                : message
        }
    }
}

// MARK: - Dog Health Context Builder

struct DogHealthContext: Equatable, Sendable {
    let dogName: String
    let summaryText: String

    /// Builds a compact, privacy-conscious profile summary attached only when the user opts in.
    static func build(
        from dog: Dog,
        weightUnit: WeightUnit,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> DogHealthContext {
        let trimmedName = dog.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = trimmedName.isEmpty ? "Dog" : trimmedName
        var lines: [String] = []

        // Identity line
        var identityParts: [String] = ["Name: \(displayName)"]
        let breed = dog.breed.trimmingCharacters(in: .whitespacesAndNewlines)
        if !breed.isEmpty {
            identityParts.append("Breed: \(breed)")
        }
        identityParts.append("Age: \(ageDescription(from: dog.birthDate, to: referenceDate, calendar: calendar))")
        let neuterLabel = dog.isSpayedOrNeutered
            ? (dog.sex == .female ? "spayed" : (dog.sex == .male ? "neutered" : "spayed/neutered"))
            : "intact"
        identityParts.append("Sex: \(dog.sex.rawValue) (\(neuterLabel))")
        lines.append(identityParts.joined(separator: " | "))

        // Weight & target range
        let sortedWeights = dog.sortedWeightEntries
        if let latest = sortedWeights.last {
            let weightText = weightUnit.formatted(latest.weightKg)
            let dateText = latest.date.formatted(date: .abbreviated, time: .omitted)
            var weightLine = "Weight: \(weightText) (\(dateText))"
            if let rawMin = dog.targetMinWeightKg, let rawMax = dog.targetMaxWeightKg {
                let low = min(rawMin, rawMax)
                let high = max(rawMin, rawMax)
                let lowText = String(format: "%.1f", weightUnit.convertFromKg(low))
                let highText = String(format: "%.1f", weightUnit.convertFromKg(high))
                weightLine += " | Target: \(lowText)–\(highText) \(weightUnit.rawValue)"
            }
            lines.append(weightLine)
        } else if let rawMin = dog.targetMinWeightKg, let rawMax = dog.targetMaxWeightKg {
            let low = min(rawMin, rawMax)
            let high = max(rawMin, rawMax)
            let lowText = String(format: "%.1f", weightUnit.convertFromKg(low))
            let highText = String(format: "%.1f", weightUnit.convertFromKg(high))
            lines.append("Target weight: \(lowText)–\(highText) \(weightUnit.rawValue)")
        }

        // Allergies
        let allergies = (dog.allergies ?? []).sorted {
            $0.allergen.localizedCaseInsensitiveCompare($1.allergen) == .orderedAscending
        }
        if !allergies.isEmpty {
            let items = allergies.map { "\($0.allergen) (\($0.severity.rawValue), \($0.category.rawValue))" }
            lines.append("Allergies: \(items.joined(separator: "; "))")
        }

        // Active medications
        let activeMeds = dog.activeMedications
        if !activeMeds.isEmpty {
            let items = activeMeds.map { med in
                let dose = med.dosage.trimmingCharacters(in: .whitespacesAndNewlines)
                if dose.isEmpty {
                    return "\(med.name) (\(med.frequency.rawValue))"
                }
                return "\(med.name) \(dose) (\(med.frequency.rawValue))"
            }
            lines.append("Active meds: \(items.joined(separator: "; "))")
        }

        // Active symptoms + symptoms from the last 14 days
        let fourteenDaysAgo = calendar.date(byAdding: .day, value: -14, to: referenceDate) ?? referenceDate
        let relevantSymptoms = (dog.symptoms ?? [])
            .filter { !$0.isResolved || ($0.date >= fourteenDaysAgo && $0.date <= referenceDate) }
            .sorted { $0.date > $1.date }
        if !relevantSymptoms.isEmpty {
            let items = relevantSymptoms.prefix(8).map { entry in
                let state = entry.isResolved ? "resolved" : "active"
                let dateText = entry.date.formatted(date: .abbreviated, time: .omitted)
                return "\(entry.symptomName) (\(entry.severity.rawValue), \(state), \(dateText))"
            }
            lines.append("Symptoms (active / last 14d): \(items.joined(separator: "; "))")
        }

        // Recent vet diagnoses (last 2 with a recorded diagnosis)
        let recentDiagnoses = dog.sortedVetVisits
            .filter { !$0.diagnosis.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .prefix(2)
        if !recentDiagnoses.isEmpty {
            let items = recentDiagnoses.map { visit in
                let dateText = visit.date.formatted(date: .abbreviated, time: .omitted)
                let diagnosis = visit.diagnosis.trimmingCharacters(in: .whitespacesAndNewlines)
                return "\(dateText) (\(visit.visitType.rawValue)): \(diagnosis)"
            }
            lines.append("Recent vet diagnoses: \(items.joined(separator: "; "))")
        }

        return DogHealthContext(dogName: displayName, summaryText: lines.joined(separator: "\n"))
    }

    private static func ageDescription(from birthDate: Date, to referenceDate: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month], from: birthDate, to: referenceDate)
        let years = max(0, components.year ?? 0)
        let months = max(0, components.month ?? 0)

        if years == 0 {
            return months == 1 ? "1 month" : "\(months) months"
        } else if months == 0 {
            return years == 1 ? "1 yr" : "\(years) yrs"
        } else {
            return "\(years) yr \(months) mo"
        }
    }
}

// MARK: - Prompts & Model Defaults

enum AskPawPulsePrompts {
    /// Current fast multimodal Gemini Flash model on Firebase AI Logic (no billing required as of Dec 2026).
    static let recommendedModelName = "gemini-3.8-flash"

    static let quickPrompts: [String] = [
        "Is this worth a vet visit?",
        "Is this safe for my dog to eat?",
        "Does this food contain my dog's allergens?",
        "What could this be?"
    ]

    static let disclaimerText = "Not a diagnosis — if you're worried, call your vet."

    static let systemInstruction = """
    You are Ask PawPulse, a careful veterinary-information assistant for dog owners.

    Guidelines:
    - Start by briefly describing what is clearly visible in the photo.
    - Directly answer the owner's question in plain, calm language.
    - If a dog health profile is attached, use it carefully (for example, explicitly flag foods, treats, or ingredients that match logged allergies, and note relevant active medications, symptoms, or recent diagnoses).
    - Suggest sensible, practical next steps.
    - Clearly state when signs warrant contacting a veterinarian or seeking urgent/emergency veterinary care.
    - Never provide a definitive diagnosis or prescribe medication or dosing.
    - If the photo is blurry, dark, ambiguous, or missing key labels, admit uncertainty and ask for a clearer photo.
    - Keep answers concise and formatted in clean Markdown with short headings or bullet points.
    - End with a brief reminder that this is informational, not a veterinary diagnosis.
    """

    static func buildUserPrompt(question: String, context: DogHealthContext?) -> String {
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let context, !context.summaryText.isEmpty else {
            return "Question: \(trimmedQuestion)"
        }
        return """
        Question: \(trimmedQuestion)

        Attached dog health profile:
        \(context.summaryText)
        """
    }
}

// MARK: - Image Preparation

enum AskPawPulseImagePreparer {
    static let maxLongSide: CGFloat = 1024
    static let jpegQuality: CGFloat = 0.75
    static let fallbackJPEGQuality: CGFloat = 0.55
    static let maxInputPixelDimension: CGFloat = 16_000
    static let maxEncodedBytes: Int = 4 * 1024 * 1024

    static func downscaledSize(for size: CGSize, maxLongSide: CGFloat = maxLongSide) -> CGSize {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0, maxLongSide > 0 else {
            return .zero
        }
        let longSide = max(size.width, size.height)
        if longSide <= maxLongSide {
            return CGSize(width: size.width.rounded(), height: size.height.rounded())
        }
        let scale = maxLongSide / longSide
        return CGSize(
            width: max(1, (size.width * scale).rounded()),
            height: max(1, (size.height * scale).rounded())
        )
    }

    static func prepareJPEGData(
        from image: UIImage,
        maxLongSide: CGFloat = maxLongSide,
        jpegQuality: CGFloat = jpegQuality
    ) throws -> Data {
        if let cgImage = image.cgImage {
            let maxPixel = CGFloat(max(cgImage.width, cgImage.height))
            if maxPixel > maxInputPixelDimension {
                throw PetPhotoAnalyzerError.imageTooLarge
            }
        }

        let targetSize = downscaledSize(for: image.size, maxLongSide: maxLongSide)
        guard targetSize.width > 0, targetSize.height > 0 else {
            throw PetPhotoAnalyzerError.invalidImage
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        // UIImage.draw(in:) applies imageOrientation automatically so EXIF rotation is normalized.
        let rendered = renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: targetSize))
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        guard let primaryData = rendered.jpegData(compressionQuality: jpegQuality) else {
            throw PetPhotoAnalyzerError.invalidImage
        }
        if primaryData.count <= maxEncodedBytes {
            return primaryData
        }
        if let compressed = rendered.jpegData(compressionQuality: fallbackJPEGQuality),
           compressed.count <= maxEncodedBytes {
            return compressed
        }
        throw PetPhotoAnalyzerError.imageTooLarge
    }
}

// MARK: - Firebase Configuration & App Check

#if canImport(FirebaseAppCheck) && canImport(FirebaseCore)
final class PawPulseAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        #if DEBUG || targetEnvironment(simulator)
        return AppCheckDebugProvider(app: app)
        #else
        return AppAttestProvider(app: app)
        #endif
    }
}
#endif

enum AskPawPulseFirebaseConfigurator {
    static let googleServicePlistName = "GoogleService-Info"

    static func hasConfiguration(in bundle: Bundle = .main) -> Bool {
        bundle.url(forResource: googleServicePlistName, withExtension: "plist") != nil
    }

    /// Safely configures App Check and Firebase ONLY when the SDK is linked and `GoogleService-Info.plist` exists.
    static func configureIfAvailable(in bundle: Bundle = .main) {
        guard hasConfiguration(in: bundle) else { return }
        #if canImport(FirebaseCore)
        guard FirebaseApp.app() == nil else { return }
        #if canImport(FirebaseAppCheck)
        AppCheck.setAppCheckProviderFactory(PawPulseAppCheckProviderFactory())
        #endif
        FirebaseApp.configure()
        #endif
    }
}

// MARK: - Analyzers & Factory

struct UnconfiguredPhotoAnalyzer: PetPhotoAnalyzing {
    func analyze(
        image: UIImage,
        question: String,
        context: DogHealthContext?
    ) async throws -> PetPhotoAnalysis {
        throw PetPhotoAnalyzerError.notConfigured(
            message: "Ask PawPulse isn't set up yet. Add GoogleService-Info.plist from your Firebase project (with AI Logic enabled) and rebuild in Xcode. See docs/ASK_PAWPULSE_SETUP.md."
        )
    }
}

// Firebase 12.5.0 renamed the Swift module `FirebaseAI` -> `FirebaseAILogic`,
// and Firebase 13.0.0 removed the old `FirebaseAI` product.
#if canImport(FirebaseAILogic)
struct FirebaseGeminiPhotoAnalyzer: PetPhotoAnalyzing {
    let modelName: String

    init(modelName: String = AskPawPulsePrompts.recommendedModelName) {
        self.modelName = modelName
    }

    func analyze(
        image: UIImage,
        question: String,
        context: DogHealthContext?
    ) async throws -> PetPhotoAnalysis {
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuestion.isEmpty else {
            throw PetPhotoAnalyzerError.generic("Please enter a question about the photo.")
        }

        #if canImport(FirebaseCore)
        guard FirebaseApp.app() != nil else {
            throw PetPhotoAnalyzerError.notConfigured(
                message: "Firebase isn't configured yet. Add GoogleService-Info.plist to the PawPulse target and relaunch."
            )
        }
        #endif

        let jpegData = try AskPawPulseImagePreparer.prepareJPEGData(from: image)
        let userPrompt = AskPawPulsePrompts.buildUserPrompt(question: trimmedQuestion, context: context)

        let ai = FirebaseAI.firebaseAI(backend: .googleAI())
        let model = ai.generativeModel(
            modelName: modelName,
            systemInstruction: ModelContent(role: "system", parts: AskPawPulsePrompts.systemInstruction)
        )

        do {
            let imagePart = InlineDataPart(data: jpegData, mimeType: "image/jpeg")
            let response = try await model.generateContent(imagePart, userPrompt)
            let answer = response.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !answer.isEmpty else {
                throw PetPhotoAnalyzerError.blocked(
                    reason: "No answer was returned for this photo. Try a clearer photo or rephrase your question."
                )
            }
            return PetPhotoAnalysis(
                answerMarkdown: answer,
                modelName: modelName,
                createdAt: Date()
            )
        } catch let analyzerError as PetPhotoAnalyzerError {
            throw analyzerError
        } catch let genError as GenerateContentError {
            throw mapGenerateContentError(genError)
        } catch let urlError as URLError {
            throw mapURLError(urlError)
        } catch {
            throw mapGenericError(error)
        }
    }

    private func mapGenerateContentError(_ error: GenerateContentError) -> PetPhotoAnalyzerError {
        switch error {
        case .promptBlocked:
            return .blocked(reason: "This photo or question was blocked by safety filters. Try another photo or rephrase.")
        case .responseStoppedEarly:
            return .blocked(reason: "The response stopped early due to safety or length limits. Try a clearer photo or shorter question.")
        case .promptImageContentError:
            return .invalidImage
        case .internalError(let underlying):
            if let urlError = underlying as? URLError {
                return mapURLError(urlError)
            }
            return mapGenericError(underlying)
        default:
            return mapGenericError(error)
        }
    }

    private func mapURLError(_ error: URLError) -> PetPhotoAnalyzerError {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return .offline
        case .timedOut:
            return .generic("The request timed out. Please try again with a stronger connection.")
        default:
            return .generic(error.localizedDescription)
        }
    }

    private func mapGenericError(_ error: Error) -> PetPhotoAnalyzerError {
        let lower = error.localizedDescription.lowercased()
        if lower.contains("429") || lower.contains("quota") || lower.contains("rate limit") || lower.contains("resource exhausted") {
            return .quotaExceeded
        }
        if lower.contains("413") || lower.contains("too large") {
            return .imageTooLarge
        }
        if lower.contains("offline") || lower.contains("internet") || lower.contains("network connection") {
            return .offline
        }
        if lower.contains("safety") || lower.contains("blocked") {
            return .blocked(reason: "This request couldn't be completed under safety guidelines.")
        }
        return .generic(error.localizedDescription)
    }
}
#endif

enum PetPhotoAnalyzerFactory {
    static var isFirebaseSDKLinked: Bool {
        #if canImport(FirebaseAILogic)
        return true
        #else
        return false
        #endif
    }

    static func isConfigured(in bundle: Bundle = .main) -> Bool {
        isFirebaseSDKLinked && AskPawPulseFirebaseConfigurator.hasConfiguration(in: bundle)
    }

    static func makeDefault(in bundle: Bundle = .main) -> any PetPhotoAnalyzing {
        #if canImport(FirebaseAILogic)
        if AskPawPulseFirebaseConfigurator.hasConfiguration(in: bundle) {
            return FirebaseGeminiPhotoAnalyzer()
        }
        #endif
        return UnconfiguredPhotoAnalyzer()
    }
}
