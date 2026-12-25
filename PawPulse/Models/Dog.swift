import Foundation
import SwiftData
import SwiftUI

/// Primary dog profile entity.
/// Designed strictly for SwiftData + CloudKit compatibility:
/// - No `@Attribute(.unique)` constraints
/// - All attributes have defaults or are optional
/// - All relationships are optional with explicit inverse declarations
@Model
final class Dog {
    var id: UUID = UUID()
    var name: String = ""
    var breed: String = ""
    var sexRaw: String = DogSex.unknown.rawValue
    var isSpayedOrNeutered: Bool = false
    var birthDate: Date = Date()
    var adoptionDate: Date?
    var microchipNumber: String = ""
    var insuranceProvider: String = ""
    var insurancePolicyNumber: String = ""
    var targetMinWeightKg: Double?
    var targetMaxWeightKg: Double?
    var accentColorRaw: String = DogAccentColor.teal.rawValue
    var notes: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    @Attribute(.externalStorage)
    var photoData: Data?

    // MARK: - Relationships (all optional for CloudKit)

    @Relationship(deleteRule: .cascade, inverse: \Medication.dog)
    var medications: [Medication]? = []

    @Relationship(deleteRule: .cascade, inverse: \VetVisit.dog)
    var vetVisits: [VetVisit]? = []

    @Relationship(deleteRule: .cascade, inverse: \Vaccination.dog)
    var vaccinations: [Vaccination]? = []

    @Relationship(deleteRule: .cascade, inverse: \DailyCareLog.dog)
    var dailyLogs: [DailyCareLog]? = []

    @Relationship(deleteRule: .cascade, inverse: \WeightEntry.dog)
    var weightEntries: [WeightEntry]? = []

    @Relationship(deleteRule: .cascade, inverse: \Allergy.dog)
    var allergies: [Allergy]? = []

    @Relationship(deleteRule: .cascade, inverse: \SymptomEntry.dog)
    var symptoms: [SymptomEntry]? = []

    init(
        id: UUID = UUID(),
        name: String,
        breed: String = "",
        sex: DogSex = .unknown,
        isSpayedOrNeutered: Bool = false,
        birthDate: Date = Date(),
        adoptionDate: Date? = nil,
        microchipNumber: String = "",
        insuranceProvider: String = "",
        insurancePolicyNumber: String = "",
        targetMinWeightKg: Double? = nil,
        targetMaxWeightKg: Double? = nil,
        accentColor: DogAccentColor = .teal,
        notes: String = "",
        photoData: Data? = nil
    ) {
        self.id = id
        self.name = name
        self.breed = breed
        self.sexRaw = sex.rawValue
        self.isSpayedOrNeutered = isSpayedOrNeutered
        self.birthDate = birthDate
        self.adoptionDate = adoptionDate
        self.microchipNumber = microchipNumber
        self.insuranceProvider = insuranceProvider
        self.insurancePolicyNumber = insurancePolicyNumber
        self.targetMinWeightKg = targetMinWeightKg
        self.targetMaxWeightKg = targetMaxWeightKg
        self.accentColorRaw = accentColor.rawValue
        self.notes = notes
        self.photoData = photoData
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    // MARK: - Computed Properties

    var sex: DogSex {
        get { DogSex(rawValue: sexRaw) ?? .unknown }
        set { sexRaw = newValue.rawValue }
    }

    var accentColor: DogAccentColor {
        get { DogAccentColor(rawValue: accentColorRaw) ?? .teal }
        set { accentColorRaw = newValue.rawValue }
    }

    var ageDescription: String {
        let components = Calendar.current.dateComponents([.year, .month], from: birthDate, to: Date())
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

    var sortedWeightEntries: [WeightEntry] {
        (weightEntries ?? []).sorted { $0.date < $1.date }
    }

    var latestWeightEntry: WeightEntry? {
        sortedWeightEntries.last
    }

    var activeMedications: [Medication] {
        (medications ?? [])
            .filter { $0.isActive }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var overdueMedications: [Medication] {
        activeMedications.filter { $0.isOverdue }
    }

    var dueTodayMedications: [Medication] {
        activeMedications.filter { $0.isDueToday && !$0.isCompletedToday }
    }

    var overdueVaccinations: [Vaccination] {
        (vaccinations ?? []).filter { $0.status == .overdue }
    }

    var dueSoonVaccinations: [Vaccination] {
        (vaccinations ?? []).filter { $0.status == .dueSoon }
    }

    var activeSymptoms: [SymptomEntry] {
        (symptoms ?? [])
            .filter { !$0.isResolved }
            .sorted { $0.date > $1.date }
    }

    var sortedVaccinations: [Vaccination] {
        (vaccinations ?? []).sorted {
            ($0.nextDueDate ?? .distantFuture) < ($1.nextDueDate ?? .distantFuture)
        }
    }

    var sortedVetVisits: [VetVisit] {
        (vetVisits ?? []).sorted { $0.date > $1.date }
    }

    var todayDailyLogs: [DailyCareLog] {
        let calendar = Calendar.current
        return (dailyLogs ?? [])
            .filter { calendar.isDateInToday($0.timestamp) }
            .sorted { $0.timestamp > $1.timestamp }
    }
}
