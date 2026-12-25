import Foundation

/// A single labeled example used to fit per-dog Early Wellness Alert models.
struct WellnessTrainingExample: Equatable {
    let features: [Double]
    /// `1.0` for positive (event followed / user confirmed something was off), `0.0` for negative.
    let label: Double
    /// Sample importance weight (e.g. `1.0` for weak supervision, `3.0` for explicit feedback).
    let weight: Double
    let date: Date
}

/// Shared pure-Swift math utilities and deterministic PRNG for on-device wellness modeling.
enum WellnessMath {
    static let featureSchemaVersion: Int = 1
    static let featureCount: Int = 9

    static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        Swift.min(upper, Swift.max(lower, value))
    }

    static func sigmoid(_ z: Double) -> Double {
        if !z.isFinite {
            return z >= 0 ? 1.0 : 0.0
        }
        if z >= 0 {
            let expNeg = exp(-z)
            return 1.0 / (1.0 + expNeg)
        } else {
            let expPos = exp(z)
            return expPos / (1.0 + expPos)
        }
    }

    static func binaryLogLoss(yTrue: Double, yProb: Double) -> Double {
        let eps = 1e-7
        let p = clamp(yProb, min: eps, max: 1.0 - eps)
        let y = clamp(yTrue, min: 0.0, max: 1.0)
        return -(y * log(p) + (1.0 - y) * log(1.0 - p))
    }

    static func meanWeightedLogLoss(
        probabilities: [Double],
        examples: [WellnessTrainingExample]
    ) -> Double {
        let count = Swift.min(probabilities.count, examples.count)
        guard count > 0 else { return 0.0 }
        var totalLoss = 0.0
        var totalWeight = 0.0
        for idx in 0..<count {
            let w = Swift.max(0.0, examples[idx].weight)
            totalLoss += w * binaryLogLoss(yTrue: examples[idx].label, yProb: probabilities[idx])
            totalWeight += w
        }
        return totalWeight > 0 ? totalLoss / totalWeight : 0.0
    }

    static func median(_ values: [Double]) -> Double? {
        let finite = values.filter { $0.isFinite }.sorted()
        guard !finite.isEmpty else { return nil }
        let mid = finite.count / 2
        if finite.count % 2 == 1 {
            return finite[mid]
        }
        return 0.5 * (finite[mid - 1] + finite[mid])
    }

    /// Computes balanced class weights multiplied by each example's sample weight.
    /// Caps class multipliers to prevent extreme gradients when positives are sparse.
    static func effectiveWeights(for examples: [WellnessTrainingExample]) -> [Double] {
        var posWeight = 0.0
        var negWeight = 0.0
        for ex in examples {
            let w = Swift.max(0.0, ex.weight)
            if ex.label >= 0.5 {
                posWeight += w
            } else {
                negWeight += w
            }
        }
        let total = posWeight + negWeight
        guard posWeight > 0, negWeight > 0, total > 0 else {
            return examples.map { Swift.max(0.0, $0.weight) }
        }
        let posScale = clamp(total / (2.0 * posWeight), min: 0.25, max: 6.0)
        let negScale = clamp(total / (2.0 * negWeight), min: 0.25, max: 6.0)
        return examples.map { ex in
            let w = Swift.max(0.0, ex.weight)
            return w * (ex.label >= 0.5 ? posScale : negScale)
        }
    }

    /// Deterministic SplitMix64 generator for reproducible initialization, shuffling, and demo seeding.
    struct SplitMix64: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            self.state = seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }

        mutating func nextUnitDouble() -> Double {
            let value = next() >> 11
            return Double(value) * (1.0 / Double(UInt64(1) << 53))
        }

        mutating func nextInt(in range: ClosedRange<Int>) -> Int {
            let span = UInt64(max(0, range.upperBound - range.lowerBound)) &+ 1
            guard span > 0 else { return range.lowerBound }
            return range.lowerBound + Int(next() % span)
        }
    }
}

/// Logistic regression model with vet-heuristic prior regularization and additive log-odds explainability.
struct LogisticRegressionModel: Codable, Equatable {
    static let featureCount: Int = WellnessMath.featureCount
    static let schemaVersion: Int = WellnessMath.featureSchemaVersion

    var weights: [Double]
    var bias: Double

