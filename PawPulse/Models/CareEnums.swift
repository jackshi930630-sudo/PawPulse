import Foundation
import SwiftUI

// MARK: - Weight Unit

enum WeightUnit: String, CaseIterable, Codable, Identifiable {
    case lbs = "lbs"
    case kg = "kg"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lbs: return "Pounds (lbs)"
        case .kg: return "Kilograms (kg)"
        }
    }

    func convertFromKg(_ kgValue: Double) -> Double {
        switch self {
        case .lbs: return kgValue * 2.20462262
        case .kg: return kgValue
        }
    }

    func convertToKg(_ value: Double) -> Double {
        switch self {
        case .lbs: return value / 2.20462262
        case .kg: return value
        }
    }

    func formatted(_ kgValue: Double) -> String {
        let converted = convertFromKg(kgValue)
        return String(format: "%.1f %@", converted, rawValue)
    }
}

// MARK: - Dog Sex & Accent

enum DogSex: String, CaseIterable, Codable, Identifiable {
    case male = "Male"
    case female = "Female"
    case unknown = "Unknown"

    var id: String { rawValue }
}

enum DogAccentColor: String, CaseIterable, Codable, Identifiable {
    case teal = "teal"
    case coral = "coral"
    case indigo = "indigo"
    case amber = "amber"
    case sage = "sage"
    case berry = "berry"

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .teal: return Color(red: 0.06, green: 0.56, blue: 0.58)
        case .coral: return Color(red: 0.90, green: 0.36, blue: 0.32)
        case .indigo: return Color(red: 0.33, green: 0.36, blue: 0.78)
        case .amber: return Color(red: 0.85, green: 0.55, blue: 0.14)
        case .sage: return Color(red: 0.24, green: 0.62, blue: 0.42)
        case .berry: return Color(red: 0.72, green: 0.24, blue: 0.52)
        }
    }
}

// MARK: - Medication Enums

enum MedicationCategory: String, CaseIterable, Codable, Identifiable {
    case prescription = "Prescription"
    case fleaTick = "Flea & Tick"
    case heartworm = "Heartworm"
    case supplement = "Supplement"
    case topical = "Topical / Ear / Eye"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .prescription: return "pills.fill"
        case .fleaTick: return "ant.fill"
        case .heartworm: return "heart.circle.fill"
        case .supplement: return "leaf.fill"
        case .topical: return "drop.fill"
        case .other: return "cross.vial.fill"
        }
    }

    var tint: Color {
        switch self {
        case .prescription: return .blue
        case .fleaTick: return .orange
        case .heartworm: return .pink
        case .supplement: return .green
        case .topical: return .purple
        case .other: return .teal
        }
    }
}

enum MedicationFrequency: String, CaseIterable, Codable, Identifiable {
    case onceDaily = "Once Daily"
    case twiceDaily = "Twice Daily"
    case everyOtherDay = "Every Other Day"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case quarterly = "Every 3 Months"
    case asNeeded = "As Needed"

    var id: String { rawValue }

    var intervalDays: Int? {
        switch self {
        case .onceDaily, .twiceDaily: return 1
        case .everyOtherDay: return 2
        case .weekly: return 7
        case .monthly: return 30
        case .quarterly: return 90
        case .asNeeded: return nil
        }
    }

    var expectedDosesPerDay: Int {
        switch self {
        case .twiceDaily: return 2
        case .onceDaily: return 1
        default: return 1
        }
    }
}

// MARK: - Daily Care Enums

enum DailyCareType: String, CaseIterable, Codable, Identifiable {
    case meal = "Meal"
    case water = "Water"
    case potty = "Potty"
    case walk = "Walk"
    case mood = "Mood & Energy"
    case grooming = "Grooming"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .meal: return "fork.knife"
        case .water: return "drop.fill"
        case .potty: return "leaf.circle.fill"
        case .walk: return "figure.walk"
        case .mood: return "face.smiling.inverse"
        case .grooming: return "comb.fill"
        }
    }

    var tint: Color {
        switch self {
        case .meal: return .orange
        case .water: return .cyan
        case .potty: return .brown
        case .walk: return .green
        case .mood: return .purple
        case .grooming: return .pink
        }
    }
}

