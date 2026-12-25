import Foundation
import SwiftData
import XCTest
@testable import PawPulse

final class PawPulseModelTests: XCTestCase {

    // MARK: - WeightUnit

    func testWeightUnitRoundTripConversions() {
        let samplesKg: [Double] = [0.5, 4.2, 12.5, 28.0, 45.3]
        for kg in samplesKg {
            let lbs = WeightUnit.lbs.convertFromKg(kg)
            let roundTrip = WeightUnit.lbs.convertToKg(lbs)
            XCTAssertEqual(roundTrip, kg, accuracy: 0.0001)
            XCTAssertGreaterThan(lbs, kg)

            XCTAssertEqual(WeightUnit.kg.convertFromKg(kg), kg, accuracy: 0.0001)
            XCTAssertEqual(WeightUnit.kg.convertToKg(kg), kg, accuracy: 0.0001)
        }

        XCTAssertTrue(WeightUnit.lbs.formatted(10.0).hasSuffix("lbs"))
        XCTAssertTrue(WeightUnit.kg.formatted(10.0).hasSuffix("kg"))
    }

    // MARK: - Dog Age & Computed Properties

    func testDogAgeDescription() {
        let calendar = Calendar.current
        let today = Date()

        let oneMonthOld = Dog(
            name: "Pip",
            birthDate: calendar.date(byAdding: .month, value: -1, to: today)!
        )
        XCTAssertEqual(oneMonthOld.ageDescription, "1 month")

        let sixMonthsOld = Dog(
            name: "Bean",
            birthDate: calendar.date(byAdding: .month, value: -6, to: today)!
        )
        XCTAssertEqual(sixMonthsOld.ageDescription, "6 months")

        let oneYearOld = Dog(
            name: "Max",
            birthDate: calendar.date(byAdding: .year, value: -1, to: today)!
        )
        XCTAssertEqual(oneYearOld.ageDescription, "1 yr")

        let threeYearsOld = Dog(
            name: "Bella",
            birthDate: calendar.date(byAdding: .year, value: -3, to: today)!
        )
        XCTAssertEqual(threeYearsOld.ageDescription, "3 yrs")

        let mixedAgeDate = calendar.date(byAdding: .month, value: -29, to: today)!
        let mixedAgeDog = Dog(name: "Milo", birthDate: mixedAgeDate)
        XCTAssertEqual(mixedAgeDog.ageDescription, "2 yr 5 mo")
    }

    func testDogOverdueAndDueTodayMedications() {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: todayStart)!

        let dog = Dog(name: "Luna")

        let overdueMed = Medication(
            name: "Rimadyl",
            dosage: "50 mg",
            frequency: .onceDaily,
            startDate: threeDaysAgo,
            dog: dog
        )
        let dueTodayMed = Medication(
            name: "Zyrtec",
            dosage: "10 mg",
            frequency: .onceDaily,
            startDate: todayStart,
            dog: dog
        )
        let completedMed = Medication(
            name: "Probiotic",
            dosage: "1 chew",
            frequency: .onceDaily,
            startDate: threeDaysAgo,
            dog: dog
        )
        completedMed.doseLogs = [MedicationDoseLog(administeredAt: Date(), medication: completedMed)]

        let inactiveMed = Medication(
            name: "Old Med",
            dosage: "5 mg",
            frequency: .onceDaily,
            startDate: threeDaysAgo,
            isActive: false,
            dog: dog
        )

        dog.medications = [overdueMed, dueTodayMed, completedMed, inactiveMed]