    /// Hand-set cold-start prior weights (vet heuristic).
    /// Feature order:
    /// 0: appetiteDrop, 1: mealCountDrop, 2: waterChange, 3: energyDrop, 4: walkDrop,
    /// 5: pottyChange, 6: stoolAbnormalRise, 7: symptomBurden48h, 8: missedDoses48h
    /// All-zero vector probability: sigmoid(-3.2) ≈ 3.9%.
    static let defaultPrior = LogisticRegressionModel(
        weights: [
            0.34, // appetiteDrop
            0.16, // mealCountDrop
            0.22, // waterChange
            0.30, // energyDrop
            0.18, // walkDrop
            0.12, // pottyChange
            0.28, // stoolAbnormalRise
            0.26, // symptomBurden48h
            0.10  // missedDoses48h
        ],
        bias: -3.2
    )

    init(weights: [Double], bias: Double) {
        self.weights = weights
        self.bias = bias
    }

    var isValid: Bool {
        weights.count == Self.featureCount &&
        bias.isFinite &&
        weights.allSatisfy { $0.isFinite }
    }

    func logit(_ features: [Double]) -> Double {
        var total = bias
        let n = Swift.min(weights.count, features.count)
        for idx in 0..<n {
            let x = features[idx].isFinite ? features[idx] : 0.0
            total += weights[idx] * x
        }
        return total
    }

    func predictProbability(_ features: [Double]) -> Double {
        WellnessMath.sigmoid(logit(features))
    }

    /// Elementwise `w_i * x_i` log-odds contribution for each feature.
    func contributions(_ features: [Double]) -> [Double] {
        var result = Array(repeating: 0.0, count: weights.count)
        let n = Swift.min(weights.count, features.count)
        for idx in 0..<n {
            let x = features[idx].isFinite ? features[idx] : 0.0
            result[idx] = weights[idx] * x
        }
        return result
    }

    /// Full-batch gradient descent with class weighting and L2 regularization pulling weights toward `prior`.
    mutating func train(
        examples: [WellnessTrainingExample],
        prior: LogisticRegressionModel = .defaultPrior,
        epochs: Int = 300,
        learningRate: Double = 0.08,
        l2TowardPrior: Double = 0.15
    ) {
        guard !examples.isEmpty, epochs > 0, learningRate > 0 else { return }
        let d = prior.weights.count
        if weights.count != d {
            weights = prior.weights
            bias = prior.bias
        }

        let effWeights = WellnessMath.effectiveWeights(for: examples)
        let totalEffWeight = effWeights.reduce(0.0, +)
        guard totalEffWeight > 0 else { return }

        let safeL2 = Swift.max(0.0, l2TowardPrior)
        let regScale = safeL2 / Swift.max(1.0, totalEffWeight)
        let biasRegScale = 0.1 * regScale

        for _ in 0..<epochs {
            var gradW = Array(repeating: 0.0, count: d)
            var gradB = 0.0

            for (exIdx, ex) in examples.enumerated() {
                let ew = effWeights[exIdx]
                guard ew > 0 else { continue }
                let p = predictProbability(ex.features)
                let error = p - WellnessMath.clamp(ex.label, min: 0.0, max: 1.0)
                let scaledErr = ew * error
                gradB += scaledErr
                let n = Swift.min(d, ex.features.count)
                for j in 0..<n {
                    let x = ex.features[j].isFinite ? ex.features[j] : 0.0
                    gradW[j] += scaledErr * x
                }
            }

            let invW = 1.0 / totalEffWeight
            for j in 0..<d {
                let stepGrad = gradW[j] * invW + regScale * (weights[j] - prior.weights[j])
                weights[j] -= learningRate * stepGrad
                weights[j] = WellnessMath.clamp(weights[j], min: -5.0, max: 5.0)
            }
            let stepBiasGrad = gradB * invW + biasRegScale * (bias - prior.bias)
            bias -= learningRate * stepBiasGrad
            bias = WellnessMath.clamp(bias, min: -8.0, max: 8.0)
        }
    }
}

/// Compact 9 → 8 (tanh) → 1 (sigmoid) MLP for nonlinear personalization once sufficient labels exist.
struct TinyMLP: Codable, Equatable {
    static let defaultInputSize: Int = WellnessMath.featureCount
    static let defaultHiddenSize: Int = 8
    static let schemaVersion: Int = WellnessMath.featureSchemaVersion

