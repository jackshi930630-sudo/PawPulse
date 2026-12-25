import Foundation

enum DataBackupService {
    private struct BackupPayload: Codable {
        let schemaVersion: Int
        let appName: String
        let exportedAt: Date
        let dogs: [DogDTO]
        let contacts: [CareContactDTO]
    }

    private struct DogDTO: Codable {
        let id: UUID
        let name: String
        let breed: String
        let sex: String
        let isSpayedOrNeutered: Bool
        let birthDate: Date
        let adoptionDate: Date?
        let microchipNumber: String
        let insuranceProvider: String
        let insurancePolicyNumber: String
        let targetMinWeightKg: Double?
        let targetMaxWeightKg: Double?
        let accentColor: String
        let notes: String
        let createdAt: Date
        let updatedAt: Date
        let photoBase64: String?
        let medications: [MedicationDTO]
        let vetVisits: [VetVisitDTO]
        let vaccinations: [VaccinationDTO]
        let dailyLogs: [DailyCareLogDTO]
        let weightEntries: [WeightEntryDTO]
        let allergies: [AllergyDTO]
        let symptoms: [SymptomEntryDTO]
    }

    private struct MedicationDTO: Codable {
        let id: UUID
        let name: String
        let category: String
        let dosage: String
        let frequency: String
        let instructions: String
        let startDate: Date
        let endDate: Date?
        let isActive: Bool
        let reminderEnabled: Bool
        let reminderHour: Int
        let reminderMinute: Int
        let secondReminderHour: Int?
        let secondReminderMinute: Int?
        let prescribedBy: String
        let refillDate: Date?
        let createdAt: Date
        let doseLogs: [MedicationDoseLogDTO]
    }

    private struct MedicationDoseLogDTO: Codable {
        let id: UUID
        let administeredAt: Date
        let loggedBy: String
        let notes: String
    }

    private struct VetVisitDTO: Codable {
        let id: UUID
        let date: Date
        let clinicName: String
        let veterinarianName: String
        let visitType: String
        let reason: String
        let diagnosis: String
        let treatmentSummary: String
        let costAmount: Double?
        let followUpDate: Date?
        let notes: String
        let createdAt: Date
    }

    private struct VaccinationDTO: Codable {
        let id: UUID
        let vaccineName: String
        let dateAdministered: Date
        let nextDueDate: Date?
        let clinicName: String
        let lotNumber: String
        let reminderEnabled: Bool
        let notes: String
        let createdAt: Date
    }

    private struct DailyCareLogDTO: Codable {
        let id: UUID
        let type: String
        let timestamp: Date
        let title: String
        let detailValue: String
        let durationMinutes: Int?
        let rating: Int?
        let stoolQuality: String?
        let quantityValue: Double?
        let quantityUnit: String?
        let appetitePercent: Int?
        let notes: String
        let loggedBy: String
    }

    private struct WeightEntryDTO: Codable {
        let id: UUID
        let date: Date
        let weightKg: Double
        let notes: String
        let loggedBy: String
    }

    private struct AllergyDTO: Codable {
        let id: UUID
        let allergen: String
        let category: String
        let severity: String
        let reactionNotes: String
        let discoveredDate: Date
    }

    private struct SymptomEntryDTO: Codable {
        let id: UUID
        let date: Date
        let symptomName: String
        let severity: String
        let isResolved: Bool
        let resolvedDate: Date?
        let notes: String
        let loggedBy: String
    }

    private struct CareContactDTO: Codable {
        let id: UUID
        let name: String
        let organization: String
        let category: String
        let phoneNumber: String
        let email: String
        let address: String
        let hours: String
        let isEmergency: Bool
        let notes: String
        let createdAt: Date
    }

