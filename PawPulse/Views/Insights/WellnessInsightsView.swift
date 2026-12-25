import Charts
import SwiftData
import SwiftUI

struct WellnessInsightsView: View {
    let dog: Dog

    @Environment(\.modelContext) private var modelContext
    @Query private var allModelStates: [DogWellnessModelState]
    @Query(sort: \WellnessFeedback.createdAt, order: .reverse) private var allFeedback: [WellnessFeedback]

    @State private var feedbackNote: String = ""
    @State private var feedbackConfirmation: String?
    @State private var feedbackTrigger: Int = 0
    @State private var showHowItWorks: Bool = false

    private var modelState: DogWellnessModelState? {
        allModelStates.first { $0.dogID == dog.id }
    }

    private var dogFeedback: [WellnessFeedback] {
        allFeedback.filter { $0.dogID == dog.id }
    }

    private var extraction: WellnessFeatureExtraction {
        WellnessFeatureExtractor.extract(dog: dog, on: Date())
    }

    private var assessment: WellnessAssessment {
        WellnessEngine.assess(dog: dog, on: Date(), modelState: modelState)
    }

    private var trendHistory: [(date: Date, score: Double)] {
        WellnessEngine.dailyScoreHistory(dog: dog, days: 30, modelState: modelState)
    }

