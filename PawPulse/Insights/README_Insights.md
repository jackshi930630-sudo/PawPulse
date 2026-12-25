# PawPulse Insights — Early Wellness Alert

On-device, non-diagnostic early-warning system that compares each dog **only against its own personal baseline** (no breed or size assumptions).

## Architecture

| File | Responsibility |
| --- | --- |
| `Models/InsightModels.swift` | CloudKit-safe SwiftData models (`WellnessFeedback`, `DogWellnessModelState`) referencing dogs by `dogID: UUID` |
| `Insights/WellnessFeatureExtractor.swift` | Daily aggregation, 28-day robust median/MAD baseline, directional feature vector (`schemaVersion = 1`), confidence score, and explanations |
| `Insights/WellnessModels.swift` | Pure-Swift `LogisticRegressionModel`, `TinyMLP` (`9 → 8 tanh → 1 sigmoid`), math utilities, and deterministic `SplitMix64` PRNG |
| `Insights/WellnessSafetyRules.swift` | Deterministic veterinary safety checks that always override ML risk levels |
| `Insights/WellnessEngine.swift` | Assessment orchestration, weak-supervision labeling, model selection/persistence, 30-day score history, and feedback capture |
| `Views/Insights/WellnessInsightCard.swift` | Compact dashboard card and reusable score ring gauge |
| `Views/Insights/WellnessInsightsView.swift` | Detailed view with gauge, factors, 30-day chart, baseline table, feedback buttons, and model info |

## Daily Aggregation & Missing Data

`DailyWellnessSnapshot` aggregates each calendar day into optional metrics:
- `mealCount`, `meanAppetitePercent` (prefers `appetitePercent`, falls back to meal `rating` 1–5 mapped to 20–100%), `foodGrams`
- `waterMl` (via `CareQuantityUnit.toMilliliters`), `waterLogCount`
- `walkMinutes`, `walkCount`
- `meanEnergy` (mood `rating` 1–5)
- `pottyCount`, `abnormalStoolFraction` (`.loose` or `.hard` over non-`.peeOnly` stool logs)
- `symptomBurden` (sum of `SeverityLevel.numericValue` for symptoms logged that day)
- `missedMedDoses` (expected minus logged for active once/twice daily meds, floored at 0)
- `loggingCoverage` (fraction of `{meal, water, walk, mood, potty}` with ≥ 1 log)

Unlogged metrics stay `nil` and are **never imputed as zero**. Missing baseline/recent metrics contribute `0` to the risk vector while lowering `dataConfidence`.

## Personal Baseline & Feature Vector (`featureSchemaVersion = 1`)

- **Baseline window**: 28 calendar days ending 2 days before the assessment day (offsets `−29…−2`) so developing illness does not contaminate the baseline. Requires ≥ 5 logged days per metric.
- **Robust scale**: `max(1.4826 * MAD, floor)` with per-metric floors (appetite `5%`, water `max(50 ml, 10% of median)`, walk `5 min`, energy `0.5`, meal/potty count `0.5`, stool fraction `0.1`).
- **Recent window**: mean across assessment day `D` and `D−1` (48 h) over logged days only.
- **Robust z-score**: `(recent − median) / scale`, clipped to `[−5, 5]`.

Fixed 9-feature directional vector:
1. `appetiteDrop = max(0, −z_appetite)`
2. `mealCountDrop = max(0, −z_meals)`
3. `waterChange = |z_water|`
4. `energyDrop = max(0, −z_energy)`
5. `walkDrop = max(0, −z_walk)`
6. `pottyChange = |z_potty|`
7. `stoolAbnormalRise = max(0, z_stool)`
8. `symptomBurden48h` (raw sum across `D−1` and `D`, capped at `6`)
9. `missedDoses48h` (raw sum across `D−1` and `D`, capped at `4`)

## Labels & Models

### Weak Supervision + Explicit Feedback
Over the past 180 days (requiring at least one computable baseline metric):
- **Positive (`1.0`, weight `1.0`)**: a `SymptomEntry` with severity ≥ `.moderate` or a `.sickVisit` / `.emergency` `VetVisit` falls in `(D, D + 3 days]`.
- **Negative (`0.0`, weight `1.0`)**: no such event in `[D − 7, D + 7]`, `D + 7 <= today`, and `loggingCoverage >= 0.4`.
- **Explicit feedback (`WellnessFeedback`, weight `3.0`)**: stored feature vector snapshot with `wasUseful` (`true` = positive, `false` = negative).

### Selection Gates
1. **Baseline Prior (`"prior"`)**: cold-start vet-heuristic logistic weights with bias `−3.2` (≈ 3.9% all-zero probability). Used until ≥ 20 labeled examples with ≥ 3 positives.
2. **Personal Logistic (`"logistic"`)**: full-batch gradient descent with class weighting and L2 regularization pulling weights **toward the prior**.
3. **Tiny MLP (`"mlp"`)**: `9 → 8 (tanh) → 1 (sigmoid)`, deterministic `SplitMix64` init, mini-batch SGD with L2 and early stopping. Enabled only when ≥ 60 labeled examples with ≥ 8 positives **and** held-out (last 25%, time-ordered) log-loss beats logistic regression by > 5%.

## Safety Rules (Always Override)

1. ≥ 2 meals logged in 24h all at `appetitePercent == 0` → **Urgent** ("Hasn't eaten in 24h — contact your vet.")
2. ≥ 3 loose/diarrhea potty logs in 24h or ≥ 2 vomiting symptoms in 24h → **Elevated** (**Urgent** if both)
3. Any active `SymptomEntry` with `.severe` severity → **Urgent**
4. Energy rating `1/5` on ≥ 2 mood logs in 24h → **Elevated**
5. Weight drop ≥ 5% (**Elevated**) or ≥ 10% (**Urgent**) vs median weight 30–90 days ago
6. Water intake > 2× personal median for 2 consecutive logged days → **Elevated**

## Limitations

- PawPulse Insights is **a heads-up, not a diagnosis**. Always contact a veterinarian if worried.
- Accuracy depends on consistent logging (especially meal `appetitePercent`, water volume, energy, and stool quality).
- Small per-dog datasets may trigger noisy weak-supervision labels; prior-pull regularization and time-ordered validation gates help guard against overfitting.
- Scheduled once/twice daily medications may count as missed on the current day before the evening dose is logged.
