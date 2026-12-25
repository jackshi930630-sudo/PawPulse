import SwiftData
import SwiftUI

// MARK: - Risk Level UI Styling

extension WellnessRiskLevel {
    var tint: Color {
        switch self {
        case .insufficientData: return .secondary
        case .normal: return .green
        case .watch: return Color(red: 0.90, green: 0.58, blue: 0.12)
        case .elevated: return Color(red: 0.92, green: 0.39, blue: 0.12)
        case .urgent: return .red
        }
    }

    var icon: String {
        switch self {
        case .insufficientData: return "hourglass"
        case .normal: return "checkmark.shield.fill"
        case .watch: return "eye.fill"
        case .elevated: return "exclamationmark.circle.fill"
        case .urgent: return "exclamationmark.triangle.fill"
        }
    }
}

extension SafetyFlagLevel {
    var tint: Color {
        switch self {
        case .elevated: return Color(red: 0.92, green: 0.39, blue: 0.12)
        case .urgent: return .red
        }
    }
}

// MARK: - Reusable Score Ring Gauge

struct WellnessScoreRing: View {
    let score: Double
    let level: WellnessRiskLevel
    var size: CGFloat = 60
    var lineWidth: CGFloat = 6.5

    private var clampedScore: Double {
        min(100, max(0, score))
    }

    private var trimProgress: Double {
        if level == .insufficientData {
            return 0
        }
        return max(0.03, clampedScore / 100.0)
    }

    private var centerText: String {
        if level == .insufficientData {
            return "—"
        }
        return "\(Int(clampedScore.rounded()))"
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(level.tint.opacity(0.16), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: trimProgress)
                .stroke(
                    level.tint,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.45), value: trimProgress)

            VStack(spacing: 0) {
                Text(centerText)
                    .font(.system(size: size * 0.31, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(level == .insufficientData ? Color.secondary : Color.primary)
                if level != .insufficientData && size >= 84 {
                    Text("/ 100")
                        .font(.system(size: max(10, size * 0.11), weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            level == .insufficientData
                ? "Wellness score learning baseline"
                : "Wellness alert score \(Int(clampedScore.rounded())) out of 100, \(level.displayTitle)"
        )
    }
}

// MARK: - Dashboard Summary Card

struct WellnessInsightCard: View {
    let dog: Dog

    @Query private var allModelStates: [DogWellnessModelState]

    private var modelState: DogWellnessModelState? {
        allModelStates.first { $0.dogID == dog.id }
    }

    private var assessment: WellnessAssessment {
        WellnessEngine.assess(dog: dog, on: Date(), modelState: modelState)
    }

    var body: some View {
        let current = assessment
        let urgentFlags = current.safetyFlags.filter { $0.level == .urgent }
        let elevatedFlags = current.safetyFlags.filter { $0.level == .elevated }

        NavigationLink {
            WellnessInsightsView(dog: dog)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                cardHeader(current)
                safetyBanner(urgentFlags: urgentFlags, elevatedFlags: elevatedFlags)
                mainSummaryRow(current)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .fill(PawPulseTheme.cardMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(
                        cardBorderColor(for: current.level),
                        lineWidth: current.level == .urgent ? 1.5 : 1
                    )
            )
            .shadow(color: Color.black.opacity(0.03), radius: 8, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func cardHeader(_ current: WellnessAssessment) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "waveform.path.ecg")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(current.level.tint)
            Text("Early Wellness Alert")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(current.level.tint)
            Spacer(minLength: 8)
            StatusPill(
                text: current.level.displayTitle,
                color: current.level.tint,
                icon: current.level.icon
            )
        }
    }

    @ViewBuilder
    private func safetyBanner(urgentFlags: [SafetyFlag], elevatedFlags: [SafetyFlag]) -> some View {
        if let topUrgent = urgentFlags.first {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: topUrgent.icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(topUrgent.message)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.red)
            )
        } else if let topElevated = elevatedFlags.first {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: topElevated.icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SafetyFlagLevel.elevated.tint)
                Text(topElevated.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SafetyFlagLevel.elevated.tint.opacity(0.12))
            )
        }
    }

    private func mainSummaryRow(_ current: WellnessAssessment) -> some View {
        HStack(alignment: .center, spacing: 14) {
            WellnessScoreRing(score: current.riskScore, level: current.level, size: 62, lineWidth: 6.5)

            VStack(alignment: .leading, spacing: 5) {
                Text(current.headline)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                if current.topFactors.isEmpty {
                    Text(
                        current.level == .insufficientData
                            ? "\(current.daysOfHistory)/\(WellnessEngine.minHistoryDaysForScore) days logged for baseline"
                            : "Signals look steady vs personal baseline"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                } else {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(current.topFactors.prefix(2)) { factor in
                            HStack(spacing: 5) {
                                Image(systemName: factor.icon)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(current.level.tint)
                                Text(factor.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                confidenceBar(confidence: current.dataConfidence)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }

    private func confidenceBar(confidence: Double) -> some View {
        let clampedConfidence = CGFloat(min(1.0, max(0.0, confidence)))
        let pct = Int((min(1.0, max(0.0, confidence)) * 100).rounded())
        let label = confidence >= 0.7 ? "High (\(pct)%)" : (confidence >= 0.4 ? "Medium (\(pct)%)" : "Low (\(pct)%)")
        return HStack(spacing: 6) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(PawPulseTheme.brandTeal.opacity(0.85))
                        .frame(width: max(2, proxy.size.width * clampedConfidence))
                }
            }
            .frame(width: 44, height: 4)

            Text("Confidence: \(label)")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.tertiary)
        }
        .padding(.top, 2)
    }

    private func cardBorderColor(for level: WellnessRiskLevel) -> Color {
        switch level {
        case .urgent:
            return Color.red.opacity(0.55)
        case .elevated, .watch:
            return level.tint.opacity(0.32)
        case .normal, .insufficientData:
            return Color.primary.opacity(0.05)
        }
    }
}
