import Foundation
import SwiftData
import SwiftUI

@Model
final class VetVisit {
    var id: UUID = UUID()
    var date: Date = Date()
    var clinicName: String = ""
    var veterinarianName: String = ""
    var visitTypeRaw: String = VetVisitType.wellness.rawValue
    var reason: String = ""
    var diagnosis: String = ""
    var treatmentSummary: String = ""
    var costAmount: Double?
    var followUpDate: Date?
    var notes: String = ""
    var createdAt: Date = Date()

    var dog: Dog?

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        clinicName: String,
        veterinarianName: String = "",
        visitType: VetVisitType = .wellness,
        reason: String = "",
        diagnosis: String = "",
        treatmentSummary: String = "",
        costAmount: Double? = nil,
        followUpDate: Date? = nil,
        notes: String = "",
        dog: Dog? = nil
    ) {
        self.id = id
        self.date = date
        self.clinicName = clinicName
        self.veterinarianName = veterinarianName
        self.visitTypeRaw = visitType.rawValue
        self.reason = reason
        self.diagnosis = diagnosis
        self.treatmentSummary = treatmentSummary
        self.costAmount = costAmount
        self.followUpDate = followUpDate
        self.notes = notes
        self.dog = dog
        self.createdAt = Date()
    }

    var visitType: VetVisitType {
        get { VetVisitType(rawValue: visitTypeRaw) ?? .wellness }
        set { visitTypeRaw = newValue.rawValue }
    }
}

enum VaccinationStatus: String {
    case upToDate = "Up to Date"
    case dueSoon = "Due Soon"
    case overdue = "Overdue"
    case noExpiry = "Recorded"

    var color: Color {
        switch self {
        case .upToDate: return .green
        case .dueSoon: return .orange
        case .overdue: return .red
        case .noExpiry: return .secondary
        }
    }

    var icon: String {
        switch self {
        case .upToDate: return "checkmark.seal.fill"
        case .dueSoon: return "clock.badge.exclamationmark.fill"
        case .overdue: return "exclamationmark.triangle.fill"
        case .noExpiry: return "checkmark.circle"
        }
    }
}

@Model
final class Vaccination {
    var id: UUID = UUID()
    var vaccineName: String = ""
    var dateAdministered: Date = Date()
    var nextDueDate: Date?
    var clinicName: String = ""
    var lotNumber: String = ""
    var reminderEnabled: Bool = true
    var notes: String = ""
    var createdAt: Date = Date()

    var dog: Dog?

    init(
        id: UUID = UUID(),
        vaccineName: String,
        dateAdministered: Date = Date(),
        nextDueDate: Date? = nil,
        clinicName: String = "",
        lotNumber: String = "",
        reminderEnabled: Bool = true,
        notes: String = "",
        dog: Dog? = nil
    ) {
        self.id = id
        self.vaccineName = vaccineName
        self.dateAdministered = dateAdministered
        self.nextDueDate = nextDueDate
        self.clinicName = clinicName
        self.lotNumber = lotNumber
        self.reminderEnabled = reminderEnabled
        self.notes = notes
        self.dog = dog
        self.createdAt = Date()
    }

    var status: VaccinationStatus {
        guard let due = nextDueDate else { return .noExpiry }
        let now = Calendar.current.startOfDay(for: Date())
        let dueStart = Calendar.current.startOfDay(for: due)
        if dueStart < now {
            return .overdue
        }
        if let thirtyDays = Calendar.current.date(byAdding: .day, value: 30, to: now),
           dueStart <= thirtyDays {
            return .dueSoon
        }
        return .upToDate
    }

    var daysUntilDue: Int? {
        guard let due = nextDueDate else { return nil }
        return Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: due)
        ).day
    }
}