    var body: some View {
        let current = assessment
        let currentExtraction = extraction

        ScrollView {
            VStack(spacing: 16) {
                heroScoreCard(current)

                if !current.safetyFlags.isEmpty {
                    safetyFlagsSection(current.safetyFlags)
                }

                whatsDifferentCard(current)

                trendChartCard(levelTint: current.level.tint)

                baselineComparisonCard(currentExtraction.comparisons)

                confidenceAndTipsCard(currentExtraction)

                feedbackCard(current)

                modelInfoCard(current)

                howItWorksCard

                disclaimerBanner
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .pawPulseScreenBackground()
        .navigationTitle("Early Wellness Alert")
        .navigationBarTitleDisplayMode(.large)
        .sensoryFeedback(.success, trigger: feedbackTrigger)
    }

    // MARK: - Hero Score Card

    private func heroScoreCard(_ current: WellnessAssessment) -> some View {
        HealthCard {
            VStack(spacing: 14) {
                HStack {
                    StatusPill(
                        text: current.level.displayTitle,
                        color: current.level.tint,
                        icon: current.level.icon
                    )
                    Spacer()
                    Text("Last 48h vs \(dog.name)'s usual")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                WellnessScoreRing(
                    score: current.riskScore,
                    level: current.level,
                    size: 118,
                    lineWidth: 11
                )
                .padding(.vertical, 4)

                VStack(spacing: 6) {
                    Text(current.headline)
                        .font(.title3.weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.primary)

                    Text(current.guidance)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }

                Divider()

                HStack {
                    miniStat(
                        title: "History",
                        value: "\(current.daysOfHistory) days"
                    )
                    Spacer()
                    miniStat(
                        title: "Confidence",
                        value: "\(Int((current.dataConfidence * 100).rounded()))%"
                    )
                    Spacer()
                    miniStat(
                        title: "Model",
                        value: (WellnessModelKind(rawValue: current.modelKind) ?? .prior).displayName
                    )
                }
            }
        }
    }

    private func miniStat(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.caption.weight(.bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Safety Flags

    private func safetyFlagsSection(_ flags: [SafetyFlag]) -> some View {
        HealthCard(
            title: "Safety Checks",
            icon: "exclamationmark.shield.fill",
            tint: flags.contains(where: { $0.level == .urgent }) ? .red : SafetyFlagLevel.elevated.tint,
            trailingText: "\(flags.count) active"
        ) {
            VStack(spacing: 10) {
                ForEach(flags) { flag in
                    HStack(alignment: .top, spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(flag.level.tint.opacity(0.15))
                                .frame(width: 34, height: 34)
                            Image(systemName: flag.icon)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(flag.level.tint)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(flag.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                StatusPill(
                                    text: flag.level == .urgent ? "Urgent" : "Elevated",
                                    color: flag.level.tint
                                )
                            }
                            Text(flag.message)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(flag.level.tint.opacity(0.08))
                    )
                }
            }
        }
    }

    // MARK: - What's Different

    private func whatsDifferentCard(_ current: WellnessAssessment) -> some View {
        let maxContrib = max(current.topFactors.map(\.contribution).max() ?? 1.0, 0.25)

        return HealthCard(
            title: "What's Different",
            icon: "list.bullet.rectangle.portrait",
            tint: current.level.tint,
            trailingText: current.topFactors.isEmpty ? "Steady" : "Top signals"
        ) {
            if current.topFactors.isEmpty {
                Text("All tracked signals look close to \(dog.name)'s usual routine.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 12) {
                    ForEach(current.topFactors) { factor in
                        let ratio = min(1.0, max(0.06, factor.contribution / maxContrib))
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 8) {
                                Image(systemName: factor.icon)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(current.level.tint)
                                    .frame(width: 18)
                                Text(factor.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(String(format: "+%.2f", factor.contribution))
                                    .font(.caption2.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            Text(factor.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 26)

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.07))
                                    Capsule()
                                        .fill(current.level.tint.opacity(0.85))
                                        .frame(width: proxy.size.width * CGFloat(ratio))
                                }
                            }
                            .frame(height: 6)
                            .padding(.leading, 26)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 30-Day Score Trend

    private func trendChartCard(levelTint: Color) -> some View {
        let history = trendHistory
        return HealthCard(
            title: "30-Day Trend",
            icon: "chart.xyaxis.line",
            tint: PawPulseTheme.brandTeal,
            trailingText: "Alert Score (0–100)"
        ) {
            if history.isEmpty {
                Text("Log daily care to build a 30-day wellness trend.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 160)
            } else {
                Chart {
                    RuleMark(y: .value("Watch", 25.0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(WellnessRiskLevel.watch.tint.opacity(0.65))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("Watch")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                    RuleMark(y: .value("Elevated", 50.0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(WellnessRiskLevel.elevated.tint.opacity(0.65))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("Elevated")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                    RuleMark(y: .value("Urgent", 75.0))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(WellnessRiskLevel.urgent.tint.opacity(0.65))
                        .annotation(position: .top, alignment: .trailing) {
                            Text("Urgent")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                    ForEach(history, id: \.date) { point in
                        AreaMark(
                            x: .value("Date", point.date),
                            yStart: .value("Min", 0.0),
                            yEnd: .value("Score", point.score)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [levelTint.opacity(0.22), levelTint.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Score", point.score)
                        )
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(levelTint)
                    }
                }
                .chartYScale(domain: 0.0...100.0)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0.0, 25.0, 50.0, 75.0, 100.0]) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let numeric = value.as(Double.self) {
                                Text("\(Int(numeric))")
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
                .frame(height: 210)
            }
        }
    }

    // MARK: - Personal Baseline Table

    private func baselineComparisonCard(_ comparisons: [WellnessMetricComparison]) -> some View {
        HealthCard(
            title: "Personal Baseline",
            icon: "tablecells",
            tint: PawPulseTheme.brandTeal,
            trailingText: "28-day median"
        ) {
            VStack(spacing: 0) {
                HStack {
                    Text("Metric")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Usual")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 68, alignment: .trailing)
                    Text("Last 48h")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 68, alignment: .trailing)
                }
                .padding(.bottom, 8)

                Divider()

                ForEach(Array(comparisons.enumerated()), id: \.element.id) { index, row in
                    HStack(spacing: 8) {
                        Image(systemName: row.icon)
                            .font(.caption)
                            .foregroundStyle(PawPulseTheme.brandTeal)
                            .frame(width: 16)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.label)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(row.baselineDays >= 5 ? "\(row.baselineDays) baseline days" : "\(row.baselineDays)/5 days logged")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }

                        Spacer()

                        Text(formatMetricValue(row.baselineMedian, unit: row.unit))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 68, alignment: .trailing)

                        Text(formatMetricValue(row.recent48h, unit: row.unit))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(comparisonColor(for: row))
                            .frame(width: 68, alignment: .trailing)
                    }
                    .padding(.vertical, 8)

                    if index < comparisons.count - 1 {
                        Divider()
                    }
                }
            }
        }
    }

    private func formatMetricValue(_ value: Double?, unit: String) -> String {
        guard let value, value.isFinite else { return "—" }
        switch unit {
        case "%":
            return String(format: "%.0f%%", value)
        case "ml":
            return String(format: "%.0f ml", value)
        case "g":
            return String(format: "%.0f g", value)
        case "min":
            return String(format: "%.0f min", value)
        case "/5":
            return String(format: "%.1f/5", value)
        default:
            return String(format: "%.1f", value)
        }
    }

    private func comparisonColor(for row: WellnessMetricComparison) -> Color {
        guard let z = row.robustZ else { return .secondary }
        let absZ = abs(z)
        if absZ >= 2.5 { return SafetyFlagLevel.elevated.tint }
        if absZ >= 1.5 { return WellnessRiskLevel.watch.tint }
        return .primary
    }

    // MARK: - Confidence & Logging Tips

    private func confidenceAndTipsCard(_ currentExtraction: WellnessFeatureExtraction) -> some View {
        let pct = Int((currentExtraction.dataConfidence * 100).rounded())
        return HealthCard(
            title: "Data Confidence",
            icon: "checkmark.seal",
            tint: PawPulseTheme.brandTeal,
            trailingText: "\(pct)%"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.08))
                        Capsule()
                            .fill(PawPulseTheme.brandTeal)
                            .frame(width: proxy.size.width * CGFloat(min(1, max(0, currentExtraction.dataConfidence))))
                    }
                }
                .frame(height: 8)

                Text("\(currentExtraction.baselineAvailableCount) of 7 core metrics have enough baseline and recent logs.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !currentExtraction.loggingTips.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(currentExtraction.loggingTips, id: \.self) { tip in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                    .padding(.top, 2)
                                Text(tip)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Feedback Buttons

    private func feedbackCard(_ current: WellnessAssessment) -> some View {
        HealthCard(
            title: "Help Personalize Alerts",
            icon: "hand.thumbsup.fill",
            tint: PawPulseTheme.brandTeal,
            trailingText: dogFeedback.isEmpty ? nil : "\(dogFeedback.count) saved"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Text("How does today's heads-up compare with how \(dog.name) actually seems?")
                    .font(.subheadline)
                    .foregroundStyle(.primary)

                TextField("Optional note (e.g., skipped breakfast, extra sleepy)", text: $feedbackNote)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)

                HStack(spacing: 10) {
                    Button {
                        submitFeedback(for: current, wasUseful: true)
                    } label: {
                        Text("👍 Something was off")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.orange)
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        submitFeedback(for: current, wasUseful: false)
                    } label: {
                        Text("👎 My dog was fine")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(PawPulseTheme.brandTeal.opacity(0.14))
                            )
                    }
                    .buttonStyle(.plain)
                }

                if let feedbackConfirmation {
                    Text(feedbackConfirmation)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.green)
                }
            }
        }
    }

    private func submitFeedback(for current: WellnessAssessment, wasUseful: Bool) {
        WellnessEngine.recordFeedback(
            for: current,
            wasUseful: wasUseful,
            note: feedbackNote,
            context: modelContext
        )
        let latestFeedback = ((try? modelContext.fetch(FetchDescriptor<WellnessFeedback>())) ?? [])
            .filter { $0.dogID == dog.id }
        let updatedState = WellnessEngine.retrain(dog: dog, feedback: latestFeedback, context: modelContext)
        feedbackNote = ""
        feedbackTrigger += 1
        feedbackConfirmation = "Saved! Model updated (\(updatedState.modelKind.displayName), \(updatedState.trainingExampleCount) examples)."
    }

    // MARK: - Model Info

    private func modelInfoCard(_ current: WellnessAssessment) -> some View {
        let state = modelState
        let kind = WellnessModelKind(rawValue: current.modelKind) ?? .prior

        return HealthCard(
            title: "Model Info",
            icon: "cpu",
            tint: .indigo,
            trailingText: "On-device"
        ) {
            VStack(spacing: 8) {
                infoRow("Active Model", value: kind.displayName)
                infoRow(
                    "Labeled Examples",
                    value: state.map { "\($0.trainingExampleCount) (\($0.positiveExampleCount) positive)" } ?? "0"
                )
                if let valLoss = state?.validationLogLoss {
                    infoRow("Validation Log-Loss", value: String(format: "%.3f", valLoss))
                }
                infoRow(
                    "Last Trained",
                    value: state?.lastTrainedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet trained"
                )
            }
        }
    }

    private func infoRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
        }
    }

    // MARK: - How This Works & Disclaimer

    private var howItWorksCard: some View {
        HealthCard {
            DisclosureGroup(isExpanded: $showHowItWorks) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("PawPulse compares \(dog.name)'s last 48 hours of care logs against \(dog.name)'s own 28-day median baseline (excluding the most recent 2 days so developing changes don't blend into the baseline).")
                    Text("Missing logs are never treated as zero — they lower the confidence indicator instead. Deterministic safety rules (such as refusing meals for 24h, active severe symptoms, repeated vomiting/diarrhea, significant weight loss, or doubled water intake) always override the score.")
                    Text("Everything runs privately on this iPhone. As you log more history and tap feedback buttons, PawPulse starts with a vet-heuristic prior, personalizes with logistic regression at 20+ examples (3+ positive), and upgrades to a tiny neural network at 60+ examples (8+ positive) only when it beats logistic regression by more than 5% on held-out days.")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(PawPulseTheme.brandTeal)
                    Text("How This Works")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
            }
        }
    }

    private var disclaimerBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "stethoscope")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(WellnessEngine.disclaimerText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
    }
}