    let inputSize: Int
    let hiddenSize: Int
    /// Row-major matrix of shape `(hiddenSize, inputSize)`.
    var w1: [Double]
    var b1: [Double]
    var w2: [Double]
    var b2: Double

    init(
        inputSize: Int = TinyMLP.defaultInputSize,
        hiddenSize: Int = TinyMLP.defaultHiddenSize,
        w1: [Double],
        b1: [Double],
        w2: [Double],
        b2: Double
    ) {
        self.inputSize = inputSize
        self.hiddenSize = hiddenSize
        self.w1 = w1
        self.b1 = b1
        self.w2 = w2
        self.b2 = b2
    }

    var isValid: Bool {
        inputSize == Self.defaultInputSize &&
        hiddenSize > 0 &&
        w1.count == hiddenSize * inputSize &&
        b1.count == hiddenSize &&
        w2.count == hiddenSize &&
        b2.isFinite &&
        w1.allSatisfy { $0.isFinite } &&
        b1.allSatisfy { $0.isFinite } &&
        w2.allSatisfy { $0.isFinite }
    }

    static func randomInitialized(
        inputSize: Int = TinyMLP.defaultInputSize,
        hiddenSize: Int = TinyMLP.defaultHiddenSize,
        seed: UInt64 = 42
    ) -> TinyMLP {
        var rng = WellnessMath.SplitMix64(seed: seed)
        let limit1 = sqrt(6.0 / Double(inputSize + hiddenSize))
        let limit2 = sqrt(6.0 / Double(hiddenSize + 1))

        var w1: [Double] = []
        w1.reserveCapacity(hiddenSize * inputSize)
        for _ in 0..<(hiddenSize * inputSize) {
            w1.append((rng.nextUnitDouble() * 2.0 - 1.0) * limit1)
        }

        let b1 = Array(repeating: 0.0, count: hiddenSize)

        var w2: [Double] = []
        w2.reserveCapacity(hiddenSize)
        for _ in 0..<hiddenSize {
            w2.append((rng.nextUnitDouble() * 2.0 - 1.0) * limit2)
        }

        return TinyMLP(
            inputSize: inputSize,
            hiddenSize: hiddenSize,
            w1: w1,
            b1: b1,
            w2: w2,
            b2: -2.0
        )
    }

    private func forward(_ features: [Double]) -> (hidden: [Double], logit: Double, probability: Double) {
        var hidden = Array(repeating: 0.0, count: hiddenSize)
        var z2 = b2
        let featCount = Swift.min(inputSize, features.count)

        for h in 0..<hiddenSize {
            var z1 = b1[h]
            let rowOffset = h * inputSize
            for i in 0..<featCount {
                let x = features[i].isFinite ? features[i] : 0.0
                z1 += w1[rowOffset + i] * x
            }
            let a1 = tanh(z1)
            hidden[h] = a1
            z2 += w2[h] * a1
        }
        return (hidden, z2, WellnessMath.sigmoid(z2))
    }

    func predictProbability(_ features: [Double]) -> Double {
        forward(features).probability
    }

    /// Log-odds input-gradient × input attribution (`(∂logit / ∂x_i) * x_i`) for explainability.
    /// Keeps scale directly comparable to logistic regression's `w_i * x_i` contributions.
    func inputAttributions(_ features: [Double]) -> [Double] {
        let (hidden, _, _) = forward(features)
        var attributions = Array(repeating: 0.0, count: inputSize)
        let featCount = Swift.min(inputSize, features.count)

        for i in 0..<featCount {
            var dLogitDX = 0.0
            for h in 0..<hiddenSize {
                let dtanh = 1.0 - hidden[h] * hidden[h]
                dLogitDX += w2[h] * dtanh * w1[h * inputSize + i]
            }
            let x = features[i].isFinite ? features[i] : 0.0
            attributions[i] = dLogitDX * x
        }
        return attributions
    }

