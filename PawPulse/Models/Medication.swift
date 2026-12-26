import Foundation
import SwiftData

@Model
final class Medication {
    var id: UUID = UUID()
    var name: String = ""
    var categoryRaw: String = MedicationCategory.prescription.rawValue
    var dosage: String = ""
    var frequencyRaw: String = MedicationFrequency.onceDaily.rawValue
    var instructions: String = ""
    var startDate: Date = Date()
    var endDate: Date?
    var isActive: Bool = true
    var reminderEnabled: Bool = true
    var reminderHour: Int = 8
    var reminderMinute: Int = 0
    var secondReminderHour: Int?
    var secondReminderMinute: Int?
    var prescribedBy: String = ""
    var refillDate: Date?
    var createdAt: Date = Date()

    var dog: Dog?

    @Relationship(deleteRule: .cascade, inverse: \MedicationDoseLog.medication)
    var doseLogs: [MedicationDoseLog]? = []

    init(
        id: UUID = UUID(),
        name: String,
        category: MedicationCategory = .prescription,
        dosage: String,
        frequency: MedicationFrequency = .onceDaily,
        instructions: String = "",
        startDate: Date = Date(),
        endDate: Date? = nil,
        isActive: Bool = true,
        reminderEnabled: Bool = true,
        reminderHour: Int = 8,
        reminderMinute: Int = 0,
        secondReminderHour: Int? = nil,
        secondReminderMinute: Int? = nil,
        prescribedBy: String = "",
        refillDate: Date? = nil,
        dog: Dog? = nil
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = category.rawValue
        self.dosage = dosage
        self.frequencyRaw = frequency.rawValue
        self.instructions = instructions
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = isActive
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.secondReminderHour = secondReminderHour
        self.secondReminderMinute = secondReminderMinute
        self.prescribedBy = prescribedBy
        self.refillDate = refillDate
        self.dog = dog
        self.createdAt = Date()
    }

    var category: MedicationCategory {
        get { MedicationCategory(rawValue: categoryRaw) ?? .prescription }
        set { categoryRaw = newValue.rawValue }
    }

    var frequency: MedicationFrequency {
        get { MedicationFrequency(rawValue: frequencyRaw) ?? .onceDaily }
        set { frequencyRaw = newValue.rawValue }
    }

    var sortedDoseLogs: [MedicationDoseLog] {
        (doseLogs ?? []).sorted { $0.administeredAt > $1.administeredAt }
    }

    var lastDoseDate: Date? {
        sortedDoseLogs.first?.administeredAt
    }

    var dosesGivenToday: Int {
        let calendar = Calendar.current
        return (doseLogs ?? []).filter { calendar.isDateInToday($0.administeredAt) }.count
    }

    var nextDueDate: Date? {
        guard isActive else { return nil }
        guard let intervalDays = frequency.intervalDays else { return nil }

        let calendar = Calendar.current
        if frequency == .twiceDaily {
            if dosesGivenToday >= 2 {
                return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))
            }
            return calendar.startOfDay(for: Date())
        }

        if let last = lastDoseDate {
            return calendar.date(byAdding: .day, value: intervalDays, to: calendar.startOfDay(for: last))
        }
        return calendar.startOfDay(for: startDate)
    }

    var isCompletedToday: Bool {
        if frequency == .asNeeded { return false }
        if frequency == .twiceDaily {
            return dosesGivenToday >= 2
        }
        if frequency == .onceDaily {
            return dosesGivenToday >= 1
        }
        guard let next = nextDueDate else { return false }
        return next > Calendar.current.startOfDay(for: Date())
    }

    var isOverdue: Bool {
        guard isActive, frequency != .asNeeded, let next = nextDueDate else { return false }
        let todayStart = Calendar.current.startOfDay(for: Date())
        return next < todayStart
    }

    var isDueToday: Bool {
        guard isActive, frequency != .asNeeded, let next = nextDueDate else { return false }
        let todayStart = Calendar.current.startOfDay(for: Date())
        return next <= todayStart
    }

    var reminderTimeFormatted: String {
        var components = DateComponents()
        components.hour = reminderHour
        components.minute = reminderMinute
        let date = Calendar.current.date(from: components) ?? Date()
        let first = date.formatted(date: .omitted, time: .shortened)

        if frequency == .twiceDaily, let h2 = secondReminderHour, let m2 = secondReminderMinute {
            var c2 = DateComponents()
            c2.hour = h2
            c2.minute = m2
            let d2 = Calendar.current.date(from: c2) ?? Date()
            return "\(first) & \(d2.formatted(date: .omitted, time: .shortened))"
        }
        return first
    }
}

@Model
final class MedicationDoseLog {
    var id: UUID = UUID()
    var administeredAt: Date = Date()
    var loggedBy: String = "Me"
    var notes: String = ""

    var medication: Medication?

    init(
        id: UUID = UUID(),
        administeredAt: Date = Date(),
        loggedBy: String = "Me",
        notes: String = "",
        medication: Medication? = nil
    ) {
        self.id = id
        self.administeredAt = administeredAt
        self.loggedBy = loggedBy
        self.notes = notes
        self.medication = medication
    }
}