    static func exportJSON(dogs: [Dog], contacts: [CareContact]) throws -> Data {
        let payload = BackupPayload(
            schemaVersion: 1,
            appName: "PawPulse",
            exportedAt: Date(),
            dogs: dogs
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map(mapDog),
            contacts: contacts
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map(mapContact)
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    static func writeTemporaryBackupFile(dogs: [Dog], contacts: [CareContact]) throws -> URL {
        let data = try exportJSON(dogs: dogs, contacts: contacts)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        let timestamp = formatter.string(from: Date())
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PawPulse_Backup_\(timestamp).json")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    private static func mapDog(_ dog: Dog) -> DogDTO {
        DogDTO(
            id: dog.id,
            name: dog.name,
            breed: dog.breed,
            sex: dog.sex.rawValue,
            isSpayedOrNeutered: dog.isSpayedOrNeutered,
            birthDate: dog.birthDate,
            adoptionDate: dog.adoptionDate,
            microchipNumber: dog.microchipNumber,
            insuranceProvider: dog.insuranceProvider,
            insurancePolicyNumber: dog.insurancePolicyNumber,
            targetMinWeightKg: dog.targetMinWeightKg,
            targetMaxWeightKg: dog.targetMaxWeightKg,
            accentColor: dog.accentColor.rawValue,
            notes: dog.notes,
            createdAt: dog.createdAt,
            updatedAt: dog.updatedAt,
            photoBase64: dog.photoData?.base64EncodedString(),
            medications: (dog.medications ?? [])
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map(mapMedication),
            vetVisits: dog.sortedVetVisits.map(mapVetVisit),
            vaccinations: dog.sortedVaccinations.map(mapVaccination),
            dailyLogs: (dog.dailyLogs ?? [])
                .sorted { $0.timestamp > $1.timestamp }
                .map(mapDailyLog),
            weightEntries: dog.sortedWeightEntries.map(mapWeightEntry),
            allergies: (dog.allergies ?? [])
                .sorted { $0.allergen.localizedCaseInsensitiveCompare($1.allergen) == .orderedAscending }
                .map(mapAllergy),
            symptoms: (dog.symptoms ?? [])
                .sorted { $0.date > $1.date }
                .map(mapSymptom)
        )
    }

    private static func mapMedication(_ medication: Medication) -> MedicationDTO {
        MedicationDTO(
            id: medication.id,
            name: medication.name,
            category: medication.category.rawValue,
            dosage: medication.dosage,
            frequency: medication.frequency.rawValue,
            instructions: medication.instructions,
            startDate: medication.startDate,
            endDate: medication.endDate,
            isActive: medication.isActive,
            reminderEnabled: medication.reminderEnabled,
            reminderHour: medication.reminderHour,
            reminderMinute: medication.reminderMinute,
            secondReminderHour: medication.secondReminderHour,
            secondReminderMinute: medication.secondReminderMinute,
            prescribedBy: medication.prescribedBy,
            refillDate: medication.refillDate,
            createdAt: medication.createdAt,
            doseLogs: medication.sortedDoseLogs.map { log in
                MedicationDoseLogDTO(
                    id: log.id,
                    administeredAt: log.administeredAt,
                    loggedBy: log.loggedBy,
                    notes: log.notes
                )
            }
        )
    }

    private static func mapVetVisit(_ visit: VetVisit) -> VetVisitDTO {
        VetVisitDTO(
            id: visit.id,
            date: visit.date,
            clinicName: visit.clinicName,
            veterinarianName: visit.veterinarianName,
            visitType: visit.visitType.rawValue,
            reason: visit.reason,
            diagnosis: visit.diagnosis,
            treatmentSummary: visit.treatmentSummary,
            costAmount: visit.costAmount,
            followUpDate: visit.followUpDate,
            notes: visit.notes,
            createdAt: visit.createdAt
        )
    }

    private static func mapVaccination(_ vaccination: Vaccination) -> VaccinationDTO {
        VaccinationDTO(
            id: vaccination.id,
            vaccineName: vaccination.vaccineName,
            dateAdministered: vaccination.dateAdministered,
            nextDueDate: vaccination.nextDueDate,
            clinicName: vaccination.clinicName,
            lotNumber: vaccination.lotNumber,
            reminderEnabled: vaccination.reminderEnabled,
            notes: vaccination.notes,
            createdAt: vaccination.createdAt
        )
    }

    private static func mapDailyLog(_ log: DailyCareLog) -> DailyCareLogDTO {
        DailyCareLogDTO(
            id: log.id,
            type: log.type.rawValue,
            timestamp: log.timestamp,
            title: log.title,
            detailValue: log.detailValue,
            durationMinutes: log.durationMinutes,
            rating: log.rating,
            stoolQuality: log.stoolQuality?.rawValue,
            quantityValue: log.quantityValue,
            quantityUnit: log.quantityUnit?.rawValue,
            appetitePercent: log.appetitePercent,
            notes: log.notes,
            loggedBy: log.loggedBy
        )
    }

    private static func mapWeightEntry(_ entry: WeightEntry) -> WeightEntryDTO {
        WeightEntryDTO(
            id: entry.id,
            date: entry.date,
            weightKg: entry.weightKg,
            notes: entry.notes,
            loggedBy: entry.loggedBy
        )
    }

    private static func mapAllergy(_ allergy: Allergy) -> AllergyDTO {
        AllergyDTO(
            id: allergy.id,
            allergen: allergy.allergen,
            category: allergy.category.rawValue,
            severity: allergy.severity.rawValue,
            reactionNotes: allergy.reactionNotes,
            discoveredDate: allergy.discoveredDate
        )
    }

    private static func mapSymptom(_ symptom: SymptomEntry) -> SymptomEntryDTO {
        SymptomEntryDTO(
            id: symptom.id,
            date: symptom.date,
            symptomName: symptom.symptomName,
            severity: symptom.severity.rawValue,
            isResolved: symptom.isResolved,
            resolvedDate: symptom.resolvedDate,
            notes: symptom.notes,
            loggedBy: symptom.loggedBy
        )
    }

    private static func mapContact(_ contact: CareContact) -> CareContactDTO {
        CareContactDTO(
            id: contact.id,
            name: contact.name,
            organization: contact.organization,
            category: contact.category.rawValue,
            phoneNumber: contact.phoneNumber,
            email: contact.email,
            address: contact.address,
            hours: contact.hours,
            isEmergency: contact.isEmergency,
            notes: contact.notes,
            createdAt: contact.createdAt
        )
    }
}