    /// Mini-batch SGD with L2 weight decay, balanced class weighting, deterministic shuffling, and early stopping.
    mutating func train(
        examples: [WellnessTrainingExample],
        validationExamples: [WellnessTrainingExample] = [],
        epochs: Int = 150,
        batchSize: Int = 16,
        learningRate: Double = 0.05,
        l2: Double = 0.01,
        patience: Int = 20,
        seed: UInt64 = 42
    ) {
        guard !examples.isEmpty, epochs > 0, learningRate > 0, batchSize > 0 else { return }

        let trainSet: [WellnessTrainingExample]
        let earlyStopSet: [WellnessTrainingExample]
        if !validationExamples.isEmpty {
            trainSet = examples
            earlyStopSet = validationExamples
        } else if examples.count >= 15 {
            let split = Swift.max(1, Int((Double(examples.count) * 0.8).rounded(.down)))
            trainSet = Array(examples.prefix(split))
            earlyStopSet = Array(examples.suffix(examples.count - split))
        } else {
            trainSet = examples
            earlyStopSet = []
        }

        let effWeights = WellnessMath.effectiveWeights(for: trainSet)
        let safeL2 = Swift.max(0.0, l2)
        var rng = WellnessMath.SplitMix64(seed: seed)
        var indices = Array(0..<trainSet.count)

        var bestLoss = Double.infinity
        var bestSnapshot = self
        var epochsWithoutImprovement = 0

        if !earlyStopSet.isEmpty {
            let initialProbs = earlyStopSet.map { predictProbability($0.features) }
            bestLoss = WellnessMath.meanWeightedLogLoss(probabilities: initialProbs, examples: earlyStopSet)
        }

        for _ in 0..<epochs {
            // Deterministic Fisher-Yates shuffle.
            if indices.count > 1 {
                for i in stride(from: indices.count - 1, through: 1, by: -1) {
                    let j = rng.nextInt(in: 0...i)
                    indices.swapAt(i, j)
                }
            }

            var start = 0
            while start < indices.count {
                let end = Swift.min(start + batchSize, indices.count)
                var gradW1 = Array(repeating: 0.0, count: hiddenSize * inputSize)
                var gradB1 = Array(repeating: 0.0, count: hiddenSize)
                var gradW2 = Array(repeating: 0.0, count: hiddenSize)
                var gradB2 = 0.0
                var batchWeightSum = 0.0

                for pos in start..<end {
                    let exIdx = indices[pos]
                    let ex = trainSet[exIdx]
                    let ew = effWeights[exIdx]
                    guard ew > 0 else { continue }

                    let (hidden, _, prob) = forward(ex.features)
                    let dz2 = ew * (prob - WellnessMath.clamp(ex.label, min: 0.0, max: 1.0))
                    gradB2 += dz2
                    batchWeightSum += ew

                    let featCount = Swift.min(inputSize, ex.features.count)
                    for h in 0..<hiddenSize {
                        gradW2[h] += dz2 * hidden[h]
                        let dtanh = 1.0 - hidden[h] * hidden[h]
                        let dz1 = dz2 * w2[h] * dtanh
                        gradB1[h] += dz1
                        let rowOffset = h * inputSize
                        for i in 0..<featCount {
                            let x = ex.features[i].isFinite ? ex.features[i] : 0.0
                            gradW1[rowOffset + i] += dz1 * x
                        }
                    }
                }

                if batchWeightSum > 0 {
                    let invW = 1.0 / batchWeightSum
                    for h in 0..<hiddenSize {
                        w2[h] -= learningRate * (gradW2[h] * invW + safeL2 * w2[h])
                        b1[h] -= learningRate * (gradB1[h] * invW)
                        let rowOffset = h * inputSize
                        for i in 0..<inputSize {
                            let idx = rowOffset + i
                            w1[idx] -= learningRate * (gradW1[idx] * invW + safeL2 * w1[idx])
                        }
                    }
                    b2 -= learningRate * (gradB2 * invW)
                }

                start = end
            }

            if !earlyStopSet.isEmpty {
                let probs = earlyStopSet.map { predictProbability($0.features) }
                let valLoss = WellnessMath.meanWeightedLogLoss(probabilities: probs, examples: earlyStopSet)
                if valLoss + 1e-5 < bestLoss {
                    bestLoss = valLoss
                    bestSnapshot = self
                    epochsWithoutImprovement = 0
                } else {
                    epochsWithoutImprovement += 1
                    if epochsWithoutImprovement >= patience {
                        break
                    }
                }
            }
        }

        if !earlyStopSet.isEmpty {
            self = bestSnapshot
        }
    }
}
