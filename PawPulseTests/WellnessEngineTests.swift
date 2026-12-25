import Foundation
import SwiftData
import XCTest
@testable import PawPulse

final class WellnessEngineTests: XCTestCase {

    // MARK: - Helpers

    private func makeDate(daysAgo: Int, hour: Int = 12, from reference: Date = Date(), calendar: Calendar = .current) -> Date {
        let dayStart = calendar.startOfDay(for: reference)
        let shifted = calendar.date(byAdding: .day, value: -daysAgo, to: dayStart) ?? reference
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: shifted) ?? shifted
    }

    private func seedStableHistory(for dog: Dog, daysRange: ClosedRange<Int>, reference: Date, calendar: Calendar = .current) {
        var logs = dog.dailyLogs ?? []
        for offset in daysRange {
            logs.append(
                DailyCareLog(
                    type: .meal,
                    timestamp: makeDate(daysAgo: offset, hour: 8, from: reference, calendar: calendar),
                    title: "Breakfast",
                    quantityValue: 1.0,
                    quantityUnit: .cups,
                    appetitePercent: 100,
                    dog: dog
                )
            )
            logs.append(
                DailyCareLog(
                    type: .water,
                    timestamp: makeDate(daysAgo: offset, hour: 12, from: reference, calendar: calendar),
                    title: "Water",
                    quantityValue: 500,
                    quantityUnit: .milliliters,
                    dog: dog
                )
            )
            logs.append(
                DailyCareLog(
                    type: .walk,
                    timestamp: makeDate(daysAgo: offset, hour: 10, from: reference, calendar: calendar),
                    title: "Walk",
                    durationMinutes: 30,
                    dog: dog
                )
            )
            logs.append(
                DailyCareLog(
                    type: .mood,
                    timestamp: makeDate(daysAgo: offset, hour: 14, from: reference, calendar: calendar),
                    title: "Energy",
                    rating: 4,
                    dog: dog
                )
            )
            logs.append(
                DailyCareLog(
                    type: .potty,
                    timestamp: makeDate(daysAgo: offset, hour: 16, from: reference, calendar: calendar),
                    title: "Potty",
                    stoolQuality: .normal,
                    dog: dog
                )
            )
        }
        dog.dailyLogs = logs
    }

    // MARK: - Feature Extraction & Robust Baseline

    func testRobustBaselineMedianMADAndScaleFloor() {
        // Constant values -> MAD = 0, scale must fall back to floor.
        let constant = [100.0, 100.0, 100.0, 100.0, 100.0]
        guard let constStats = WellnessFeatureExtractor.robustStats(values: constant, minScale: 5.0) else {
            return XCTFail("Expected robust stats for 5 samples")
        }
        XCTAssertEqual(constStats.median, 100.0, accuracy: 0.001)
        XCTAssertEqual(constStats.mad, 0.0, accuracy: 0.001)
        XCTAssertEqual(constStats.scale, 5.0, accuracy: 0.001)

        // Too few samples -> nil.
        XCTAssertNil(WellnessFeatureExtractor.robustStats(values: [1.0, 2.0, 3.0, 4.0], minScale: 0.5))

        // Variable values -> scaled MAD (1.4826 * MAD) exceeds floor.
        let varied = [10.0, 12.0, 14.0, 20.0, 24.0]
        guard let variedStats = WellnessFeatureExtractor.robustStats(values: varied, minScale: 1.0) else {
            return XCTFail("Expected robust stats for varied samples")
        }
        XCTAssertEqual(variedStats.median, 14.0, accuracy: 0.001)
        XCTAssertEqual(variedStats.mad, 4.0, accuracy: 0.001)
        XCTAssertEqual(variedStats.scale, 4.0 * 1.4826, accuracy: 0.001)
    }

    func testMissingDataIsNotTreatedAsZero() {
        let now = Date()
        let dog = Dog(name: "Pip")
        // Only log one walk today — meals, water, mood, potty must be nil (NOT zero).
        dog.dailyLogs = [
            DailyCareLog(
                type: .walk,
                timestamp: makeDate(daysAgo: 0, hour: 9, from: now),
                title: "Short walk",
                durationMinutes: 15,
                dog: dog
            )
        ]

        let snap = WellnessFeatureExtractor.dailySnapshot(dog: dog, on: now)
        XCTAssertNil(snap.mealCount)
        XCTAssertNil(snap.meanAppetitePercent)
        XCTAssertNil(snap.foodGrams)
        XCTAssertNil(snap.waterMl)
        XCTAssertNil(snap.waterLogCount)
        XCTAssertNil(snap.meanEnergy)
        XCTAssertNil(snap.pottyCount)
        XCTAssertNil(snap.abnormalStoolFraction)
        XCTAssertNil(snap.missedMedDoses)
        XCTAssertEqual(snap.walkCount, 1)
        XCTAssertEqual(snap.walkMinutes, 15.0)
        XCTAssertEqual(snap.loggingCoverage, 0.2, accuracy: 0.001)

        // With baseline present but meals/water/mood omitted today, feature values stay 0 and confidence drops.
        seedStableHistory(for: dog, daysRange: 2...20, reference: now)
        let fullExtraction = WellnessFeatureExtractor.extract(dog: dog, on: now)
        XCTAssertEqual(fullExtraction.featureVector[WellnessFeatureIndex.appetiteDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(fullExtraction.featureVector[WellnessFeatureIndex.mealCountDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(fullExtraction.featureVector[WellnessFeatureIndex.waterChange.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(fullExtraction.featureVector[WellnessFeatureIndex.energyDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertLessThan(fullExtraction.dataConfidence, 0.5)
    }

    func testDirectionalFeaturesAndClipping() {
        let now = Date()
        let dog = Dog(name: "Maple")
        seedStableHistory(for: dog, daysRange: 2...29, reference: now)

        // Today: higher appetite/energy/walk should NOT trigger drop features, while huge water jump triggers |z| clipped at 5.
        var logs = dog.dailyLogs ?? []
        logs.append(contentsOf: [
            DailyCareLog(type: .meal, timestamp: makeDate(daysAgo: 0, hour: 8, from: now), appetitePercent: 100, dog: dog),
            DailyCareLog(type: .water, timestamp: makeDate(daysAgo: 0, hour: 12, from: now), quantityValue: 2500, quantityUnit: .milliliters, dog: dog),
            DailyCareLog(type: .walk, timestamp: makeDate(daysAgo: 0, hour: 10, from: now), durationMinutes: 90, dog: dog),
            DailyCareLog(type: .mood, timestamp: makeDate(daysAgo: 0, hour: 14, from: now), rating: 5, dog: dog),
            DailyCareLog(type: .potty, timestamp: makeDate(daysAgo: 0, hour: 15, from: now), stoolQuality: .peeOnly, dog: dog),
            DailyCareLog(type: .potty, timestamp: makeDate(daysAgo: 0, hour: 16, from: now), stoolQuality: .loose, dog: dog)
        ])
        dog.dailyLogs = logs

        let extraction = WellnessFeatureExtractor.extract(dog: dog, on: now)
        XCTAssertEqual(extraction.featureVector[WellnessFeatureIndex.appetiteDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(extraction.featureVector[WellnessFeatureIndex.walkDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(extraction.featureVector[WellnessFeatureIndex.energyDrop.rawValue], 0.0, accuracy: 0.001)
        XCTAssertEqual(extraction.featureVector[WellnessFeatureIndex.waterChange.rawValue], 5.0, accuracy: 0.001)
        // peeOnly excluded from denominator -> 1 loose / 1 stool = 1.0 -> z = (1.0 - 0.0) / 0.1 = 10 -> clipped 5.
        XCTAssertEqual(extraction.featureVector[WellnessFeatureIndex.stoolAbnormalRise.rawValue], 5.0, accuracy: 0.001)
    }

    // MARK: - Logistic Regression

    func testLogisticRegressionReducesLossAndMovesTowardData() {
        let baseDate = Date()
        var examples: [WellnessTrainingExample] = []
        for idx in 0..<24 {
            let isPos = idx % 2 == 0
            let features: [Double] = isPos
                ? [3.5, 1.0, 2.0, 3.0, 2.0, 0.5, 2.5, 2.0, 0.0]
                : [0.1, 0.0, 0.2, 0.0, 0.1, 0.0, 0.0, 0.0, 0.0]
            examples.append(
                WellnessTrainingExample(
                    features: features,
                    label: isPos ? 1.0 : 0.0,
                    weight: 1.0,
                    date: baseDate.addingTimeInterval(Double(idx) * 3600)
                )
            )
        }

        let prior = LogisticRegressionModel.defaultPrior
        // All-zero prior probability should sit around 3-5%.
        let zeroProb = prior.predictProbability(Array(repeating: 0.0, count: LogisticRegressionModel.featureCount))
        XCTAssertGreaterThanOrEqual(zeroProb, 0.025)
        XCTAssertLessThanOrEqual(zeroProb, 0.06)

        let beforeProbs = examples.map { prior.predictProbability($0.features) }
        let beforeLoss = WellnessMath.meanWeightedLogLoss(probabilities: beforeProbs, examples: examples)

        var trained = prior
        trained.train(examples: examples, prior: prior, epochs: 300, learningRate: 0.1, l2TowardPrior: 0.1)

        let afterProbs = examples.map { trained.predictProbability($0.features) }
        let afterLoss = WellnessMath.meanWeightedLogLoss(probabilities: afterProbs, examples: examples)

        XCTAssertLessThan(afterLoss, beforeLoss)
        XCTAssertNotEqual(trained.weights, prior.weights)
        XCTAssertGreaterThan(
            trained.predictProbability([3.5, 1.0, 2.0, 3.0, 2.0, 0.5, 2.5, 2.0, 0.0]),
            trained.predictProbability([0.1, 0.0, 0.2, 0.0, 0.1, 0.0, 0.0, 0.0, 0.0])
        )
    }

    func testLogisticRegressionPriorPullRegularization() {
        let baseDate = Date()
        var examples: [WellnessTrainingExample] = []
        for idx in 0..<20 {
            let isPos = idx % 4 == 0
            // Opposite signal on feature 0 to test pull toward prior.
            let features: [Double] = isPos
                ? [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0]
                : [3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
            examples.append(
                WellnessTrainingExample(
                    features: features,
                    label: isPos ? 1.0 : 0.0,
                    weight: 1.0,
                    date: baseDate.addingTimeInterval(Double(idx) * 3600)
                )
            )
        }

        let prior = LogisticRegressionModel.defaultPrior
        var weakReg = prior
        weakReg.train(examples: examples, prior: prior, epochs: 200, learningRate: 0.1, l2TowardPrior: 0.01)

        var strongReg = prior
        strongReg.train(examples: examples, prior: prior, epochs: 200, learningRate: 0.1, l2TowardPrior: 100.0)

        let weakDist = zip(weakReg.weights, prior.weights).reduce(0.0) { $0 + abs($1.0 - $1.1) }
        let strongDist = zip(strongReg.weights, prior.weights).reduce(0.0) { $0 + abs($1.0 - $1.1) }
        XCTAssertLessThan(strongDist, weakDist)
    }

    // MARK: - TinyMLP

    func testTinyMLPDeterministicSeedAndLossDecrease() {
        let m1 = TinyMLP.randomInitialized(seed: 12345)
        let m2 = TinyMLP.randomInitialized(seed: 12345)
        XCTAssertEqual(m1, m2)

        let baseDate = Date()
        var examples: [WellnessTrainingExample] = []
        for idx in 0..<40 {
            let isPos = idx % 2 == 0
            let features: [Double] = isPos
                ? [3.0, 1.5, 2.5, 3.0, 2.0, 1.0, 2.5, 2.0, 0.5]
                : [0.2, 0.0, 0.1, 0.2, 0.1, 0.0, 0.0, 0.0, 0.0]
            examples.append(
                WellnessTrainingExample(
                    features: features,
                    label: isPos ? 1.0 : 0.0,
                    weight: 1.0,
                    date: baseDate.addingTimeInterval(Double(idx) * 3600)
                )
            )
        }

        let initialProbs = examples.map { m1.predictProbability($0.features) }
        let initialLoss = WellnessMath.meanWeightedLogLoss(probabilities: initialProbs, examples: examples)

        var trained1 = m1
        trained1.train(examples: examples, epochs: 120, batchSize: 8, learningRate: 0.08, l2: 0.005, seed: 99)

        var trained2 = m2
        trained2.train(examples: examples, epochs: 120, batchSize: 8, learningRate: 0.08, l2: 0.005, seed: 99)

        XCTAssertEqual(trained1, trained2)

        let finalProbs = examples.map { trained1.predictProbability($0.features) }
        let finalLoss = WellnessMath.meanWeightedLogLoss(probabilities: finalProbs, examples: examples)
        XCTAssertLessThan(finalLoss, initialLoss)
        XCTAssertEqual(trained1.inputAttributions(examples[0].features).count, WellnessMath.featureCount)
    }

    // MARK: - Safety Rules

    @MainActor
    func testSafetyRuleNoEating24HoursIsUrgent() {
        let now = Date()
        let dog = Dog(name: "Nova")
        dog.dailyLogs = [
            DailyCareLog(type: .meal, timestamp: now.addingTimeInterval(-10 * 3600), appetitePercent: 0, dog: dog),
            DailyCareLog(type: .meal, timestamp: now.addingTimeInterval(-2 * 3600), appetitePercent: 0, dog: dog)
        ]

        let assessment = WellnessEngine.assess(dog: dog, on: now, modelState: nil)
        XCTAssertTrue(assessment.safetyFlags.contains(where: { $0.level == .urgent && $0.id == "no-eating-24h" }))
        XCTAssertEqual(assessment.level, .urgent)
    }

    @MainActor
    func testSafetyRuleSevereSymptomIsUrgent() {
        let now = Date()
        let dog = Dog(name: "Beau")
        dog.symptoms = [
            SymptomEntry(
                date: now.addingTimeInterval(-3600),
                symptomName: "Difficulty breathing",
                severity: .severe,
                isResolved: false,
                dog: dog
            )
        ]

        let flags = WellnessSafetyRules.evaluate(dog: dog, on: now)
        XCTAssertTrue(flags.contains(where: { $0.level == .urgent && $0.id == "active-severe-symptom" }))

        let assessment = WellnessEngine.assess(dog: dog, on: now, modelState: nil)
        XCTAssertEqual(assessment.level, .urgent)
    }

    func testSafetyRuleWeightLossElevatedAndUrgent() {
        let now = Date()
        let calendar = Calendar.current
        let fiftyDaysAgo = calendar.date(byAdding: .day, value: -50, to: now) ?? now
        let sixtyDaysAgo = calendar.date(byAdding: .day, value: -60, to: now) ?? now
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: now) ?? now

        let dogElevated = Dog(name: "Gus")
        dogElevated.weightEntries = [
            WeightEntry(date: sixtyDaysAgo, weightKg: 20.0, dog: dogElevated),
            WeightEntry(date: fiftyDaysAgo, weightKg: 20.0, dog: dogElevated),
            WeightEntry(date: twoDaysAgo, weightKg: 18.8, dog: dogElevated) // 6% drop
        ]
        let elevatedFlags = WellnessSafetyRules.evaluate(dog: dogElevated, on: now)
        XCTAssertTrue(elevatedFlags.contains(where: { $0.level == .elevated && $0.id == "weight-loss-elevated" }))

        let dogUrgent = Dog(name: "Gus")
        dogUrgent.weightEntries = [
            WeightEntry(date: sixtyDaysAgo, weightKg: 20.0, dog: dogUrgent),
            WeightEntry(date: fiftyDaysAgo, weightKg: 20.0, dog: dogUrgent),
            WeightEntry(date: twoDaysAgo, weightKg: 17.5, dog: dogUrgent) // 12.5% drop
        ]
        let urgentFlags = WellnessSafetyRules.evaluate(dog: dogUrgent, on: now)
        XCTAssertTrue(urgentFlags.contains(where: { $0.level == .urgent && $0.id == "weight-loss-urgent" }))
    }

    func testSafetyRuleRepeatedDiarrheaAndVomiting() {
        let now = Date()
        let dog = Dog(name: "Coco")
        dog.dailyLogs = [
            DailyCareLog(type: .potty, timestamp: now.addingTimeInterval(-12 * 3600), stoolQuality: .loose, dog: dog),
            DailyCareLog(type: .potty, timestamp: now.addingTimeInterval(-6 * 3600), stoolQuality: .loose, dog: dog),
            DailyCareLog(type: .potty, timestamp: now.addingTimeInterval(-1 * 3600), stoolQuality: .loose, dog: dog)
        ]
        let diarrheaOnly = WellnessSafetyRules.evaluate(dog: dog, on: now)
        XCTAssertTrue(diarrheaOnly.contains(where: { $0.level == .elevated && $0.id == "repeated-diarrhea" }))

        dog.symptoms = [
            SymptomEntry(date: now.addingTimeInterval(-5 * 3600), symptomName: "Vomiting", severity: .moderate, dog: dog),
            SymptomEntry(date: now.addingTimeInterval(-2 * 3600), symptomName: "Vomiting bile", severity: .moderate, dog: dog)
        ]
        let bothFlags = WellnessSafetyRules.evaluate(dog: dog, on: now)
        XCTAssertTrue(bothFlags.contains(where: { $0.level == .urgent && $0.id == "gi-vomiting-diarrhea" }))
    }

    func testSafetyRuleExcessiveWaterIntakeTwoConsecutiveDays() {
        let now = Date()
        let dog = Dog(name: "Rex")
        seedStableHistory(for: dog, daysRange: 2...20, reference: now) // baseline water = 500 ml
        var logs = dog.dailyLogs ?? []
        logs.append(
            DailyCareLog(type: .water, timestamp: makeDate(daysAgo: 1, hour: 12, from: now), quantityValue: 1200, quantityUnit: .milliliters, dog: dog)
        )
        logs.append(
            DailyCareLog(type: .water, timestamp: makeDate(daysAgo: 0, hour: 12, from: now), quantityValue: 1150, quantityUnit: .milliliters, dog: dog)
        )
        dog.dailyLogs = logs

        let flags = WellnessSafetyRules.evaluate(dog: dog, on: now)
        XCTAssertTrue(flags.contains(where: { $0.level == .elevated && $0.id == "high-water-intake-2d" }))
    }

    // MARK: - Engine Levels & Sample Pack

    @MainActor
    func testInsufficientDataWhenLessThanSevenDays() {
        let now = Date()
        let dog = Dog(name: "Biscuit")
        seedStableHistory(for: dog, daysRange: 0...4, reference: now) // only 5 distinct days

        let assessment = WellnessEngine.assess(dog: dog, on: now, modelState: nil)
        XCTAssertEqual(assessment.level, .insufficientData)
        XCTAssertEqual(assessment.daysOfHistory, 5)
        XCTAssertTrue(assessment.guidance.contains("not a diagnosis"))
    }

    @MainActor
    func testSamplePackLunaHigherScoreThanMiloAndPositiveLabels() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        SampleDataSeeder.loadDemoPack(context: context)

        let dogs = try context.fetch(FetchDescriptor<Dog>())
        let milo = try XCTUnwrap(dogs.first(where: { $0.name == "Milo" }))
        let luna = try XCTUnwrap(dogs.first(where: { $0.name == "Luna" }))

        let miloAssessment = WellnessEngine.assess(dog: milo, on: Date(), modelState: nil)
        let lunaAssessment = WellnessEngine.assess(dog: luna, on: Date(), modelState: nil)

        XCTAssertGreaterThan(lunaAssessment.riskScore, miloAssessment.riskScore)
        XCTAssertEqual(miloAssessment.level, .normal)
        XCTAssertEqual(lunaAssessment.level, .watch)
        XCTAssertTrue(lunaAssessment.safetyFlags.isEmpty)

        let lunaExamples = WellnessEngine.buildTrainingExamples(dog: luna, feedback: [])
        XCTAssertTrue(
            lunaExamples.contains(where: { $0.label >= 0.5 }),
            "Luna's past sick episode should generate at least one positive weak-supervision label"
        )
    }
}