enum StoolQuality: String, CaseIterable, Codable, Identifiable {
    case normal = "Normal / Firm"
    case soft = "Soft"
    case loose = "Loose / Diarrhea"
    case hard = "Hard / Dry"
    case peeOnly = "Urine Only"

    var id: String { rawValue }
}

// MARK: - Quantity Units (structured meal / water amounts)

enum CareQuantityUnit: String, CaseIterable, Codable, Identifiable {
    case cups = "cups"
    case grams = "g"
    case milliliters = "ml"
    case fluidOunces = "fl oz"

    var id: String { rawValue }

    static let mealUnits: [CareQuantityUnit] = [.cups, .grams]
    static let waterUnits: [CareQuantityUnit] = [.milliliters, .fluidOunces, .cups]

    /// Converts a volume to millilitres. Returns nil for mass units.
    func toMilliliters(_ value: Double) -> Double? {
        switch self {
        case .milliliters: return value
        case .fluidOunces: return value * 29.5735
        case .cups: return value * 236.588
        case .grams: return nil
        }
    }

    /// Converts a food amount to grams. Cups assume ~100 g per cup of dry kibble (a typical average).
    func toGrams(_ value: Double) -> Double? {
        switch self {
        case .grams: return value
        case .cups: return value * 100.0
        case .milliliters, .fluidOunces: return nil
        }
    }
}

// MARK: - Vet & Health Enums

enum VetVisitType: String, CaseIterable, Codable, Identifiable {
    case wellness = "Annual Wellness"
    case vaccination = "Vaccination"
    case sickVisit = "Sick Visit"
    case emergency = "Emergency"
    case dental = "Dental"
    case surgery = "Surgery / Procedure"
    case labWork = "Lab Work / Imaging"
    case followUp = "Follow-Up"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .wellness: return "stethoscope"
        case .vaccination: return "syringe.fill"
        case .sickVisit: return "cross.case.fill"
        case .emergency: return "exclamationmark.triangle.fill"
        case .dental: return "mouth.fill"
        case .surgery: return "bandage.fill"
        case .labWork: return "testtube.2"
        case .followUp: return "calendar.badge.checkmark"
        }
    }
}

enum AllergyCategory: String, CaseIterable, Codable, Identifiable {
    case food = "Food"
    case environmental = "Environmental"
    case medication = "Medication"
    case insect = "Flea / Insect"
    case other = "Other"

    var id: String { rawValue }
}

enum SeverityLevel: String, CaseIterable, Codable, Identifiable {
    case mild = "Mild"
    case moderate = "Moderate"
    case severe = "Severe"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .mild: return .yellow
        case .moderate: return .orange
        case .severe: return .red
        }
    }

    var numericValue: Int {
        switch self {
        case .mild: return 1
        case .moderate: return 2
        case .severe: return 3
        }
    }
}

enum CareContactCategory: String, CaseIterable, Codable, Identifiable {
    case primaryVet = "Primary Vet"
    case emergencyVet = "24/7 Emergency"
    case poisonControl = "Poison Control"
    case insurance = "Pet Insurance"
    case groomer = "Groomer / Boarder"
    case walker = "Walker / Sitter"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .primaryVet: return "stethoscope"
        case .emergencyVet: return "cross.case.fill"
        case .poisonControl: return "exclamationmark.shield.fill"
        case .insurance: return "doc.text.fill"
        case .groomer: return "scissors"
        case .walker: return "pawprint.fill"
        }
    }

    var tint: Color {
        switch self {
        case .primaryVet: return .blue
        case .emergencyVet: return .red
        case .poisonControl: return .orange
        case .insurance: return .teal
        case .groomer: return .purple
        case .walker: return .green
        }
    }
}

// MARK: - Storage Mode

enum SyncStorageMode: String, CaseIterable, Codable, Identifiable {
    case localOnly = "local"
    case iCloudShared = "icloud"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .localOnly: return "On-Device Only"
        case .iCloudShared: return "iCloud + Family Sync"
        }
    }

    var subtitle: String {
        switch self {
        case .localOnly:
            return "All records stay strictly on this iPhone. Private and offline-first."
        case .iCloudShared:
            return "Syncs across your Apple devices and lets you share dogs with family caregivers via iCloud."
        }
    }
}
