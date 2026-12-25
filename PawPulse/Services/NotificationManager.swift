import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class NotificationManager {
    static let shared = NotificationManager()

    var authorizationStatus: UNAuthorizationStatus = .notDetermined

    @ObservationIgnored
    private let center = UNUserNotificationCenter.current()

    private init() {}

    func refreshAuthorizationStatus() async {
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            return granted
        } catch {
            await refreshAuthorizationStatus()
            return false
        }
    }

    func scheduleMedicationReminders(for medication: Medication) {
        cancelMedicationReminders(for: medication.id)

        guard medication.isActive,
              medication.reminderEnabled,
              medication.frequency != .asNeeded else {
            return
        }

        let calendar = Calendar.current
        let now = Date()
        if let endDate = medication.endDate,
           calendar.startOfDay(for: endDate) < calendar.startOfDay(for: now) {
            return
        }

        let medID = medication.id.uuidString
        let dogName = medication.dog?.name ?? "Your dog"
        let trimmedDosage = medication.dosage.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseBody = trimmedDosage.isEmpty
            ? "Time for \(medication.name)."
            : "Time to give \(trimmedDosage)."

        let primaryHour = clampedHour(medication.reminderHour)
        let primaryMinute = clampedMinute(medication.reminderMinute)

        let makeContent: (String) -> UNMutableNotificationContent = { suffix in
            let content = UNMutableNotificationContent()
            content.title = "\(dogName): \(medication.name)"
            content.body = suffix.isEmpty ? baseBody : "\(baseBody) \(suffix)"
            content.sound = .default
            content.categoryIdentifier = "PAWPULSE_MEDICATION"
            content.userInfo = [
                "medicationID": medID,
                "dogID": medication.dog?.id.uuidString ?? ""
            ]
            return content
        }

        switch medication.frequency {
        case .onceDaily:
            let components = DateComponents(hour: primaryHour, minute: primaryMinute)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: "pawpulse.med.\(medID).primary",
                content: makeContent(""),
                trigger: trigger
            )
            center.add(request) { _ in }

        case .twiceDaily:
            let primaryComponents = DateComponents(hour: primaryHour, minute: primaryMinute)
            let primaryTrigger = UNCalendarNotificationTrigger(dateMatching: primaryComponents, repeats: true)
            center.add(
                UNNotificationRequest(
                    identifier: "pawpulse.med.\(medID).primary",
                    content: makeContent("Morning / 1st dose."),
                    trigger: primaryTrigger
                )
            ) { _ in }

            let secondHour = clampedHour(medication.secondReminderHour ?? ((primaryHour + 12) % 24))
            let secondMinute = clampedMinute(medication.secondReminderMinute ?? primaryMinute)
            let secondComponents = DateComponents(hour: secondHour, minute: secondMinute)
            let secondTrigger = UNCalendarNotificationTrigger(dateMatching: secondComponents, repeats: true)
            center.add(
                UNNotificationRequest(
                    identifier: "pawpulse.med.\(medID).secondary",
                    content: makeContent("Evening / 2nd dose."),
                    trigger: secondTrigger
                )
            ) { _ in }

        case .everyOtherDay:
            let anchor = medication.nextDueDate ?? medication.startDate
            scheduleIntervalSeries(
                prefix: "pawpulse.med.\(medID).eod",
                startDate: anchor,
                dayInterval: 2,
                count: 10,
                hour: primaryHour,
                minute: primaryMinute,
                endDate: medication.endDate,
                content: makeContent("")
            )

        case .weekly:
            let anchor = medication.nextDueDate ?? medication.startDate
            let weekday = calendar.component(.weekday, from: anchor)
            let components = DateComponents(hour: primaryHour, minute: primaryMinute, weekday: weekday)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(
                UNNotificationRequest(
                    identifier: "pawpulse.med.\(medID).primary",
                    content: makeContent("Weekly dose."),
                    trigger: trigger
                )
            ) { _ in }

        case .monthly:
            let anchor = medication.nextDueDate ?? medication.startDate
            // Clamp to day 28 so monthly preventatives still fire in February.
            let day = min(28, max(1, calendar.component(.day, from: anchor)))
            let components = DateComponents(day: day, hour: primaryHour, minute: primaryMinute)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(
                UNNotificationRequest(
                    identifier: "pawpulse.med.\(medID).primary",
                    content: makeContent("Monthly preventative."),
                    trigger: trigger
                )
            ) { _ in }

        case .quarterly:
            let anchor = medication.nextDueDate ?? medication.startDate
            scheduleMonthlyStepSeries(
                prefix: "pawpulse.med.\(medID).q",
                startDate: anchor,
                monthStep: 3,
                count: 4,
                hour: primaryHour,
                minute: primaryMinute,
                endDate: medication.endDate,
                content: makeContent("Quarterly dose.")
            )

        case .asNeeded:
            break
        }
    }

    func cancelMedicationReminders(for medicationID: UUID) {
        let medID = medicationID.uuidString
        var identifiers: [String] = [
            "pawpulse.med.\(medID).primary",
            "pawpulse.med.\(medID).secondary"
        ]
        for index in 0..<16 {
            identifiers.append("pawpulse.med.\(medID).eod.\(index)")
        }
        for index in 0..<8 {
            identifiers.append("pawpulse.med.\(medID).q.\(index)")
        }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func scheduleVaccinationReminder(for vaccination: Vaccination) {
        cancelVaccinationReminder(for: vaccination.id)

        guard vaccination.reminderEnabled, let nextDueDate = vaccination.nextDueDate else {
            return
        }

        let calendar = Calendar.current
        let now = Date()
        let dogName = vaccination.dog?.name ?? "Your dog"
        let dueText = nextDueDate.formatted(date: .abbreviated, time: .omitted)
        let vaxID = vaccination.id.uuidString

        let offsets: [(daysBefore: Int, suffix: String, titleDetail: String, bodyText: String)] = [
            (
                14,
                "14d",
                "Due in 2 Weeks",
                "\(vaccination.vaccineName) renewal is due on \(dueText). Consider scheduling a vet visit."
            ),
            (
                1,
                "1d",
                "Due Tomorrow",
                "\(vaccination.vaccineName) renewal is due on \(dueText)."
            )
        ]

        for offset in offsets {
            guard let alertDay = calendar.date(byAdding: .day, value: -offset.daysBefore, to: nextDueDate),
                  let fireDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: alertDay),
                  fireDate > now else {
                continue
            }

            let content = UNMutableNotificationContent()
            content.title = "\(dogName): \(vaccination.vaccineName) \(offset.titleDetail)"
            content.body = offset.bodyText
            content.sound = .default
            content.categoryIdentifier = "PAWPULSE_VACCINATION"
            content.userInfo = [
                "vaccinationID": vaxID,
                "dogID": vaccination.dog?.id.uuidString ?? ""
            ]

            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: "pawpulse.vax.\(vaxID).\(offset.suffix)",
                content: content,
                trigger: trigger
            )
            center.add(request) { _ in }
        }
    }

    func cancelVaccinationReminder(for vaccinationID: UUID) {
        let vaxID = vaccinationID.uuidString
        center.removePendingNotificationRequests(withIdentifiers: [
            "pawpulse.vax.\(vaxID).14d",
            "pawpulse.vax.\(vaxID).1d"
        ])
    }

    func rescheduleAll(dogs: [Dog]) {
        center.removeAllPendingNotificationRequests()
        for dog in dogs {
            for medication in dog.medications ?? [] {
                scheduleMedicationReminders(for: medication)
            }
            for vaccination in dog.vaccinations ?? [] {
                scheduleVaccinationReminder(for: vaccination)
            }
        }
    }

    private func scheduleIntervalSeries(
        prefix: String,
        startDate: Date,
        dayInterval: Int,
        count: Int,
        hour: Int,
        minute: Int,
        endDate: Date?,
        content: UNMutableNotificationContent
    ) {
        let calendar = Calendar.current
        let now = Date()
        var candidate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: startDate) ?? startDate

        while candidate <= now {
            guard let next = calendar.date(byAdding: .day, value: dayInterval, to: candidate) else { return }
            candidate = next
        }

        for index in 0..<count {
            if let endDate, calendar.startOfDay(for: candidate) > calendar.startOfDay(for: endDate) {
                break
            }
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: candidate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            center.add(
                UNNotificationRequest(
                    identifier: "\(prefix).\(index)",
                    content: content,
                    trigger: trigger
                )
            ) { _ in }

            guard let next = calendar.date(byAdding: .day, value: dayInterval, to: candidate) else { break }
            candidate = next
        }
    }

    private func scheduleMonthlyStepSeries(
        prefix: String,
        startDate: Date,
        monthStep: Int,
        count: Int,
        hour: Int,
        minute: Int,
        endDate: Date?,
        content: UNMutableNotificationContent
    ) {
        let calendar = Calendar.current
        let now = Date()
        var candidate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: startDate) ?? startDate

        while candidate <= now {
            guard let next = calendar.date(byAdding: .month, value: monthStep, to: candidate) else { return }
            candidate = next
        }

        for index in 0..<count {
            if let endDate, calendar.startOfDay(for: candidate) > calendar.startOfDay(for: endDate) {
                break
            }
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: candidate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            center.add(
                UNNotificationRequest(
                    identifier: "\(prefix).\(index)",
                    content: content,
                    trigger: trigger
                )
            ) { _ in }

            guard let next = calendar.date(byAdding: .month, value: monthStep, to: candidate) else { break }
            candidate = next
        }
    }

    private func clampedHour(_ value: Int) -> Int {
        min(23, max(0, value))
    }

    private func clampedMinute(_ value: Int) -> Int {
        min(59, max(0, value))
    }
}
