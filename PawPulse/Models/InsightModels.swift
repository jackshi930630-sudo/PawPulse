import Foundation
import SwiftData

/// Identifier for which scoring model produced a dog's Early Wellness Alert assessment.
enum WellnessModelKind: String, Codable, CaseIterable {
    case prior = "prior"
    case logistic = "logistic"
    case mlp = "mlp"

    var displayName: String {
        switch self {
        case .prior: return "Baseline Prior"
        case .logistic: return "Personal Logistic"
        case .mlp: return "Personal Neural (MLP)"
        }
    }
}

/// User feedback snapshot recorded against an Early Wellness Alert assessment.
/// CloudKit-safe:
/// - No `@Attribute(.unique)` constraints
/// - All stored properties are optional or have default values
/// - References dogs by `dogID: UUID` (no inverse relationship on `Dog`)
@Model
final class WellnessFeedback {
    var id: UUID = UUID()
    var dogID: UUID = UUID()
    var createdAt: Date = Date()
    /// Start-of-day date that the referenced alert assessed.
    var assessmentDate: Date = Date()
    var riskScore: Double = 0.0
    /// `true` = user confirmed something was off (positive label); `false` = dog was fine (negative label).
    var wasUseful: Bool = false
    /// JSON-encoded `[Double]` feature vector captured at assessment time.
    var featureVectorData: Data?
    var note: String = ""

    init(
        id: UUID = UUID(),
        dogID: UUID = UUID(),
        createdAt: Date = Date(),
        assessmentDate: Date = Date(),
        riskScore: Double = 0.0,
        wasUseful: Bool = false,
        featureVectorData: Data? = nil,
        note: String = ""
    ) {
        self.id = id
        self.dogID = dogID
        self.createdAt = createdAt
        self.assessmentDate = assessmentDate
        self.riskScore = riskScore
        self.wasUseful = wasUseful
        self.featureVectorData = featureVectorData
        self.note = note
    }

    var featureVector: [Double]? {
        get {
            guard let data = featureVectorData else { return nil }
            return try? JSONDecoder().decode([Double].self, from: data)
        }
        set {
            guard let newValue else {
                featureVectorData = nil
                return
            }
            featureVectorData = try? JSONEncoder().encode(newValue)
        }
    }
}

/// Persisted on-device model selection and parameters for a single dog.
/// CloudKit-safe:
/// - No `@Attribute(.unique)` constraints
/// - All stored properties are optional or have default values
/// - References dogs by `dogID: UUID` (no inverse relationship on `Dog`)
@Model
final class DogWellnessModelState {
    var id: UUID = UUID()
    var dogID: UUID = UUID()
    /// One of `"prior"`, `"logistic"`, or `"mlp"`.
    var modelKindRaw: String = WellnessModelKind.prior.rawValue
    /// JSON-encoded model parameters (`LogisticRegressionModel` or `TinyMLP`).
    var parametersData: Data?
    var featureSchemaVersion: Int = 1
    var trainingExampleCount: Int = 0
    var positiveExampleCount: Int = 0
    var validationLogLoss: Double?
    var lastTrainedAt: Date?

    init(
        id: UUID = UUID(),
        dogID: UUID = UUID(),
        modelKind: WellnessModelKind = .prior,
        parametersData: Data? = nil,
        featureSchemaVersion: Int = 1,
        trainingExampleCount: Int = 0,
        positiveExampleCount: Int = 0,
        validationLogLoss: Double? = nil,
        lastTrainedAt: Date? = nil
    ) {
        self.id = id
        self.dogID = dogID
        self.modelKindRaw = modelKind.rawValue
        self.parametersData = parametersData
        self.featureSchemaVersion = featureSchemaVersion
        self.trainingExampleCount = trainingExampleCount
        self.positiveExampleCount = positiveExampleCount
        self.validationLogLoss = validationLogLoss
        self.lastTrainedAt = lastTrainedAt
    }

    var modelKind: WellnessModelKind {
        get { WellnessModelKind(rawValue: modelKindRaw) ?? .prior }
        set { modelKindRaw = newValue.rawValue }
    }
}
