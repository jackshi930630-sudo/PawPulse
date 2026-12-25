import Foundation
import SwiftData

enum SampleDataSeeder {
    @MainActor
    static func seedDemoDataIfEmpty(context: ModelContext) {
        let dogCount = (try? context.fetchCount(FetchDescriptor<Dog>())) ?? 0
        guard dogCount == 0 else { return }
        loadDemoPack(context: context)
    }

    @MainActor
    static func loadDemoPack(context: ModelContext) {
        let calendar = Calendar.current
        let now = Date()

        func daysAgo(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: -days, to: now) ?? now
        }

        func monthsAgo(_ months: Int) -> Date {
            calendar.date(byAdding: .month, value: -months, to: now) ?? now
        }

        func daysFromNow(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: days, to: now) ?? now
        }

        func monthsFromNow(_ months: Int) -> Date {
            calendar.date(byAdding: .month, value: months, to: now) ?? now
        }

        func todayAt(hour: Int, minute: Int) -> Date {
            let candidate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now
            return min(candidate, now)
        }

        func dateOn(daysAgo offset: Int, hour: Int, minute: Int) -> Date {
            let dayStart = calendar.startOfDay(for: now)
            let shifted = calendar.date(byAdding: .day, value: -offset, to: dayStart) ?? now
            let candidate = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: shifted) ?? shifted
            return offset == 0 ? min(candidate, now) : candidate
        }

        var rng = WellnessMath.SplitMix64(seed: 20261225)
        let existingDogs = (try? context.fetch(FetchDescriptor<Dog>())) ?? []
        let existingContacts = (try? context.fetch(FetchDescriptor<CareContact>())) ?? []

        // MARK: - Milo (Golden Retriever)
        let miloMicrochip = "985112014832910"
        if !existingDogs.contains(where: { $0.microchipNumber == miloMicrochip && $0.name == "Milo" }) {
            let miloBirth = calendar.date(byAdding: .month, value: -50, to: now) ?? now
            let milo = Dog(
                name: "Milo",
                breed: "Golden Retriever",
                sex: .male,
                isSpayedOrNeutered: true,
                birthDate: miloBirth,
                adoptionDate: calendar.date(byAdding: .month, value: -47, to: now),
                microchipNumber: miloMicrochip,
                insuranceProvider: "Trupanion",
                insurancePolicyNumber: "TP-8492014-GR",
                targetMinWeightKg: 29.0,
                targetMaxWeightKg: 33.0,
                accentColor: .amber,
                notes: "Loves swimming and tennis balls. Sensitive stomach with poultry — stick to salmon and sweet potato treats."
            )
            context.insert(milo)

            // 6 weight entries over 6 months
            let miloWeights: [(Int, Double, String)] = [
                (155, 31.8, "Late summer check-in"),
                (125, 31.4, "After increasing morning walks"),
                (95, 31.1, "Clinic scale"),
                (64, 30.9, "Steady healthy frame"),
                (32, 31.2, "Holiday treats week"),
                (3, 30.7, "Ideal target range")
            ]
            for (days, kg, note) in miloWeights {
                let entry = WeightEntry(
                    date: daysAgo(days),
                    weightKg: kg,
                    notes: note,
                    loggedBy: "Me"
                )
                context.insert(entry)
                entry.dog = milo
            }

            // Medications & Dose Logs
            let heartgard = Medication(
                name: "Heartgard Plus",
                category: .heartworm,
                dosage: "1 chew (51–100 lbs)",
                frequency: .monthly,
                instructions: "Give monthly with food. Make sure chew is fully swallowed.",
                startDate: monthsAgo(12),
                isActive: true,
                reminderEnabled: true,
                reminderHour: 9,
                reminderMinute: 0,
                prescribedBy: "Dr. Sarah Chen",
                refillDate: daysFromNow(60)
            )
            context.insert(heartgard)
            heartgard.dog = milo
            let heartgardDose1 = MedicationDoseLog(
                administeredAt: daysAgo(18),
                loggedBy: "Me",
                notes: "Given with evening kibble."
            )
            context.insert(heartgardDose1)
            heartgardDose1.medication = heartgard
            let heartgardDose2 = MedicationDoseLog(
                administeredAt: daysAgo(48),
                loggedBy: "Alex",
                notes: "No issues."
            )
            context.insert(heartgardDose2)
            heartgardDose2.medication = heartgard

            let apoquel = Medication(
                name: "Apoquel",
                category: .prescription,
                dosage: "16 mg tablet",
                frequency: .onceDaily,
                instructions: "Give in the morning with breakfast for seasonal itching.",
                startDate: monthsAgo(6),
                isActive: true,
                reminderEnabled: true,
                reminderHour: 8,
                reminderMinute: 0,
                prescribedBy: "Dr. Sarah Chen",
                refillDate: daysFromNow(14)
            )
            context.insert(apoquel)
            apoquel.dog = milo
            for offset in 1...44 {
                let doseLog = MedicationDoseLog(
                    administeredAt: dateOn(daysAgo: offset, hour: 8, minute: 5),
                    loggedBy: offset % 3 == 0 ? "Alex" : "Me",
                    notes: offset == 1 ? "Taken easily with breakfast." : ""
                )
                context.insert(doseLog)
                doseLog.medication = apoquel
            }

            let fishOil = Medication(
                name: "Omega-3 Fish Oil",
                category: .supplement,
                dosage: "2 pumps",
                frequency: .onceDaily,
                instructions: "Drizzle over meal for skin, ears, and coat support.",
                startDate: monthsAgo(4),
                isActive: true,
                reminderEnabled: true,
                reminderHour: 18,
                reminderMinute: 0,
                prescribedBy: "Dr. Sarah Chen"
            )
            context.insert(fishOil)
            fishOil.dog = milo
            for offset in 0...44 {
                let doseLog = MedicationDoseLog(
                    administeredAt: offset == 0 ? todayAt(hour: 7, minute: 35) : dateOn(daysAgo: offset, hour: 18, minute: 10),
                    loggedBy: "Me",
                    notes: offset == 0 ? "Mixed into salmon kibble." : ""
                )
                context.insert(doseLog)
                doseLog.medication = fishOil
            }

            // Vaccinations
            let miloVaccines: [Vaccination] = [
                Vaccination(
                    vaccineName: "Rabies (3-Year)",
                    dateAdministered: monthsAgo(11),
                    nextDueDate: monthsFromNow(25),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "RAB-2025-4412",
                    reminderEnabled: true,
                    notes: "3-year certificate on file."
                ),
                Vaccination(
                    vaccineName: "DHPP",
                    dateAdministered: monthsAgo(8),
                    nextDueDate: monthsFromNow(4),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "DHPP-2026-0891",
                    reminderEnabled: true
                ),
                Vaccination(
                    vaccineName: "Bordetella",
                    dateAdministered: daysAgo(353),
                    nextDueDate: daysFromNow(12),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "BORD-2025-7740",
                    reminderEnabled: true,
                    notes: "Required for boarding and daycare."
                )
            ]
            miloVaccines.forEach {
                context.insert($0)
                $0.dog = milo
            }

            // Vet Visits
            let miloWellnessVisit = VetVisit(
                date: monthsAgo(8),
                clinicName: "Oakwood Veterinary Clinic",
                veterinarianName: "Dr. Sarah Chen",
                visitType: .wellness,
                reason: "Annual exam and DHPP booster",
                diagnosis: "Healthy adult weight, clear lungs, clean coat",
                treatmentSummary: "DHPP booster administered; routine blood panel normal.",
                costAmount: 245.00,
                followUpDate: monthsFromNow(4),
                notes: "Dentition looks good; continue brushing twice weekly."
            )
            context.insert(miloWellnessVisit)
            miloWellnessVisit.dog = milo
            let miloSickVisit = VetVisit(
                date: daysAgo(21),
                clinicName: "Oakwood Veterinary Clinic",
                veterinarianName: "Dr. Sarah Chen",
                visitType: .sickVisit,
                reason: "Ear scratching and mild head shaking",
                diagnosis: "Mild allergic otitis externa",
                treatmentSummary: "Gentle ear flush performed. Continue daily Apoquel and avoid chicken treats.",
                costAmount: 138.50,
                notes: "Recheck if redness worsens or discharge appears."
            )
            context.insert(miloSickVisit)
            miloSickVisit.dog = milo

            // Allergy & Symptom
            let miloAllergy = Allergy(
                allergen: "Chicken",
                category: .food,
                severity: .moderate,
                reactionNotes: "Triggers itchy ears, paw licking, and occasional soft stool within 24 hours.",
                discoveredDate: monthsAgo(22)
            )
            context.insert(miloAllergy)
            miloAllergy.dog = milo
            let miloSymptom = SymptomEntry(
                date: daysAgo(2),
                symptomName: "Mild itchy ears",
                severity: .mild,
                isResolved: false,
                notes: "Slight redness in left ear flap after park walk; monitoring closely.",
                loggedBy: "Me"
            )
            context.insert(miloSymptom)
            miloSymptom.dog = milo

            // 45 days of healthy, consistent Daily Care Logs (normal baseline & current day)
            for offset in stride(from: 44, through: 1, by: -1) {
                let amAppetite = rng.nextInt(in: 92...100)
                let pmAppetite = rng.nextInt(in: 90...100)
                let amWater = Double(rng.nextInt(in: 600...760))
                let pmWater = Double(rng.nextInt(in: 540...700))
                let amWalk = rng.nextInt(in: 28...40)
                let pmWalk = rng.nextInt(in: 18...28)
                let energy = rng.nextInt(in: 4...5)
                let pmStool: StoolQuality = rng.nextUnitDouble() < 0.05 ? .soft : .normal
                let caregiver = offset % 4 == 0 ? "Alex" : "Me"

                let dayEntries: [DailyCareLog] = [
                    DailyCareLog(
                        type: .meal,
                        timestamp: dateOn(daysAgo: offset, hour: 7, minute: 30),
                        title: "Breakfast",
                        detailValue: "150 g salmon kibble",
                        rating: 5,
                        quantityValue: 150,
                        quantityUnit: .grams,
                        appetitePercent: amAppetite,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .meal,
                        timestamp: dateOn(daysAgo: offset, hour: 18, minute: 0),
                        title: "Dinner",
                        detailValue: "150 g salmon kibble",
                        rating: 5,
                        quantityValue: 150,
                        quantityUnit: .grams,
                        appetitePercent: pmAppetite,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .water,
                        timestamp: dateOn(daysAgo: offset, hour: 9, minute: 0),
                        title: "Morning Water",
                        detailValue: "\(Int(amWater)) ml",
                        quantityValue: amWater,
                        quantityUnit: .milliliters,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .water,
                        timestamp: dateOn(daysAgo: offset, hour: 19, minute: 15),
                        title: "Evening Water",
                        detailValue: "\(Int(pmWater)) ml",
                        quantityValue: pmWater,
                        quantityUnit: .milliliters,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .walk,
                        timestamp: dateOn(daysAgo: offset, hour: 8, minute: 15),
                        title: "Morning Park Loop",
                        detailValue: "\(amWalk) min brisk walk",
                        durationMinutes: amWalk,
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .walk,
                        timestamp: dateOn(daysAgo: offset, hour: 17, minute: 15),
                        title: "Evening Stroll",
                        detailValue: "\(pmWalk) min sniff walk",
                        durationMinutes: pmWalk,
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .mood,
                        timestamp: dateOn(daysAgo: offset, hour: 14, minute: 0),
                        title: "Daily Energy Check",
                        detailValue: energy == 5 ? "Energetic & happy" : "Calm & playful",
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .potty,
                        timestamp: dateOn(daysAgo: offset, hour: 8, minute: 25),
                        title: "Morning Potty",
                        stoolQuality: .normal,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .potty,
                        timestamp: dateOn(daysAgo: offset, hour: 17, minute: 30),
                        title: "Evening Potty",
                        stoolQuality: pmStool,
                        loggedBy: caregiver
                    )
                ]
                dayEntries.forEach {
                    context.insert($0)
                    $0.dog = milo
                }
            }

            // Today's Daily Care Logs (Milo is feeling like his usual self)
            let miloLogs: [DailyCareLog] = [
                DailyCareLog(
                    type: .meal,
                    timestamp: todayAt(hour: 7, minute: 30),
                    title: "Breakfast",
                    detailValue: "150 g salmon kibble",
                    rating: 5,
                    quantityValue: 150,
                    quantityUnit: .grams,
                    appetitePercent: 100,
                    notes: "Finished eagerly.",
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .meal,
                    timestamp: todayAt(hour: 12, minute: 15),
                    title: "Midday Meal",
                    detailValue: "150 g salmon kibble",
                    rating: 5,
                    quantityValue: 150,
                    quantityUnit: .grams,
                    appetitePercent: 95,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: todayAt(hour: 9, minute: 0),
                    title: "Fresh Water Bowl",
                    detailValue: "680 ml",
                    quantityValue: 680,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: todayAt(hour: 13, minute: 30),
                    title: "Refilled Water Bowl",
                    detailValue: "620 ml",
                    quantityValue: 620,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .walk,
                    timestamp: todayAt(hour: 8, minute: 15),
                    title: "Morning Park Loop",
                    detailValue: "2.1 mi sniff walk",
                    durationMinutes: 35,
                    rating: 5,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .walk,
                    timestamp: todayAt(hour: 14, minute: 30),
                    title: "Afternoon Walk",
                    detailValue: "1.2 mi neighborhood loop",
                    durationMinutes: 20,
                    rating: 5,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .mood,
                    timestamp: todayAt(hour: 13, minute: 0),
                    title: "Midday Energy Check",
                    detailValue: "Playful & eager",
                    rating: 5,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: todayAt(hour: 8, minute: 25),
                    title: "Morning Potty",
                    stoolQuality: .normal,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: todayAt(hour: 14, minute: 45),
                    title: "Afternoon Potty",
                    stoolQuality: .normal,
                    loggedBy: "Me"
                )
            ]
            miloLogs.forEach {
                context.insert($0)
                $0.dog = milo
            }
        }

        // MARK: - Luna (French Bulldog)
        let lunaMicrochip = "985112019442108"
        if !existingDogs.contains(where: { $0.microchipNumber == lunaMicrochip && $0.name == "Luna" }) {
            let lunaBirth = calendar.date(byAdding: .month, value: -27, to: now) ?? now
            let luna = Dog(
                name: "Luna",
                breed: "French Bulldog",
                sex: .female,
                isSpayedOrNeutered: true,
                birthDate: lunaBirth,
                adoptionDate: calendar.date(byAdding: .month, value: -24, to: now),
                microchipNumber: lunaMicrochip,
                insuranceProvider: "Healthy Paws",
                insurancePolicyNumber: "HP-339182-FB",
                targetMinWeightKg: 10.0,
                targetMaxWeightKg: 12.0,
                accentColor: .coral,
                notes: "Avoid vigorous exercise in heat above 80°F. Gently wipe facial folds each evening."
            )
            context.insert(luna)

            // 5 weight entries
            let lunaWeights: [(Int, Double, String)] = [
                (128, 10.6, "Early autumn check"),
                (96, 10.8, "Healthy muscle tone"),
                (62, 11.1, "Vet scale reading"),
                (31, 11.0, "Steady weight"),
                (4, 11.2, "Right inside target range")
            ]
            for (days, kg, note) in lunaWeights {
                let entry = WeightEntry(
                    date: daysAgo(days),
                    weightKg: kg,
                    notes: note,
                    loggedBy: "Me"
                )
                context.insert(entry)
                entry.dog = luna
            }

            // Monthly preventative
            let simparica = Medication(
                name: "Simparica Trio",
                category: .fleaTick,
                dosage: "1 chew (22.1–44 lbs)",
                frequency: .monthly,
                instructions: "Covers heartworm, fleas, ticks, and intestinal parasites. Give monthly.",
                startDate: monthsAgo(10),
                isActive: true,
                reminderEnabled: true,
                reminderHour: 9,
                reminderMinute: 30,
                prescribedBy: "Dr. Sarah Chen",
                refillDate: daysFromNow(45)
            )
            context.insert(simparica)
            simparica.dog = luna
            let simparicaDose = MedicationDoseLog(
                administeredAt: daysAgo(24),
                loggedBy: "Me",
                notes: "Ate straight from hand."
            )
            context.insert(simparicaDose)
            simparicaDose.medication = simparica

            // Vaccinations
            let lunaVaccines: [Vaccination] = [
                Vaccination(
                    vaccineName: "Rabies (1-Year)",
                    dateAdministered: monthsAgo(6),
                    nextDueDate: monthsFromNow(6),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "RAB-2026-1129",
                    reminderEnabled: true
                ),
                Vaccination(
                    vaccineName: "DHPP",
                    dateAdministered: monthsAgo(6),
                    nextDueDate: monthsFromNow(6),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "DHPP-2026-1180",
                    reminderEnabled: true
                ),
                Vaccination(
                    vaccineName: "Leptospirosis",
                    dateAdministered: monthsAgo(6),
                    nextDueDate: monthsFromNow(6),
                    clinicName: "Oakwood Veterinary Clinic",
                    lotNumber: "LEPTO-2026-2204",
                    reminderEnabled: true
                )
            ]
            lunaVaccines.forEach {
                context.insert($0)
                $0.dog = luna
            }

            // Recent Wellness Visit
            let lunaWellnessVisit = VetVisit(
                date: daysAgo(14),
                clinicName: "Oakwood Veterinary Clinic",
                veterinarianName: "Dr. Sarah Chen",
                visitType: .wellness,
                reason: "Routine wellness & airway check",
                diagnosis: "Clear breathing, healthy body condition score (5/9)",
                treatmentSummary: "Reviewed warm-weather safety and daily skin fold care.",
                costAmount: 165.00,
                followUpDate: monthsFromNow(6)
            )
            context.insert(lunaWellnessVisit)
            lunaWellnessVisit.dog = luna

            // Environmental Allergy
            let lunaAllergy = Allergy(
                allergen: "Grass & Tree Pollen",
                category: .environmental,
                severity: .mild,
                reactionNotes: "Watery eyes and paw licking during peak spring and fall pollen days. Wipe paws after walks.",
                discoveredDate: monthsAgo(12)
            )
            context.insert(lunaAllergy)
            lunaAllergy.dog = luna

            // Past sick episode (~20 days ago) so weak supervision has positive labels.
            let lunaSymptom = SymptomEntry(
                date: dateOn(daysAgo: 20, hour: 10, minute: 0),
                symptomName: "Vomiting",
                severity: .moderate,
                isResolved: true,
                resolvedDate: dateOn(daysAgo: 18, hour: 12, minute: 0),
                notes: "Resolved after bland diet and vet check.",
                loggedBy: "Me"
            )
            context.insert(lunaSymptom)
            lunaSymptom.dog = luna
            let lunaSickVisit = VetVisit(
                date: dateOn(daysAgo: 19, hour: 14, minute: 0),
                clinicName: "Oakwood Veterinary Clinic",
                veterinarianName: "Dr. Sarah Chen",
                visitType: .sickVisit,
                reason: "Vomiting and reduced appetite",
                diagnosis: "Mild acute gastroenteritis",
                treatmentSummary: "Anti-nausea support and 3-day bland diet. Recovered well.",
                costAmount: 142.00,
                notes: "Monitor hydration and stool consistency."
            )
            context.insert(lunaSickVisit)
            lunaSickVisit.dog = luna

            // 45 days of Daily Care Logs: steady baseline, past sick episode (days 22...20), gentle 2-day decline (days 1...0)
            for offset in stride(from: 44, through: 2, by: -1) {
                let isSickEpisode = (20...22).contains(offset)
                let amAppetite = isSickEpisode ? rng.nextInt(in: 45...60) : rng.nextInt(in: 85...100)
                let pmAppetite = isSickEpisode ? rng.nextInt(in: 45...65) : rng.nextInt(in: 82...100)
                let amWater = Double(isSickEpisode ? rng.nextInt(in: 190...240) : rng.nextInt(in: 260...320))
                let pmWater = Double(isSickEpisode ? rng.nextInt(in: 190...240) : rng.nextInt(in: 260...320))
                let amWalk = isSickEpisode ? rng.nextInt(in: 6...10) : rng.nextInt(in: 14...20)
                let pmWalk = isSickEpisode ? rng.nextInt(in: 4...8) : rng.nextInt(in: 10...18)
                let energy = isSickEpisode ? (offset == 22 ? 3 : 2) : rng.nextInt(in: 3...5)
                let pmStool: StoolQuality = (offset == 21) ? .loose : (rng.nextUnitDouble() < 0.05 ? .soft : .normal)
                let caregiver = offset % 5 == 0 ? "Alex" : "Me"

                let dayEntries: [DailyCareLog] = [
                    DailyCareLog(
                        type: .meal,
                        timestamp: dateOn(daysAgo: offset, hour: 7, minute: 45),
                        title: "Breakfast",
                        detailValue: "75 g lamb & rice kibble",
                        rating: isSickEpisode ? 3 : 5,
                        quantityValue: 75,
                        quantityUnit: .grams,
                        appetitePercent: amAppetite,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .meal,
                        timestamp: dateOn(daysAgo: offset, hour: 18, minute: 15),
                        title: "Dinner",
                        detailValue: "75 g lamb & rice kibble",
                        rating: isSickEpisode ? 3 : 5,
                        quantityValue: 75,
                        quantityUnit: .grams,
                        appetitePercent: pmAppetite,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .water,
                        timestamp: dateOn(daysAgo: offset, hour: 9, minute: 30),
                        title: "Morning Water",
                        detailValue: "\(Int(amWater)) ml",
                        quantityValue: amWater,
                        quantityUnit: .milliliters,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .water,
                        timestamp: dateOn(daysAgo: offset, hour: 19, minute: 0),
                        title: "Evening Water",
                        detailValue: "\(Int(pmWater)) ml",
                        quantityValue: pmWater,
                        quantityUnit: .milliliters,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .walk,
                        timestamp: dateOn(daysAgo: offset, hour: 9, minute: 0),
                        title: "Morning Shade Stroll",
                        detailValue: "\(amWalk) min easy pace",
                        durationMinutes: amWalk,
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .walk,
                        timestamp: dateOn(daysAgo: offset, hour: 17, minute: 30),
                        title: "Evening Block Walk",
                        detailValue: "\(pmWalk) min easy pace",
                        durationMinutes: pmWalk,
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .mood,
                        timestamp: dateOn(daysAgo: offset, hour: 13, minute: 0),
                        title: "Midday Energy Check",
                        detailValue: energy <= 2 ? "Quiet & resting" : "Playful & relaxed",
                        rating: energy,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .potty,
                        timestamp: dateOn(daysAgo: offset, hour: 9, minute: 10),
                        title: "Morning Potty",
                        stoolQuality: .normal,
                        loggedBy: caregiver
                    ),
                    DailyCareLog(
                        type: .potty,
                        timestamp: dateOn(daysAgo: offset, hour: 17, minute: 45),
                        title: "Evening Potty",
                        stoolQuality: pmStool,
                        loggedBy: caregiver
                    )
                ]
                dayEntries.forEach {
                    context.insert($0)
                    $0.dog = luna
                }
            }

            // Yesterday (day 1 of gentle decline)
            let lunaYesterday: [DailyCareLog] = [
                DailyCareLog(
                    type: .meal,
                    timestamp: dateOn(daysAgo: 1, hour: 7, minute: 45),
                    title: "Breakfast",
                    detailValue: "75 g lamb & rice kibble • 60% eaten",
                    rating: 3,
                    quantityValue: 75,
                    quantityUnit: .grams,
                    appetitePercent: 60,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .meal,
                    timestamp: dateOn(daysAgo: 1, hour: 18, minute: 15),
                    title: "Dinner",
                    detailValue: "75 g lamb & rice kibble • 55% eaten",
                    rating: 3,
                    quantityValue: 75,
                    quantityUnit: .grams,
                    appetitePercent: 55,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: dateOn(daysAgo: 1, hour: 9, minute: 30),
                    title: "Morning Water",
                    detailValue: "230 ml",
                    quantityValue: 230,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: dateOn(daysAgo: 1, hour: 19, minute: 0),
                    title: "Evening Water",
                    detailValue: "225 ml",
                    quantityValue: 225,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .walk,
                    timestamp: dateOn(daysAgo: 1, hour: 9, minute: 0),
                    title: "Morning Shade Stroll",
                    detailValue: "16 min slow pace",
                    durationMinutes: 16,
                    rating: 2,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .mood,
                    timestamp: dateOn(daysAgo: 1, hour: 13, minute: 0),
                    title: "Midday Energy Check",
                    detailValue: "Slightly quiet",
                    rating: 2,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: dateOn(daysAgo: 1, hour: 9, minute: 15),
                    title: "Morning Potty",
                    stoolQuality: .normal,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: dateOn(daysAgo: 1, hour: 17, minute: 45),
                    title: "Evening Potty",
                    stoolQuality: .normal,
                    loggedBy: "Me"
                )
            ]
            lunaYesterday.forEach {
                context.insert($0)
                $0.dog = luna
            }

            // Today's Daily Care Logs (day 2 of gentle decline -> Watch insight)
            let lunaLogs: [DailyCareLog] = [
                DailyCareLog(
                    type: .meal,
                    timestamp: todayAt(hour: 7, minute: 45),
                    title: "Breakfast",
                    detailValue: "75 g lamb & rice kibble • 55% eaten",
                    rating: 3,
                    quantityValue: 75,
                    quantityUnit: .grams,
                    appetitePercent: 55,
                    notes: "Left about half in bowl.",
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .meal,
                    timestamp: todayAt(hour: 12, minute: 30),
                    title: "Midday Meal",
                    detailValue: "75 g lamb & rice kibble • 50% eaten",
                    rating: 3,
                    quantityValue: 75,
                    quantityUnit: .grams,
                    appetitePercent: 50,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: todayAt(hour: 9, minute: 30),
                    title: "Morning Water",
                    detailValue: "220 ml",
                    quantityValue: 220,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .water,
                    timestamp: todayAt(hour: 13, minute: 45),
                    title: "Afternoon Water",
                    detailValue: "225 ml",
                    quantityValue: 225,
                    quantityUnit: .milliliters,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .walk,
                    timestamp: todayAt(hour: 9, minute: 0),
                    title: "Shade Block Stroll",
                    detailValue: "0.5 mi slow pace",
                    durationMinutes: 15,
                    rating: 2,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .mood,
                    timestamp: todayAt(hour: 12, minute: 15),
                    title: "Midday Energy Check",
                    detailValue: "Subdued & resting",
                    rating: 2,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: todayAt(hour: 9, minute: 15),
                    title: "Morning Potty",
                    stoolQuality: .normal,
                    loggedBy: "Me"
                ),
                DailyCareLog(
                    type: .potty,
                    timestamp: todayAt(hour: 14, minute: 0),
                    title: "Afternoon Potty",
                    stoolQuality: .soft,
                    notes: "Slightly soft; monitoring.",
                    loggedBy: "Me"
                )
            ]
            lunaLogs.forEach {
                context.insert($0)
                $0.dog = luna
            }
        }

        // MARK: - Care Contacts
        let defaultContacts: [CareContact] = [
            CareContact(
                name: "Dr. Sarah Chen",
                organization: "Oakwood Veterinary Clinic",
                category: .primaryVet,
                phoneNumber: "(555) 234-8910",
                email: "care@oakwoodvetclinic.com",
                address: "412 Oakwood Ave, Suite 100",
                hours: "Mon–Fri 8am–6pm, Sat 9am–2pm",
                isEmergency: false,
                notes: "Primary veterinarian for Milo and Luna. Online pharmacy refills processed in 24h."
            ),
            CareContact(
                name: "Emergency Triage Desk",
                organization: "Metro 24/7 Emergency Animal Hospital",
                category: .emergencyVet,
                phoneNumber: "(555) 890-4111",
                address: "1250 Harbor Blvd",
                hours: "Open 24 Hours / 7 Days",
                isEmergency: true,
                notes: "Call ahead when possible so the emergency team can prepare for arrival."
            ),
            CareContact(
                name: "ASPCA Animal Poison Control",
                organization: "ASPCA 24/7 Hotline",
                category: .poisonControl,
                phoneNumber: "(888) 426-4435",
                hours: "Open 24 Hours / 7 Days",
                isEmergency: true,
                notes: "Consultation fee may apply. Have your dog's current weight and product label handy."
            )
        ]

        for contact in defaultContacts {
            if !existingContacts.contains(where: { $0.phoneNumber == contact.phoneNumber && $0.name == contact.name }) {
                context.insert(contact)
            }
        }

        try? context.save()
    }
}
