import Foundation
import SwiftData

@Model
final class DailyCareLog {
    var id: UUID = UUID()
    var typeRaw: String = DailyCareType.meal.rawValue
    var timestamp: Date = Date()
    var title: String = ""
    var detailValue: String = ""
    var durationMinutes: Int?
    var rating: Int? // 1...5 for mood/energy or appetite
    var stoolQualityRaw: String?
    var notes: String = ""
    var loggedBy: String = "Me"

    // MARK: Structured numeric fields (inputs for PawPulse Insights / Early Wellness Alert)
    // All optional so the change is additive and CloudKit-schema-safe.

    /// Numeric amount for meals (food served) or water (water given/consumed).
    var quantityValue: Double?
    /// Unit for `quantityValue` (see `CareQuantityUnit`).
    var quantityUnitRaw: String?
    /// Portion of the served meal actually eaten, 0...100 (meals only).
    var appetitePercent: Int?

    var dog: Dog?

    init(
        id: UUID = UUID(),
        type: DailyCareType,
        timestamp: Date = Date(),
        title: String = "",
        detailValue: String = "",
        durationMinutes: Int? = nil,
        rating: Int? = nil,
        stoolQuality: StoolQuality? = nil,
        quantityValue: Double? = nil,
        quantityUnit: CareQuantityUnit? = nil,
        appetitePercent: Int? = nil,
        notes: String = "",
        loggedBy: String = "Me",
        dog: Dog? = nil
    ) {
        self.id = id
        self.typeRaw = type.rawValue
        self.timestamp = timestamp
        self.title = title.isEmpty ? type.rawValue : title
        self.detailValue = detailValue
        self.durationMinutes = durationMinutes
        self.rating = rating
        self.stoolQualityRaw = stoolQuality?.rawValue
        self.quantityValue = quantityValue
        self.quantityUnitRaw = quantityUnit?.rawValue
        self.appetitePercent = appetitePercent.map { min(100, max(0, $0)) }
        self.notes = notes
        self.loggedBy = loggedBy
        self.dog = dog
    }

    var type: DailyCareType {
        get { DailyCareType(rawValue: typeRaw) ?? .meal }
        set { typeRaw = newValue.rawValue }
    }

    var stoolQuality: StoolQuality? {
        get { stoolQualityRaw.flatMap { StoolQuality(rawValue: $0) } }
        set { stoolQualityRaw = newValue?.rawValue }
    }

    var quantityUnit: CareQuantityUnit? {
        get { quantityUnitRaw.flatMap { CareQuantityUnit(rawValue: $0) } }
        set { quantityUnitRaw = newValue?.rawValue }
    }

    /// Water amount converted to millilitres when possible (for ML features).
    var waterMilliliters: Double? {
        guard type == .water, let value = quantityValue, let unit = quantityUnit else { return nil }
        return unit.toMilliliters(value)
    }

    /// Food amount converted to grams when possible (cups use a typical dry kibble density).
    var foodGrams: Double? {
        guard type == .meal, let value = quantityValue, let unit = quantityUnit else { return nil }
        return unit.toGrams(value)
    }

    var summaryLine: String {
        var parts: [String] = []
        if !detailValue.isEmpty { parts.append(detailValue) }
        if let mins = durationMinutes, mins > 0 { parts.append("\(mins) min") }
        if let stool = stoolQuality { parts.append(stool.rawValue) }
        if let rating {
            let label = type == .mood ? "Energy \(rating)/5" : "Rating \(rating)/5"
            parts.append(label)
        }
        return parts.joined(separator: " • ")
    }
}

@Model
final class WeightEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    /// Stored canonically in kilograms so switching display units (lbs/kg) never loses precision.
    var weightKg: Double = 0.0
    var notes: String = ""
    var loggedBy: String = "Me"

    var dog: Dog?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        weightKg: Double,
        notes: String = "",
        loggedBy: String = "Me",
        dog: Dog? = nil
    ) {
        self.id = id
        self.date = date
        self.weightKg = weightKg
        self.notes = notes
        self.loggedBy = loggedBy
        self.dog = dog
    }
}

@Model
final class Allergy {
    var id: UUID = UUID()
    var allergen: String = ""
    var categoryRaw: String = AllergyCategory.food.rawValue
    var severityRaw: String = SeverityLevel.moderate.rawValue
    var reactionNotes: String = ""
    var discoveredDate: Date = Date()

    var dog: Dog?

    init(
        id: UUID = UUID(),
        allergen: String,
        category: AllergyCategory = .food,
        severity: SeverityLevel = .moderate,
        reactionNotes: String = "",
        discoveredDate: Date = Date(),
        dog: Dog? = nil
    ) {
        self.id = id
        self.allergen = allergen
        self.categoryRaw = category.rawValue
        self.severityRaw = severity.rawValue
        self.reactionNotes = reactionNotes
        self.discoveredDate = discoveredDate
        self.dog = dog
    }

    var category: AllergyCategory {
        get { AllergyCategory(rawValue: categoryRaw) ?? .food }
        set { categoryRaw = newValue.rawValue }
    }

    var severity: SeverityLevel {
        get { SeverityLevel(rawValue: severityRaw) ?? .moderate }
        set { severityRaw = newValue.rawValue }
    }
}

@Model
final class SymptomEntry {
    var id: UUID = UUID()
    var date: Date = Date()
    var symptomName: String = ""
    var severityRaw: String = SeverityLevel.mild.rawValue
    var isResolved: Bool = false
    var resolvedDate: Date?
    var notes: String = ""
    var loggedBy: String = "Me"

    var dog: Dog?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        symptomName: String,
        severity: SeverityLevel = .mild,
        isResolved: Bool = false,
        resolvedDate: Date? = nil,
        notes: String = "",
        loggedBy: String = "Me",
        dog: Dog? = nil
    ) {
        self.id = id
        self.date = date
        self.symptomName = symptomName
        self.severityRaw = severity.rawValue
        self.isResolved = isResolved
        self.resolvedDate = resolvedDate
        self.notes = notes
        self.loggedBy = loggedBy
        self.dog = dog
    }

    var severity: SeverityLevel {
        get { SeverityLevel(rawValue: severityRaw) ?? .mild }
        set { severityRaw = newValue.rawValue }
    }
}

@Model
final class CareContact {
    var id: UUID = UUID()
    var name: String = ""
    var organization: String = ""
    var categoryRaw: String = CareContactCategory.primaryVet.rawValue
    var phoneNumber: String = ""
    var email: String = ""
    var address: String = ""
    var hours: String = ""
    var isEmergency: Bool = false
    var notes: String = ""
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        organization: String = "",
        category: CareContactCategory = .primaryVet,
        phoneNumber: String = "",
        email: String = "",
        address: String = "",
        hours: String = "",
        isEmergency: Bool = false,
        notes: String = ""
    ) {
        self.id = id
        self.name = name
        self.organization = organization
        self.categoryRaw = category.rawValue
        self.phoneNumber = phoneNumber
        self.email = email
        self.address = address
        self.hours = hours
        self.isEmergency = isEmergency
        self.notes = notes
        self.createdAt = Date()
    }

    var category: CareContactCategory {
        get { CareContactCategory(rawValue: categoryRaw) ?? .primaryVet }
        set { categoryRaw = newValue.rawValue }
    }

    var cleanPhoneURL: URL? {
        let digits = phoneNumber.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel://\(digits)")
    }
}