        XCTAssertEqual(dog.activeMedications.count, 3)
        XCTAssertEqual(dog.overdueMedications.map(\.name), ["Rimadyl"])
        XCTAssertEqual(Set(dog.dueTodayMedications.map(\.name)), Set(["Rimadyl", "Zyrtec"]))
    }

    // MARK: - Medication Logic

    func testTwiceDailyMedicationCompletion() {
        let dog = Dog(name: "Milo")
        let med = Medication(
            name: "Apoquel",
            dosage: "16 mg",
            frequency: .twiceDaily,
            startDate: Date(),
            dog: dog
        )

        XCTAssertEqual(med.dosesGivenToday, 0)
        XCTAssertFalse(med.isCompletedToday)
        XCTAssertTrue(med.isDueToday)
        XCTAssertFalse(med.isOverdue)

        med.doseLogs = [MedicationDoseLog(administeredAt: Date(), medication: med)]
        XCTAssertEqual(med.dosesGivenToday, 1)
        XCTAssertFalse(med.isCompletedToday)
        XCTAssertTrue(med.isDueToday)

        med.doseLogs?.append(MedicationDoseLog(administeredAt: Date(), medication: med))
        XCTAssertEqual(med.dosesGivenToday, 2)
        XCTAssertTrue(med.isCompletedToday)
        XCTAssertFalse(med.isDueToday)
        XCTAssertFalse(med.isOverdue)
    }

    func testMedicationOverdueCalculation() {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: todayStart)!
        let tenDaysAgo = calendar.date(byAdding: .day, value: -10, to: todayStart)!

        let onceDailyMissed = Medication(
            name: "Antibiotic",
            dosage: "250 mg",
            frequency: .onceDaily,
            startDate: tenDaysAgo
        )
        onceDailyMissed.doseLogs = [MedicationDoseLog(administeredAt: twoDaysAgo, medication: onceDailyMissed)]
        XCTAssertTrue(onceDailyMissed.isOverdue)
        XCTAssertTrue(onceDailyMissed.isDueToday)
        XCTAssertFalse(onceDailyMissed.isCompletedToday)

        let weeklyOverdue = Medication(
            name: "Omega Weekly",
            dosage: "1 capsule",
            frequency: .weekly,
            startDate: tenDaysAgo
        )
        weeklyOverdue.doseLogs = [MedicationDoseLog(administeredAt: tenDaysAgo, medication: weeklyOverdue)]
        XCTAssertTrue(weeklyOverdue.isOverdue)

        let asNeeded = Medication(
            name: "Trazodone",
            dosage: "100 mg",
            frequency: .asNeeded,
            startDate: tenDaysAgo
        )
        XCTAssertNil(asNeeded.nextDueDate)
        XCTAssertFalse(asNeeded.isOverdue)
        XCTAssertFalse(asNeeded.isDueToday)
        XCTAssertFalse(asNeeded.isCompletedToday)
    }

    // MARK: - Vaccination Status

    func testVaccinationStatuses() {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())

        let upToDate = Vaccination(
            vaccineName: "Rabies",
            dateAdministered: todayStart,
            nextDueDate: calendar.date(byAdding: .day, value: 90, to: todayStart)
        )
        let dueSoon = Vaccination(
            vaccineName: "Bordetella",
            dateAdministered: calendar.date(byAdding: .year, value: -1, to: todayStart)!,
            nextDueDate: calendar.date(byAdding: .day, value: 14, to: todayStart)
        )
        let overdue = Vaccination(
            vaccineName: "DHPP",
            dateAdministered: calendar.date(byAdding: .year, value: -1, to: todayStart)!,
            nextDueDate: calendar.date(byAdding: .day, value: -5, to: todayStart)
        )
        let noExpiry = Vaccination(
            vaccineName: "Titer Check",
            dateAdministered: todayStart,
            nextDueDate: nil
        )

        XCTAssertEqual(upToDate.status, .upToDate)
        XCTAssertEqual(dueSoon.status, .dueSoon)
        XCTAssertEqual(overdue.status, .overdue)
        XCTAssertEqual(noExpiry.status, .noExpiry)
    }

    // MARK: - Persistence & SampleDataSeeder

    @MainActor
    func testInMemoryPersistenceAndSampleDataSeeder() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext

        SampleDataSeeder.seedDemoDataIfEmpty(context: context)
        let seededDogs = try context.fetch(FetchDescriptor<Dog>())
        let seededContacts = try context.fetch(FetchDescriptor<CareContact>())

        XCTAssertFalse(seededDogs.isEmpty, "Seeder should populate demo dogs on an empty store")
        XCTAssertFalse(seededContacts.isEmpty, "Seeder should populate care contacts on an empty store")

        let countAfterFirstSeed = seededDogs.count
        SampleDataSeeder.seedDemoDataIfEmpty(context: context)
        let dogsAfterSecondSeed = try context.fetch(FetchDescriptor<Dog>())
        XCTAssertEqual(
            dogsAfterSecondSeed.count,
            countAfterFirstSeed,
            "seedDemoDataIfEmpty must be idempotent"
        )
    }

    // MARK: - PDF Generation

    @MainActor
    func testHealthReportPDFGeneratorProducesValidPDFData() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        SampleDataSeeder.loadDemoPack(context: context)

        let dogs = try context.fetch(FetchDescriptor<Dog>())
        let contacts = try context.fetch(FetchDescriptor<CareContact>())
        let dog = try XCTUnwrap(dogs.first)

        let pdfData = HealthReportPDFGenerator.generatePDF(
            for: dog,
            contacts: contacts,
            weightUnit: .lbs
        )

        XCTAssertGreaterThan(pdfData.count, 500, "Generated PDF should be non-trivial in size")
        let header = String(decoding: pdfData.prefix(4), as: UTF8.self)
        XCTAssertEqual(header, "%PDF", "Generated data must start with %PDF magic header")
    }

    // MARK: - JSON Backup

    func testDataBackupServiceJSONRoundTripValidity() throws {
        let dog = Dog(
            name: "Milo",
            breed: "Golden Retriever",
            sex: .male,
            isSpayedOrNeutered: true,
            microchipNumber: "985112000123456"
        )
        let contact = CareContact(
            name: "Dr. Rivera",
            organization: "Harbor Vet Clinic",
            category: .primaryVet,
            phoneNumber: "(555) 123-4567"
        )
        XCTAssertEqual(contact.cleanPhoneURL?.absoluteString, "tel://5551234567")

        let jsonData = try DataBackupService.exportJSON(dogs: [dog], contacts: [contact])
        XCTAssertFalse(jsonData.isEmpty)

        let parsed = try JSONSerialization.jsonObject(with: jsonData)
        XCTAssertNotNil(parsed as? [String: Any])

        let jsonText = try XCTUnwrap(String(data: jsonData, encoding: .utf8))
        XCTAssertTrue(jsonText.contains("Milo"))
        XCTAssertTrue(jsonText.contains("Harbor Vet Clinic"))
    }
}
