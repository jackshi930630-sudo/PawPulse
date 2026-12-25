import Foundation
import PDFKit
import UIKit

enum HealthReportPDFGenerator {
    private static let pageWidth: CGFloat = 612
    private static let pageHeight: CGFloat = 792
    private static let horizontalMargin: CGFloat = 40
    private static let topMargin: CGFloat = 40
    private static let bottomMargin: CGFloat = 48
    private static var contentWidth: CGFloat { pageWidth - horizontalMargin * 2 }

    private static let brandTeal = UIColor(red: 0.06, green: 0.56, blue: 0.58, alpha: 1.0)
    private static let brandTealSoft = UIColor(red: 0.91, green: 0.96, blue: 0.96, alpha: 1.0)
    private static let cardFill = UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1.0)
    private static let altRowFill = UIColor(red: 0.95, green: 0.96, blue: 0.97, alpha: 1.0)
    private static let hairline = UIColor(red: 0.85, green: 0.88, blue: 0.90, alpha: 1.0)
    private static let inkPrimary = UIColor(red: 0.10, green: 0.12, blue: 0.14, alpha: 1.0)
    private static let inkSecondary = UIColor(red: 0.39, green: 0.43, blue: 0.47, alpha: 1.0)
    private static let statusGreen = UIColor(red: 0.13, green: 0.56, blue: 0.33, alpha: 1.0)
    private static let statusAmber = UIColor(red: 0.82, green: 0.46, blue: 0.06, alpha: 1.0)
    private static let statusRed = UIColor(red: 0.80, green: 0.20, blue: 0.18, alpha: 1.0)
    private static let alertSoftRed = UIColor(red: 0.99, green: 0.94, blue: 0.93, alpha: 1.0)

    static func generatePDF(
        for dog: Dog,
        contacts: [CareContact],
        weightUnit: WeightUnit
    ) -> Data {
        let generatedDate = Date()
        let generatedString = generatedDate.formatted(date: .abbreviated, time: .shortened)

        let metadata: [String: Any] = [
            kCGPDFContextCreator as String: "PawPulse",
            kCGPDFContextAuthor as String: "PawPulse Dog Health",
            kCGPDFContextTitle as String: "\(dog.name) Health Summary"
        ]
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = metadata

        let bounds = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds, format: format)

        return renderer.pdfData { pdfContext in
            let cursor = PDFCursor(
                pdfContext: pdfContext,
                dogName: dog.name,
                generatedString: generatedString
            )

            cursor.startFirstPage()
            drawHeroHeader(dog: dog, generatedString: generatedString, cursor: cursor)
            drawProfileSection(dog: dog, weightUnit: weightUnit, cursor: cursor)
            drawAllergiesSection(dog: dog, cursor: cursor)
            drawMedicationsSection(dog: dog, cursor: cursor)
            drawVaccinationsSection(dog: dog, cursor: cursor)
            drawWeightSection(dog: dog, weightUnit: weightUnit, cursor: cursor)
            drawVetVisitsSection(dog: dog, cursor: cursor)
            drawSymptomsSection(dog: dog, cursor: cursor)
            drawContactsSection(contacts: contacts, cursor: cursor)
            cursor.finishFooter()
        }
    }

    static func writeTemporaryPDF(
        for dog: Dog,
        contacts: [CareContact],
        weightUnit: WeightUnit
    ) throws -> URL {
        let data = generatePDF(for: dog, contacts: contacts, weightUnit: weightUnit)
        let safeName = sanitizedFilename(dog.name.isEmpty ? "Dog" : dog.name)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStamp = formatter.string(from: Date())
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PawPulse_\(safeName)_Health_Report_\(dateStamp).pdf")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    // MARK: - Header & Sections

    private static func drawHeroHeader(dog: Dog, generatedString: String, cursor: PDFCursor) {
        let bannerRect = CGRect(x: 0, y: 0, width: pageWidth, height: 112)
        brandTeal.setFill()
        UIRectFill(bannerRect)

        // Subtle decorative accent strip at bottom of header
        UIColor(white: 1.0, alpha: 0.16).setFill()
        UIRectFill(CGRect(x: 0, y: 108, width: pageWidth, height: 4))

        var textLeft = horizontalMargin
        if let photoData = dog.photoData, let image = UIImage(data: photoData) {
            let avatarRect = CGRect(x: horizontalMargin, y: 26, width: 60, height: 60)
            let cg = cursor.pdfContext.cgContext
            cg.saveGState()
            UIBezierPath(ovalIn: avatarRect).addClip()
            drawAspectFill(image: image, in: avatarRect)
            cg.restoreGState()

            UIColor(white: 1.0, alpha: 0.85).setStroke()
            let ring = UIBezierPath(ovalIn: avatarRect)
            ring.lineWidth = 2
            ring.stroke()

            textLeft += 74
        }

        let eyebrowAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
            .foregroundColor: UIColor(white: 1.0, alpha: 0.84),
            .kern: 1.2
        ]
        ("PAWPULSE  •  VETERINARY HEALTH REPORT" as NSString).draw(
            at: CGPoint(x: textLeft, y: 24),
            withAttributes: eyebrowAttrs
        )

        let rightWidth: CGFloat = 150
        let rightX = pageWidth - horizontalMargin - rightWidth
        let availableTextWidth = max(140, rightX - textLeft - 12)

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 28, weight: .bold),
            .foregroundColor: UIColor.white
        ]
        let displayName = dog.name.isEmpty ? "Dog Profile" : dog.name
        (displayName as NSString).draw(
            in: CGRect(x: textLeft, y: 40, width: availableTextWidth, height: 34),
            withAttributes: titleAttrs
        )

        var subtitleParts: [String] = []
        if !dog.breed.isEmpty { subtitleParts.append(dog.breed) }
        subtitleParts.append(dog.sex.rawValue)
        if dog.isSpayedOrNeutered {
            switch dog.sex {
            case .female:
                subtitleParts.append("Spayed")
            case .male:
                subtitleParts.append("Neutered")
            case .unknown:
                subtitleParts.append("Spayed/Neutered")
            }
        }
        subtitleParts.append(dog.ageDescription)

        let subtitleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11.5, weight: .medium),
            .foregroundColor: UIColor(white: 1.0, alpha: 0.92)
        ]
        (subtitleParts.joined(separator: "  •  ") as NSString).draw(
            in: CGRect(x: textLeft, y: 76, width: pageWidth - horizontalMargin - textLeft, height: 18),
            withAttributes: subtitleAttrs
        )

        let dateLabelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
            .foregroundColor: UIColor(white: 1.0, alpha: 0.78)
        ]
        let dateValAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: UIColor.white
        ]
        let para = NSMutableParagraphStyle()
        para.alignment = .right
        var labelAttrsRight = dateLabelAttrs
        labelAttrsRight[.paragraphStyle] = para
        var valAttrsRight = dateValAttrs
        valAttrsRight[.paragraphStyle] = para

        ("GENERATED" as NSString).draw(
            in: CGRect(x: rightX, y: 40, width: rightWidth, height: 12),
            withAttributes: labelAttrsRight
        )
        (generatedString as NSString).draw(
            in: CGRect(x: rightX, y: 54, width: rightWidth, height: 16),
            withAttributes: valAttrsRight
        )

        cursor.y = 130
    }

    private static func drawProfileSection(dog: Dog, weightUnit: WeightUnit, cursor: PDFCursor) {
        let birthString = dog.birthDate.formatted(date: .abbreviated, time: .omitted)
        let adoptionString = dog.adoptionDate?.formatted(date: .abbreviated, time: .omitted) ?? "—"
        let latestWeightText = dog.latestWeightEntry.map { weightUnit.formatted($0.weightKg) } ?? "Not logged"

        let targetWeightText: String
        if let minKg = dog.targetMinWeightKg, let maxKg = dog.targetMaxWeightKg {
            targetWeightText = "\(weightUnit.formatted(minKg)) – \(weightUnit.formatted(maxKg))"
        } else if let minKg = dog.targetMinWeightKg {
            targetWeightText = "≥ \(weightUnit.formatted(minKg))"
        } else if let maxKg = dog.targetMaxWeightKg {
            targetWeightText = "≤ \(weightUnit.formatted(maxKg))"
        } else {
            targetWeightText = "Not set"
        }

        let pairs: [(String, String)] = [
            ("Date of Birth", "\(birthString) (\(dog.ageDescription))"),
            ("Adopted Date", adoptionString),
            ("Microchip ID", dog.microchipNumber.isEmpty ? "Not recorded" : dog.microchipNumber),
            ("Latest Weight", latestWeightText),
            ("Insurance Provider", dog.insuranceProvider.isEmpty ? "None recorded" : dog.insuranceProvider),
            ("Target Weight Range", targetWeightText),
            ("Policy Number", dog.insurancePolicyNumber.isEmpty ? "—" : dog.insurancePolicyNumber),
            ("Active Medications", "\(dog.activeMedications.count)")
        ]

        let rowCount = Int(ceil(Double(pairs.count) / 2.0))
        let notesHeight: CGFloat = dog.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? 0
            : measureHeight(text: "Notes: \(dog.notes)", font: .systemFont(ofSize: 9.5), width: contentWidth - 24) + 12
        let boxHeight = CGFloat(rowCount) * 32 + 18 + notesHeight

        drawSectionHeader(title: "Dog Profile, Microchip & Insurance", cursor: cursor, minContentHeight: boxHeight)

        let cardRect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: boxHeight)
        drawRoundedBox(rect: cardRect, fill: cardFill, stroke: hairline, radius: 8)

        let colWidth = (contentWidth - 36) / 2
        for (index, item) in pairs.enumerated() {
            let row = index / 2
            let col = index % 2
            let x = horizontalMargin + 14 + CGFloat(col) * (colWidth + 12)
            let y = cursor.y + 10 + CGFloat(row) * 32

            (item.0.uppercased() as NSString).draw(
                in: CGRect(x: x, y: y, width: colWidth, height: 11),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 7.5, weight: .bold),
                    .foregroundColor: inkSecondary,
                    .kern: 0.4
                ]
            )
            (item.1 as NSString).draw(
                in: CGRect(x: x, y: y + 12, width: colWidth, height: 15),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
                    .foregroundColor: inkPrimary
                ]
            )
        }

        if notesHeight > 0 {
            let notesY = cursor.y + 12 + CGFloat(rowCount) * 32
            hairline.setFill()
            UIRectFill(CGRect(x: horizontalMargin + 12, y: notesY - 5, width: contentWidth - 24, height: 0.6))
            ("Notes: \(dog.notes)" as NSString).draw(
                in: CGRect(x: horizontalMargin + 12, y: notesY + 2, width: contentWidth - 24, height: notesHeight),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 9.5, weight: .regular),
                    .foregroundColor: inkSecondary
                ]
            )
        }

        cursor.y += boxHeight + 18
    }

    private static func drawAllergiesSection(dog: Dog, cursor: PDFCursor) {
        let allergies = (dog.allergies ?? []).sorted { $0.severity.numericValue > $1.severity.numericValue }
        drawSectionHeader(title: "Allergies & Medical Alerts", cursor: cursor, minContentHeight: 36)

        if allergies.isEmpty {
            drawMutedPlaceholder("No known allergies or medical alerts recorded.", cursor: cursor)
            return
        }

        for allergy in allergies {
            let detail = allergy.reactionNotes.isEmpty
                ? "Category: \(allergy.category.rawValue) • Discovered \(allergy.discoveredDate.formatted(date: .abbreviated, time: .omitted))"
                : "Category: \(allergy.category.rawValue) • \(allergy.reactionNotes)"
            let detailHeight = measureHeight(text: detail, font: .systemFont(ofSize: 9.2), width: contentWidth - 108)
            let rowHeight = max(38, detailHeight + 26)
            cursor.ensureSpace(rowHeight + 6)

            let rect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: rowHeight)
            drawRoundedBox(
                rect: rect,
                fill: allergy.severity == .severe ? alertSoftRed : cardFill,
                stroke: allergy.severity == .severe ? statusRed.withAlphaComponent(0.35) : hairline,
                radius: 6
            )

            let accentColor = severityUIColor(allergy.severity)
            accentColor.setFill()
            UIBezierPath(
                roundedRect: CGRect(x: rect.minX, y: rect.minY, width: 4, height: rect.height),
                byRoundingCorners: [.topLeft, .bottomLeft],
                cornerRadii: CGSize(width: 6, height: 6)
            ).fill()

            (allergy.allergen as NSString).draw(
                in: CGRect(x: rect.minX + 14, y: rect.minY + 7, width: contentWidth - 110, height: 15),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: inkPrimary
                ]
            )
            (detail as NSString).draw(
                in: CGRect(x: rect.minX + 14, y: rect.minY + 23, width: contentWidth - 110, height: detailHeight + 2),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 9.2, weight: .regular),
                    .foregroundColor: inkSecondary
                ]
            )

            drawBadge(
                text: allergy.severity.rawValue.uppercased(),
                color: accentColor,
                rightEdge: rect.maxX - 10,
                centerY: rect.minY + 18
            )

            cursor.y += rowHeight + 6
        }

        cursor.y += 12
    }

    private static func drawMedicationsSection(dog: Dog, cursor: PDFCursor) {
        let meds = dog.activeMedications
        drawSectionHeader(title: "Active Medications & Preventatives", cursor: cursor, minContentHeight: 40)

        if meds.isEmpty {
            drawMutedPlaceholder("No active medications or preventatives recorded.", cursor: cursor)
            return
        }

        let colWidths: [CGFloat] = [148, 86, 86, 84, 128]
        let headers = ["Medication", "Category", "Dosage", "Frequency", "Next Due / Last Given"]

        drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)

        for (index, med) in meds.enumerated() {
            let nextText = med.nextDueDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "As Needed"
            let lastText = med.lastDoseDate.map { "Last: \($0.formatted(date: .abbreviated, time: .omitted))" } ?? "No dose logged"
            let statusCol = med.isOverdue ? "OVERDUE (\(nextText))\n\(lastText)" : "Next: \(nextText)\n\(lastText)"

            var nameText = med.name
            if !med.instructions.isEmpty {
                nameText += "\n\(med.instructions)"
            }

            let values = [nameText, med.category.rawValue, med.dosage, med.frequency.rawValue, statusCol]
            let rowHeight = measureTableRowHeight(values: values, widths: colWidths, fontSize: 8.8)

            if !cursor.hasSpace(rowHeight) {
                cursor.beginNewPage()
                drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)
            }

            drawTableRow(
                values: values,
                widths: colWidths,
                height: rowHeight,
                isAlternating: index % 2 == 1,
                fontSize: 8.8,
                tintLastColumn: med.isOverdue ? statusRed : nil,
                cursor: cursor
            )
        }

        cursor.y += 16
    }

    private static func drawVaccinationsSection(dog: Dog, cursor: PDFCursor) {
        let vaccines = dog.sortedVaccinations
        drawSectionHeader(title: "Vaccination Status", cursor: cursor, minContentHeight: 40)

        if vaccines.isEmpty {
            drawMutedPlaceholder("No vaccination records entered yet.", cursor: cursor)
            return
        }

        let colWidths: [CGFloat] = [132, 82, 82, 78, 158]
        let headers = ["Vaccine", "Administered", "Next Due", "Status", "Clinic / Lot #"]

        drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)

        for (index, vax) in vaccines.enumerated() {
            let administered = vax.dateAdministered.formatted(date: .abbreviated, time: .omitted)
            let due = vax.nextDueDate?.formatted(date: .abbreviated, time: .omitted) ?? "—"
            var metaParts: [String] = []
            if !vax.clinicName.isEmpty { metaParts.append(vax.clinicName) }
            if !vax.lotNumber.isEmpty { metaParts.append("Lot \(vax.lotNumber)") }
            let meta = metaParts.isEmpty ? "—" : metaParts.joined(separator: " • ")

            let values = [vax.vaccineName, administered, due, vax.status.rawValue, meta]
            let rowHeight = measureTableRowHeight(values: values, widths: colWidths, fontSize: 8.8)

            if !cursor.hasSpace(rowHeight) {
                cursor.beginNewPage()
                drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)
            }

            drawTableRow(
                values: values,
                widths: colWidths,
                height: rowHeight,
                isAlternating: index % 2 == 1,
                fontSize: 8.8,
                tintColumnIndex: 3,
                tintColor: vaccinationUIColor(vax.status),
                cursor: cursor
            )
        }

        cursor.y += 16
    }

    private static func drawWeightSection(dog: Dog, weightUnit: WeightUnit, cursor: PDFCursor) {
        let entries = dog.sortedWeightEntries
        drawSectionHeader(title: "Weight History Summary", cursor: cursor, minContentHeight: 54)

        guard !entries.isEmpty else {
            drawMutedPlaceholder("No weight entries recorded yet.", cursor: cursor)
            return
        }

        // Summary KPI strip
        let latest = entries.last
        let first = entries.first
        let deltaText: String
        if let latest, let first, entries.count >= 2 {
            let diff = weightUnit.convertFromKg(latest.weightKg - first.weightKg)
            let sign = diff > 0 ? "+" : ""
            deltaText = String(format: "%@%.1f %@", sign, diff, weightUnit.rawValue)
        } else {
            deltaText = "—"
        }

        let targetText: String
        if let minKg = dog.targetMinWeightKg, let maxKg = dog.targetMaxWeightKg {
            targetText = "\(String(format: "%.1f", weightUnit.convertFromKg(minKg)))–\(weightUnit.formatted(maxKg))"
        } else {
            targetText = "Not set"
        }

        let kpis: [(String, String)] = [
            ("Latest Weight", latest.map { weightUnit.formatted($0.weightKg) } ?? "—"),
            ("Starting Record", first.map { weightUnit.formatted($0.weightKg) } ?? "—"),
            ("Net Change", deltaText),
            ("Target Range", targetText)
        ]

        let stripRect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: 46)
        drawRoundedBox(rect: stripRect, fill: brandTealSoft, stroke: brandTeal.withAlphaComponent(0.2), radius: 7)
        let kpiWidth = contentWidth / CGFloat(kpis.count)
        for (idx, kpi) in kpis.enumerated() {
            let x = horizontalMargin + CGFloat(idx) * kpiWidth + 12
            (kpi.0.uppercased() as NSString).draw(
                in: CGRect(x: x, y: cursor.y + 8, width: kpiWidth - 16, height: 11),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 7.2, weight: .bold),
                    .foregroundColor: brandTeal,
                    .kern: 0.4
                ]
            )
            (kpi.1 as NSString).draw(
                in: CGRect(x: x, y: cursor.y + 22, width: kpiWidth - 16, height: 16),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                    .foregroundColor: inkPrimary
                ]
            )
        }
        cursor.y += 56

        if entries.count >= 2 {
            let chartHeight: CGFloat = 92
            cursor.ensureSpace(chartHeight + 14)
            drawWeightSparkline(
                entries: entries,
                dog: dog,
                weightUnit: weightUnit,
                rect: CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: chartHeight),
                cursor: cursor
            )
            cursor.y += chartHeight + 12
        }

        let recentEntries = Array(entries.suffix(10).reversed())
        let colWidths: [CGFloat] = [110, 96, 86, 240]
        let headers = ["Date", "Weight", "Change", "Notes"]
        if !cursor.hasSpace(46) {
            cursor.beginNewPage()
        }
        drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)

        for (index, entry) in recentEntries.enumerated() {
            let changeString: String
            if index + 1 < recentEntries.count {
                let prev = recentEntries[index + 1]
                let diff = weightUnit.convertFromKg(entry.weightKg - prev.weightKg)
                let sign = diff > 0 ? "+" : ""
                changeString = String(format: "%@%.1f %@", sign, diff, weightUnit.rawValue)
            } else {
                changeString = "—"
            }

            let values = [
                entry.date.formatted(date: .abbreviated, time: .omitted),
                weightUnit.formatted(entry.weightKg),
                changeString,
                entry.notes.isEmpty ? "—" : entry.notes
            ]
            let rowHeight = measureTableRowHeight(values: values, widths: colWidths, fontSize: 8.6)
            if !cursor.hasSpace(rowHeight) {
                cursor.beginNewPage()
                drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)
            }
            drawTableRow(
                values: values,
                widths: colWidths,
                height: rowHeight,
                isAlternating: index % 2 == 1,
                fontSize: 8.6,
                cursor: cursor
            )
        }

        cursor.y += 16
    }

    private static func drawWeightSparkline(
        entries: [WeightEntry],
        dog: Dog,
        weightUnit: WeightUnit,
        rect: CGRect,
        cursor: PDFCursor
    ) {
        drawRoundedBox(rect: rect, fill: cardFill, stroke: hairline, radius: 7)

        let plot = CGRect(x: rect.minX + 46, y: rect.minY + 14, width: rect.width - 62, height: rect.height - 32)
        let values = entries.map { weightUnit.convertFromKg($0.weightKg) }

        var minVal = values.min() ?? 0
        var maxVal = values.max() ?? 1
        if let tMin = dog.targetMinWeightKg { minVal = min(minVal, weightUnit.convertFromKg(tMin)) }
        if let tMax = dog.targetMaxWeightKg { maxVal = max(maxVal, weightUnit.convertFromKg(tMax)) }
        let span = max(0.5, maxVal - minVal)
        minVal -= span * 0.15
        maxVal += span * 0.15
        let adjustedSpan = max(0.5, maxVal - minVal)

        func yPos(for val: Double) -> CGFloat {
            let norm = CGFloat((val - minVal) / adjustedSpan)
            return plot.maxY - norm * plot.height
        }

        if let tMin = dog.targetMinWeightKg, let tMax = dog.targetMaxWeightKg {
            let topY = yPos(for: weightUnit.convertFromKg(tMax))
            let bottomY = yPos(for: weightUnit.convertFromKg(tMin))
            statusGreen.withAlphaComponent(0.10).setFill()
            UIRectFill(CGRect(x: plot.minX, y: topY, width: plot.width, height: max(2, bottomY - topY)))
        }

        // Horizontal gridlines + labels
        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 7.2, weight: .medium),
            .foregroundColor: inkSecondary
        ]
        for tick in [minVal, (minVal + maxVal) / 2.0, maxVal] {
            let y = yPos(for: tick)
            hairline.setStroke()
            let line = UIBezierPath()
            line.move(to: CGPoint(x: plot.minX, y: y))
            line.addLine(to: CGPoint(x: plot.maxX, y: y))
            line.lineWidth = 0.5
            line.stroke()

            (String(format: "%.1f", tick) as NSString).draw(
                at: CGPoint(x: rect.minX + 8, y: y - 5),
                withAttributes: axisAttrs
            )
        }

        let startDate = entries.first?.date.timeIntervalSince1970 ?? 0
        let endDate = entries.last?.date.timeIntervalSince1970 ?? (startDate + 1)
        let timeSpan = max(1, endDate - startDate)

        let path = UIBezierPath()
        var points: [CGPoint] = []
        for (idx, entry) in entries.enumerated() {
            let val = weightUnit.convertFromKg(entry.weightKg)
            let xRatio = CGFloat((entry.date.timeIntervalSince1970 - startDate) / timeSpan)
            let x = plot.minX + xRatio * plot.width
            let y = yPos(for: val)
            let pt = CGPoint(x: x, y: y)
            points.append(pt)
            if idx == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }

        brandTeal.setStroke()
        path.lineWidth = 2.0
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()

        for pt in points {
            let dot = UIBezierPath(ovalIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6))
            UIColor.white.setFill()
            dot.fill()
            brandTeal.setStroke()
            dot.lineWidth = 1.6
            dot.stroke()
        }

        if let firstDate = entries.first?.date, let lastDate = entries.last?.date {
            (firstDate.formatted(date: .abbreviated, time: .omitted) as NSString).draw(
                at: CGPoint(x: plot.minX, y: rect.maxY - 14),
                withAttributes: axisAttrs
            )
            let lastLabel = lastDate.formatted(date: .abbreviated, time: .omitted)
            let para = NSMutableParagraphStyle()
            para.alignment = .right
            var rightAttrs = axisAttrs
            rightAttrs[.paragraphStyle] = para
            (lastLabel as NSString).draw(
                in: CGRect(x: plot.maxX - 90, y: rect.maxY - 14, width: 90, height: 12),
                withAttributes: rightAttrs
            )
        }
    }

    private static func drawVetVisitsSection(dog: Dog, cursor: PDFCursor) {
        let visits = Array(dog.sortedVetVisits.prefix(10))
        drawSectionHeader(title: "Recent Vet Visits", cursor: cursor, minContentHeight: 42)

        if visits.isEmpty {
            drawMutedPlaceholder("No veterinary visits recorded yet.", cursor: cursor)
            return
        }

        for visit in visits {
            var bodyLines: [String] = []
            if !visit.reason.isEmpty { bodyLines.append("Reason: \(visit.reason)") }
            if !visit.diagnosis.isEmpty { bodyLines.append("Diagnosis: \(visit.diagnosis)") }
            if !visit.treatmentSummary.isEmpty { bodyLines.append("Treatment: \(visit.treatmentSummary)") }
            if let followUp = visit.followUpDate {
                bodyLines.append("Follow-up: \(followUp.formatted(date: .abbreviated, time: .omitted))")
            }
            if !visit.notes.isEmpty { bodyLines.append("Notes: \(visit.notes)") }

            let bodyText = bodyLines.joined(separator: "\n")
            let bodyHeight = bodyText.isEmpty ? 0 : measureHeight(
                text: bodyText,
                font: .systemFont(ofSize: 9.0),
                width: contentWidth - 26
            ) + 4
            let cardHeight = 28 + bodyHeight + 10
            cursor.ensureSpace(cardHeight + 8)

            let rect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: cardHeight)
            drawRoundedBox(rect: rect, fill: cardFill, stroke: hairline, radius: 7)

            let vetPart = visit.veterinarianName.isEmpty ? "" : " • \(visit.veterinarianName)"
            let headerText = "\(visit.visitType.rawValue) — \(visit.clinicName)\(vetPart)"
            (headerText as NSString).draw(
                in: CGRect(x: rect.minX + 12, y: rect.minY + 8, width: contentWidth - 150, height: 15),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 10, weight: .bold),
                    .foregroundColor: inkPrimary
                ]
            )

            var rightParts = [visit.date.formatted(date: .abbreviated, time: .omitted)]
            if let cost = visit.costAmount {
                rightParts.append(String(format: "$%.2f", cost))
            }
            let para = NSMutableParagraphStyle()
            para.alignment = .right
            (rightParts.joined(separator: " • ") as NSString).draw(
                in: CGRect(x: rect.maxX - 140, y: rect.minY + 8, width: 128, height: 14),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8.8, weight: .semibold),
                    .foregroundColor: brandTeal,
                    .paragraphStyle: para
                ]
            )

            if !bodyText.isEmpty {
                (bodyText as NSString).draw(
                    in: CGRect(x: rect.minX + 12, y: rect.minY + 26, width: contentWidth - 24, height: bodyHeight),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 9.0, weight: .regular),
                        .foregroundColor: inkSecondary
                    ]
                )
            }

            cursor.y += cardHeight + 8
        }

        cursor.y += 10
    }

    private static func drawSymptomsSection(dog: Dog, cursor: PDFCursor) {
        let allSymptoms = (dog.symptoms ?? []).sorted {
            if $0.isResolved != $1.isResolved {
                return !$0.isResolved
            }
            return $0.date > $1.date
        }
        let symptoms = Array(allSymptoms.prefix(12))

        drawSectionHeader(title: "Active & Recent Symptoms", cursor: cursor, minContentHeight: 38)

        if symptoms.isEmpty {
            drawMutedPlaceholder("No symptoms recorded.", cursor: cursor)
            return
        }

        let colWidths: [CGFloat] = [84, 128, 70, 74, 176]
        let headers = ["Date", "Symptom", "Severity", "Status", "Notes"]
        drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)

        for (index, symptom) in symptoms.enumerated() {
            let statusLabel: String
            if symptom.isResolved {
                if let resolvedDate = symptom.resolvedDate {
                    statusLabel = "Resolved\n\(resolvedDate.formatted(date: .abbreviated, time: .omitted))"
                } else {
                    statusLabel = "Resolved"
                }
            } else {
                statusLabel = "Active"
            }

            let values = [
                symptom.date.formatted(date: .abbreviated, time: .omitted),
                symptom.symptomName,
                symptom.severity.rawValue,
                statusLabel,
                symptom.notes.isEmpty ? "—" : symptom.notes
            ]
            let rowHeight = measureTableRowHeight(values: values, widths: colWidths, fontSize: 8.6)
            if !cursor.hasSpace(rowHeight) {
                cursor.beginNewPage()
                drawTableHeader(headers: headers, widths: colWidths, cursor: cursor)
            }
            drawTableRow(
                values: values,
                widths: colWidths,
                height: rowHeight,
                isAlternating: index % 2 == 1,
                fontSize: 8.6,
                tintColumnIndex: 2,
                tintColor: severityUIColor(symptom.severity),
                cursor: cursor
            )
        }

        cursor.y += 16
    }

    private static func drawContactsSection(contacts: [CareContact], cursor: PDFCursor) {
        let sorted = contacts.sorted {
            if $0.isEmergency != $1.isEmergency { return $0.isEmergency }
            return $0.category.rawValue < $1.category.rawValue
        }

        drawSectionHeader(title: "Emergency & Veterinary Contacts", cursor: cursor, minContentHeight: 40)

        if sorted.isEmpty {
            drawMutedPlaceholder("No veterinary or emergency contacts added yet.", cursor: cursor)
            return
        }

        for contact in sorted {
            var details: [String] = []
            if !contact.organization.isEmpty { details.append(contact.organization) }
            if !contact.phoneNumber.isEmpty { details.append("Phone: \(contact.phoneNumber)") }
            if !contact.email.isEmpty { details.append("Email: \(contact.email)") }
            if !contact.address.isEmpty { details.append("Address: \(contact.address)") }
            if !contact.hours.isEmpty { details.append("Hours: \(contact.hours)") }
            if !contact.notes.isEmpty { details.append("Notes: \(contact.notes)") }

            let detailString = details.joined(separator: "  •  ")
            let detailHeight = measureHeight(
                text: detailString,
                font: .systemFont(ofSize: 8.8),
                width: contentWidth - 138
            )
            let rowHeight = max(38, detailHeight + 26)
            cursor.ensureSpace(rowHeight + 6)

            let rect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: rowHeight)
            drawRoundedBox(
                rect: rect,
                fill: contact.isEmergency ? alertSoftRed : cardFill,
                stroke: contact.isEmergency ? statusRed.withAlphaComponent(0.32) : hairline,
                radius: 6
            )

            (contact.name as NSString).draw(
                in: CGRect(x: rect.minX + 12, y: rect.minY + 7, width: contentWidth - 138, height: 14),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 10.2, weight: .bold),
                    .foregroundColor: inkPrimary
                ]
            )
            (detailString as NSString).draw(
                in: CGRect(x: rect.minX + 12, y: rect.minY + 22, width: contentWidth - 138, height: detailHeight + 2),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8.8, weight: .regular),
                    .foregroundColor: inkSecondary
                ]
            )

            drawBadge(
                text: contact.isEmergency ? "EMERGENCY" : contact.category.rawValue.uppercased(),
                color: contact.isEmergency ? statusRed : brandTeal,
                rightEdge: rect.maxX - 10,
                centerY: rect.minY + 18
            )

            cursor.y += rowHeight + 6
        }
    }

    // MARK: - Drawing Primitives

    private static func drawSectionHeader(title: String, cursor: PDFCursor, minContentHeight: CGFloat) {
        cursor.ensureSpace(28 + minContentHeight)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
            .foregroundColor: brandTeal
        ]
        (title as NSString).draw(at: CGPoint(x: horizontalMargin, y: cursor.y), withAttributes: attrs)
        cursor.y += 18

        brandTeal.withAlphaComponent(0.28).setFill()
        UIRectFill(CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: 1.0))
        cursor.y += 9
    }

    private static func drawMutedPlaceholder(_ text: String, cursor: PDFCursor) {
        cursor.ensureSpace(28)
        let rect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: 28)
        drawRoundedBox(rect: rect, fill: cardFill, stroke: hairline, radius: 6)
        (text as NSString).draw(
            in: CGRect(x: rect.minX + 12, y: rect.minY + 8, width: rect.width - 24, height: 14),
            withAttributes: [
                .font: UIFont.italicSystemFont(ofSize: 9.2),
                .foregroundColor: inkSecondary
            ]
        )
        cursor.y += 42
    }

    private static func drawRoundedBox(rect: CGRect, fill: UIColor, stroke: UIColor, radius: CGFloat) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        fill.setFill()
        path.fill()
        stroke.setStroke()
        path.lineWidth = 0.7
        path.stroke()
    }

    private static func drawBadge(text: String, color: UIColor, rightEdge: CGFloat, centerY: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 7.2, weight: .bold),
            .foregroundColor: color,
            .kern: 0.3
        ]
        let size = (text as NSString).size(withAttributes: attrs)
        let pillWidth = size.width + 12
        let pillHeight: CGFloat = 15
        let rect = CGRect(x: rightEdge - pillWidth, y: centerY - pillHeight / 2, width: pillWidth, height: pillHeight)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: pillHeight / 2)
        color.withAlphaComponent(0.12).setFill()
        path.fill()
        color.withAlphaComponent(0.32).setStroke()
        path.lineWidth = 0.6
        path.stroke()
        (text as NSString).draw(at: CGPoint(x: rect.minX + 6, y: rect.minY + 3), withAttributes: attrs)
    }

    private static func drawTableHeader(headers: [String], widths: [CGFloat], cursor: PDFCursor) {
        let height: CGFloat = 22
        cursor.ensureSpace(height)
        let rect = CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: height)
        brandTealSoft.setFill()
        UIRectFill(rect)

        var x = horizontalMargin
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 8.2, weight: .bold),
            .foregroundColor: brandTeal
        ]
        for (idx, header) in headers.enumerated() {
            let w = idx < widths.count ? widths[idx] : 80
            (header as NSString).draw(
                in: CGRect(x: x + 6, y: cursor.y + 6, width: w - 10, height: 12),
                withAttributes: attrs
            )
            x += w
        }

        brandTeal.withAlphaComponent(0.25).setFill()
        UIRectFill(CGRect(x: horizontalMargin, y: cursor.y + height - 0.8, width: contentWidth, height: 0.8))
        cursor.y += height
    }

    private static func drawTableRow(
        values: [String],
        widths: [CGFloat],
        height: CGFloat,
        isAlternating: Bool,
        fontSize: CGFloat,
        tintColumnIndex: Int? = nil,
        tintColor: UIColor? = nil,
        tintLastColumn: UIColor? = nil,
        cursor: PDFCursor
    ) {
        if isAlternating {
            altRowFill.setFill()
            UIRectFill(CGRect(x: horizontalMargin, y: cursor.y, width: contentWidth, height: height))
        }

        var x = horizontalMargin
        for (idx, value) in values.enumerated() {
            let w = idx < widths.count ? widths[idx] : 80
            let isFirst = idx == 0
            let isLast = idx == values.count - 1
            var textColor = inkPrimary
            var weight: UIFont.Weight = isFirst ? .semibold : .regular

            if let tintColumnIndex, idx == tintColumnIndex, let tintColor {
                textColor = tintColor
                weight = .bold
            } else if isLast, let tintLastColumn {
                textColor = tintLastColumn
                weight = .semibold
            }

            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: weight),
                .foregroundColor: textColor
            ]
            (value as NSString).draw(
                in: CGRect(x: x + 6, y: cursor.y + 6, width: w - 10, height: height - 10),
                withAttributes: attrs
            )
            x += w
        }

        hairline.setFill()
        UIRectFill(CGRect(x: horizontalMargin, y: cursor.y + height - 0.5, width: contentWidth, height: 0.5))
        cursor.y += height
    }

    private static func measureTableRowHeight(values: [String], widths: [CGFloat], fontSize: CGFloat) -> CGFloat {
        var maxHeight: CGFloat = 14
        for (idx, value) in values.enumerated() {
            let w = max(20, (idx < widths.count ? widths[idx] : 80) - 10)
            let font = UIFont.systemFont(ofSize: fontSize, weight: idx == 0 ? .semibold : .regular)
            maxHeight = max(maxHeight, measureHeight(text: value, font: font, width: w))
        }
        return max(24, maxHeight + 12)
    }

    private static func measureHeight(text: String, font: UIFont, width: CGFloat) -> CGFloat {
        let bounding = (text as NSString).boundingRect(
            with: CGSize(width: max(10, width), height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        return ceil(bounding.height)
    }

    private static func drawAspectFill(image: UIImage, in rect: CGRect) {
        let imgSize = image.size
        guard imgSize.width > 0, imgSize.height > 0 else { return }
        let scale = max(rect.width / imgSize.width, rect.height / imgSize.height)
        let drawSize = CGSize(width: imgSize.width * scale, height: imgSize.height * scale)
        let origin = CGPoint(
            x: rect.midX - drawSize.width / 2,
            y: rect.midY - drawSize.height / 2
        )
        image.draw(in: CGRect(origin: origin, size: drawSize))
    }

    private static func severityUIColor(_ level: SeverityLevel) -> UIColor {
        switch level {
        case .mild: return statusAmber
        case .moderate: return UIColor(red: 0.88, green: 0.42, blue: 0.06, alpha: 1.0)
        case .severe: return statusRed
        }
    }

    private static func vaccinationUIColor(_ status: VaccinationStatus) -> UIColor {
        switch status {
        case .upToDate: return statusGreen
        case .dueSoon: return statusAmber
        case .overdue: return statusRed
        case .noExpiry: return inkSecondary
        }
    }

    private static func sanitizedFilename(_ input: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = input.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let result = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return result.isEmpty ? "Dog" : result
    }

    // MARK: - Pagination Helper

    private final class PDFCursor {
        let pdfContext: UIGraphicsPDFRendererContext
        let dogName: String
        let generatedString: String
        var y: CGFloat = topMargin
        var pageNumber: Int = 0

        init(pdfContext: UIGraphicsPDFRendererContext, dogName: String, generatedString: String) {
            self.pdfContext = pdfContext
            self.dogName = dogName
            self.generatedString = generatedString
        }

        func startFirstPage() {
            pdfContext.beginPage()
            pageNumber = 1
            y = topMargin
        }

        func hasSpace(_ height: CGFloat) -> Bool {
            y + height <= pageHeight - bottomMargin
        }

        func ensureSpace(_ height: CGFloat) {
            if !hasSpace(height) {
                beginNewPage()
            }
        }

        func beginNewPage() {
            finishFooter()
            pdfContext.beginPage()
            pageNumber += 1

            let headerY: CGFloat = 24
            brandTeal.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: pageWidth, height: 5))

            let title = dogName.isEmpty ? "PawPulse Health Report" : "PawPulse Health Report — \(dogName)"
            (title as NSString).draw(
                at: CGPoint(x: horizontalMargin, y: headerY),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
                    .foregroundColor: brandTeal
                ]
            )
            let para = NSMutableParagraphStyle()
            para.alignment = .right
            (generatedString as NSString).draw(
                in: CGRect(x: pageWidth - horizontalMargin - 160, y: headerY, width: 160, height: 14),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .regular),
                    .foregroundColor: inkSecondary,
                    .paragraphStyle: para
                ]
            )
            hairline.setFill()
            UIRectFill(CGRect(x: horizontalMargin, y: headerY + 16, width: contentWidth, height: 0.6))
            y = headerY + 30
        }

        func finishFooter() {
            let footerY = pageHeight - 30
            hairline.setFill()
            UIRectFill(CGRect(x: horizontalMargin, y: footerY - 6, width: contentWidth, height: 0.6))

            let leftAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.0, weight: .regular),
                .foregroundColor: inkSecondary
            ]
            ("Generated by PawPulse • \(generatedString)" as NSString).draw(
                at: CGPoint(x: horizontalMargin, y: footerY),
                withAttributes: leftAttrs
            )

            let para = NSMutableParagraphStyle()
            para.alignment = .right
            var rightAttrs = leftAttrs
            rightAttrs[.paragraphStyle] = para
            ("Page \(pageNumber)" as NSString).draw(
                in: CGRect(x: pageWidth - horizontalMargin - 80, y: footerY, width: 80, height: 12),
                withAttributes: rightAttrs
            )
        }
    }
}
