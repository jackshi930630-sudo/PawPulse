import Foundation
import UIKit
import XCTest
@testable import PawPulse

private struct MockPhotoAnalyzer: PetPhotoAnalyzing {
    var result: Result<PetPhotoAnalysis, Error>
    let onAnalyze: ((UIImage, String, DogHealthContext?) -> Void)?

    init(
        result: Result<PetPhotoAnalysis, Error>,
        onAnalyze: ((UIImage, String, DogHealthContext?) -> Void)? = nil
    ) {
        self.result = result
        self.onAnalyze = onAnalyze
    }

    func analyze(
        image: UIImage,
        question: String,
        context: DogHealthContext?
    ) async throws -> PetPhotoAnalysis {
        onAnalyze?(image, question, context)
        return try result.get()
    }
}

final class AskPawPulseTests: XCTestCase {

    // MARK: - Helpers

    private func makeSolidImage(width: CGFloat, height: CGFloat, color: UIColor = .systemTeal) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.image { ctx in
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: CGSize(width: width, height: height)))
        }
    }

    // MARK: - DogHealthContext

    func testDogHealthContextIncludesAllergiesMedsSymptomsDiagnosesAndRespectsUnit() throws {
        let calendar = Calendar.current
        let now = Date()
        let birthDate = calendar.date(byAdding: .year, value: -3, to: now) ?? now
        let fiveDaysAgo = calendar.date(byAdding: .day, value: -5, to: now) ?? now
        let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) ?? now

        let dog = Dog(
            name: "Milo",
            breed: "Golden Retriever",
            sex: .male,
            isSpayedOrNeutered: true,
            birthDate: birthDate,
            targetMinWeightKg: 28.0,
            targetMaxWeightKg: 32.0
        )

        dog.weightEntries = [
            WeightEntry(date: now, weightKg: 30.0, dog: dog)
        ]
        dog.allergies = [
            Allergy(allergen: "Chicken", category: .food, severity: .moderate, dog: dog)
        ]
        dog.medications = [
            Medication(name: "Apoquel", dosage: "16 mg", frequency: .onceDaily, isActive: true, dog: dog),
            Medication(name: "Old Antibiotic", dosage: "250 mg", frequency: .twiceDaily, isActive: false, dog: dog)
        ]
        dog.symptoms = [
            SymptomEntry(date: fiveDaysAgo, symptomName: "Itchy ears", severity: .mild, isResolved: false, dog: dog),
            SymptomEntry(date: fiveDaysAgo, symptomName: "Sneezing", severity: .mild, isResolved: true, dog: dog),
            SymptomEntry(date: thirtyDaysAgo, symptomName: "Old resolved limp", severity: .moderate, isResolved: true, dog: dog)
        ]
        dog.vetVisits = [
            VetVisit(date: calendar.date(byAdding: .day, value: -10, to: now) ?? now, clinicName: "Clinic", visitType: .sickVisit, diagnosis: "Mild otitis", dog: dog),
            VetVisit(date: calendar.date(byAdding: .day, value: -60, to: now) ?? now, clinicName: "Clinic", visitType: .wellness, diagnosis: "Healthy exam", dog: dog),
            VetVisit(date: calendar.date(byAdding: .day, value: -180, to: now) ?? now, clinicName: "Clinic", visitType: .sickVisit, diagnosis: "Old diagnosis excluded", dog: dog)
        ]

        let lbsContext = DogHealthContext.build(from: dog, weightUnit: .lbs, referenceDate: now, calendar: calendar)
        XCTAssertTrue(lbsContext.summaryText.contains("Milo"))
        XCTAssertTrue(lbsContext.summaryText.contains("Golden Retriever"))
        XCTAssertTrue(lbsContext.summaryText.contains("neutered"))
        XCTAssertTrue(lbsContext.summaryText.contains("lbs"))
        XCTAssertTrue(lbsContext.summaryText.contains("Chicken (Moderate, Food)"))
        XCTAssertTrue(lbsContext.summaryText.contains("Apoquel 16 mg (Once Daily)"))
        XCTAssertFalse(lbsContext.summaryText.contains("Old Antibiotic"))
        XCTAssertTrue(lbsContext.summaryText.contains("Itchy ears"))
        XCTAssertTrue(lbsContext.summaryText.contains("Sneezing"))
        XCTAssertFalse(lbsContext.summaryText.contains("Old resolved limp"))
        XCTAssertTrue(lbsContext.summaryText.contains("Mild otitis"))
        XCTAssertTrue(lbsContext.summaryText.contains("Healthy exam"))
        XCTAssertFalse(lbsContext.summaryText.contains("Old diagnosis excluded"))

        let kgContext = DogHealthContext.build(from: dog, weightUnit: .kg, referenceDate: now, calendar: calendar)
        XCTAssertTrue(kgContext.summaryText.contains("30.0 kg"))
        XCTAssertFalse(kgContext.summaryText.contains("lbs"))
    }

    // MARK: - Image Preparation

    func testImageDownscaleBounds() {
        let landscape = AskPawPulseImagePreparer.downscaledSize(for: CGSize(width: 4000, height: 2000), maxLongSide: 1024)
        XCTAssertEqual(landscape.width, 1024, accuracy: 0.5)
        XCTAssertEqual(landscape.height, 512, accuracy: 0.5)

        let portrait = AskPawPulseImagePreparer.downscaledSize(for: CGSize(width: 1500, height: 3000), maxLongSide: 1024)
        XCTAssertEqual(portrait.width, 512, accuracy: 0.5)
        XCTAssertEqual(portrait.height, 1024, accuracy: 0.5)

        let small = AskPawPulseImagePreparer.downscaledSize(for: CGSize(width: 640, height: 480), maxLongSide: 1024)
        XCTAssertEqual(small.width, 640, accuracy: 0.5)
        XCTAssertEqual(small.height, 480, accuracy: 0.5)

        let empty = AskPawPulseImagePreparer.downscaledSize(for: .zero, maxLongSide: 1024)
        XCTAssertEqual(empty, .zero)
    }

    func testPrepareJPEGDataResizesAndEncodesValidJPEG() throws {
        let large = makeSolidImage(width: 2400, height: 1200)
        let data = try AskPawPulseImagePreparer.prepareJPEGData(from: large)
        XCTAssertFalse(data.isEmpty)
        XCTAssertLessThanOrEqual(data.count, AskPawPulseImagePreparer.maxEncodedBytes)

        let decoded = try XCTUnwrap(UIImage(data: data))
        let maxSide = max(decoded.size.width * decoded.scale, decoded.size.height * decoded.scale)
        XCTAssertLessThanOrEqual(maxSide, AskPawPulseImagePreparer.maxLongSide + 1)

        XCTAssertThrowsError(try AskPawPulseImagePreparer.prepareJPEGData(from: UIImage())) { error in
            XCTAssertEqual(error as? PetPhotoAnalyzerError, .invalidImage)
        }
    }

    // MARK: - Factory Unconfigured Fallback

    func testFactoryReturnsUnconfiguredAnalyzerWithoutGoogleServicePlist() async {
        // Test bundle does not contain GoogleService-Info.plist.
        let testBundle = Bundle(for: AskPawPulseTests.self)
        XCTAssertFalse(AskPawPulseFirebaseConfigurator.hasConfiguration(in: testBundle))
        XCTAssertFalse(PetPhotoAnalyzerFactory.isConfigured(in: testBundle))

        let analyzer = PetPhotoAnalyzerFactory.makeDefault(in: testBundle)
        XCTAssertTrue(analyzer is UnconfiguredPhotoAnalyzer)

        let image = makeSolidImage(width: 200, height: 200)
        do {
            _ = try await analyzer.analyze(image: image, question: "What is this?", context: nil)
            XCTFail("Expected UnconfiguredPhotoAnalyzer to throw .notConfigured")
        } catch let error as PetPhotoAnalyzerError {
            if case .notConfigured(let msg) = error {
                XCTAssertTrue(msg.contains("GoogleService-Info.plist"))
            } else {
                XCTFail("Expected .notConfigured, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    // MARK: - MockPhotoAnalyzer Flow

    func testMockPhotoAnalyzerSuccessAndErrorFlows() async throws {
        var capturedQuestion: String?
        var capturedContext: DogHealthContext?
        let expected = PetPhotoAnalysis(
            answerMarkdown: "## Summary\n- Looks safe in small amounts.",
            modelName: "mock-gemini"
        )

        let mockSuccess = MockPhotoAnalyzer(result: .success(expected)) { _, question, context in
            capturedQuestion = question
            capturedContext = context
        }
        let sampleContext = DogHealthContext(dogName: "Luna", summaryText: "Name: Luna | Allergies: Grass")
        let response = try await mockSuccess.analyze(
            image: makeSolidImage(width: 120, height: 120),
            question: "Is this safe for my dog to eat?",
            context: sampleContext
        )

        XCTAssertEqual(response, expected)
        XCTAssertEqual(capturedQuestion, "Is this safe for my dog to eat?")
        XCTAssertEqual(capturedContext, sampleContext)

        let mockOffline = MockPhotoAnalyzer(result: .failure(PetPhotoAnalyzerError.offline))
        do {
            _ = try await mockOffline.analyze(
                image: makeSolidImage(width: 120, height: 120),
                question: "What could this be?",
                context: nil
            )
            XCTFail("Expected .offline error")
        } catch let error as PetPhotoAnalyzerError {
            XCTAssertEqual(error, .offline)
            XCTAssertTrue(error.errorDescription?.lowercased().contains("offline") == true)
        }
    }
}
