import Photos
import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct AddEditDogView: View {
    var dog: Dog? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var name: String = ""
    @State private var breed: String = ""
    @State private var sex: DogSex = .unknown
    @State private var isSpayedOrNeutered: Bool = false
    @State private var birthDate: Date = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
    @State private var hasAdoptionDate: Bool = false
    @State private var adoptionDate: Date = Date()
    @State private var microchipNumber: String = ""
    @State private var insuranceProvider: String = ""
    @State private var insurancePolicyNumber: String = ""
    @State private var initialWeightText: String = ""
    @State private var targetMinWeightText: String = ""
    @State private var targetMaxWeightText: String = ""
    @State private var accentColor: DogAccentColor = .teal
    @State private var notes: String = ""

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var isProcessingPhoto: Bool = false
    @State private var didPopulateFields: Bool = false

    private var isEditing: Bool { dog != nil }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var fixedToggleTitle: String {
        switch sex {
        case .female: return "Spayed"
        case .male: return "Neutered"
        case .unknown: return "Spayed / Neutered"
        }
    }

    private var initialWeightValidation: WeightParseResult {
        parseOptionalWeightKg(initialWeightText)
    }

    private var targetMinValidation: WeightParseResult {
        parseOptionalWeightKg(targetMinWeightText)
    }

    private var targetMaxValidation: WeightParseResult {
        parseOptionalWeightKg(targetMaxWeightText)
    }

    private var validationErrorMessage: String? {
        if !isEditing, case .invalid = initialWeightValidation {
            return "Initial weight must be a positive number."
        }
        if case .invalid = targetMinValidation {
            return "Target min weight must be a positive number."
        }
        if case .invalid = targetMaxValidation {
            return "Target max weight must be a positive number."
        }
        if case .value(let minKg) = targetMinValidation,
           case .value(let maxKg) = targetMaxValidation,
           minKg > maxKg {
            return "Target min weight cannot exceed target max weight."
        }
        return nil
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && validationErrorMessage == nil && !isProcessingPhoto
    }

    var body: some View {
        NavigationStack {
            Form {
                photoSection

                Group {
                Section("Basic Info") {
                    TextField("Name (required)", text: $name)
                        .textInputAutocapitalization(.words)

                    TextField("Breed (e.g. Golden Retriever)", text: $breed)
                        .textInputAutocapitalization(.words)

                    Picker("Sex", selection: $sex) {
                        ForEach(DogSex.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Toggle(fixedToggleTitle, isOn: $isSpayedOrNeutered)

                    DatePicker("Birth Date", selection: $birthDate, in: ...Date(), displayedComponents: .date)

                    Toggle("Add Adoption Date", isOn: $hasAdoptionDate)

                    if hasAdoptionDate {
                        DatePicker("Adoption Date", selection: $adoptionDate, in: ...Date(), displayedComponents: .date)
                    }
                }

                Section {
                    if !isEditing {
                        weightFieldRow(title: "Current Weight", text: $initialWeightText)
                    }

                    weightFieldRow(title: "Target Min", text: $targetMinWeightText)
                    weightFieldRow(title: "Target Max", text: $targetMaxWeightText)
                } header: {
                    Text("Weight (\(appState.weightUnit.rawValue))")
                } footer: {
                    if let error = validationErrorMessage {
                        Text(error)
                            .foregroundStyle(.red)
                    } else if !isEditing {
                        Text("Entering a current weight creates an initial entry in Weight History.")
                    }
                }

                Section("Identification & Insurance") {
                    TextField("Microchip Number", text: $microchipNumber)
                        .font(.body.monospaced())
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()

                    TextField("Insurance Provider", text: $insuranceProvider)
                        .textInputAutocapitalization(.words)

                    TextField("Policy Number", text: $insurancePolicyNumber)
                        .font(.body.monospaced())
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }

                accentColorSection

                Section("Notes") {
                    TextField("Diet, temperament, clinic notes...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isEditing ? "Edit Dog" : "Add Dog")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveDog()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
            .onAppear {
                populateIfNeeded()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                loadPhoto(from: newItem)
            }
        }
    }

    // MARK: - Subviews

    private var photoSection: some View {
        Section {
            VStack(spacing: 12) {
                ZStack {
                    if let data = selectedPhotoData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 96, height: 96)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(accentColor.color.opacity(0.18))
                            .frame(width: 96, height: 96)
                            .overlay {
                                if trimmedName.isEmpty {
                                    Image(systemName: "pawprint.fill")
                                        .font(.system(size: 36))
                                        .foregroundStyle(accentColor.color)
                                } else {
                                    Text(String(trimmedName.prefix(1)).uppercased())
                                        .font(.system(size: 40, weight: .bold))
                                        .foregroundStyle(accentColor.color)
                                }
                            }
                    }

                    if isProcessingPhoto {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 96, height: 96)
                            .overlay {
                                ProgressView()
                            }
                    }
                }
                .overlay(
                    Circle()
                        .stroke(accentColor.color, lineWidth: 2.5)
                )

                HStack(spacing: 16) {
                    PhotosPicker(
                        selection: $selectedPhotoItem,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        Label(selectedPhotoData == nil ? "Choose Photo" : "Change Photo", systemImage: "photo.on.rectangle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                    }
                    .buttonStyle(.plain)

                    if selectedPhotoData != nil || isProcessingPhoto {
                        Button(role: .destructive) {
                            selectedPhotoItem = nil
                            selectedPhotoData = nil
                            isProcessingPhoto = false
                        } label: {
                            Text("Remove")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .listRowBackground(Color.clear)
    }

    private var accentColorSection: some View {
        Section("Profile Accent Color") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(DogAccentColor.allCases) { option in
                        let isSelected = accentColor == option
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                accentColor = option
                            }
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle()
                                        .fill(option.color)
                                        .frame(width: 38, height: 38)

                                    if isSelected {
                                        Image(systemName: "checkmark")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .padding(3)
                                .overlay(
                                    Circle()
                                        .stroke(isSelected ? option.color : .clear, lineWidth: 2)
                                )

                                Text(option.displayName)
                                    .font(.caption2.weight(isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(option.displayName) accent color")
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func weightFieldRow(title: String, text: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("Optional", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            Text(appState.weightUnit.rawValue)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions & Helpers

    private func populateIfNeeded() {
        guard !didPopulateFields else { return }
        didPopulateFields = true

        guard let dog else { return }
        name = dog.name
        breed = dog.breed
        sex = dog.sex
        isSpayedOrNeutered = dog.isSpayedOrNeutered
        birthDate = dog.birthDate
        if let existingAdoption = dog.adoptionDate {
            hasAdoptionDate = true
            adoptionDate = existingAdoption
        } else {
            hasAdoptionDate = false
        }
        microchipNumber = dog.microchipNumber
        insuranceProvider = dog.insuranceProvider
        insurancePolicyNumber = dog.insurancePolicyNumber
        accentColor = dog.accentColor
        notes = dog.notes
        selectedPhotoData = dog.photoData

        if let minKg = dog.targetMinWeightKg {
            targetMinWeightText = String(format: "%.1f", appState.weightUnit.convertFromKg(minKg))
        }
        if let maxKg = dog.targetMaxWeightKg {
            targetMaxWeightText = String(format: "%.1f", appState.weightUnit.convertFromKg(maxKg))
        }
    }

    private func loadPhoto(from item: PhotosPickerItem?) {
        guard let item else { return }
        isProcessingPhoto = true

        Task {
            let compressed: Data?
            if let data = try? await item.loadTransferable(type: Data.self) {
                compressed = Self.compressImageData(data, maxDimension: 800, quality: 0.78)
            } else {
                compressed = nil
            }

            await MainActor.run {
                if selectedPhotoItem == item {
                    if let compressed {
                        selectedPhotoData = compressed
                    }
                    isProcessingPhoto = false
                }
            }
        }
    }

    private static func compressImageData(_ rawData: Data, maxDimension: CGFloat, quality: CGFloat) -> Data? {
        guard let image = UIImage(data: rawData) else { return nil }
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return nil }

        let maxSide = max(originalSize.width, originalSize.height)
        let scaleFactor = maxSide > maxDimension ? (maxDimension / maxSide) : 1.0
        let targetSize = CGSize(
            width: round(originalSize.width * scaleFactor),
            height: round(originalSize.height * scaleFactor)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    private func parseOptionalWeightKg(_ text: String) -> WeightParseResult {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty else { return .empty }
        guard let value = Double(normalized), value.isFinite, value > 0 else { return .invalid }
        return .value(appState.weightUnit.convertToKg(value))
    }

    private func saveDog() {
        let minKg: Double?
        if case .value(let v) = targetMinValidation { minKg = v } else { minKg = nil }
        let maxKg: Double?
        if case .value(let v) = targetMaxValidation { maxKg = v } else { maxKg = nil }

        let resolvedAdoption: Date? = hasAdoptionDate ? adoptionDate : nil
        let cleanBreed = breed.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanChip = microchipNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanProvider = insuranceProvider.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPolicy = insurancePolicyNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let dog {
            dog.name = trimmedName
            dog.breed = cleanBreed
            dog.sex = sex
            dog.isSpayedOrNeutered = isSpayedOrNeutered
            dog.birthDate = birthDate
            dog.adoptionDate = resolvedAdoption
            dog.microchipNumber = cleanChip
            dog.insuranceProvider = cleanProvider
            dog.insurancePolicyNumber = cleanPolicy
            dog.targetMinWeightKg = minKg
            dog.targetMaxWeightKg = maxKg
            dog.accentColor = accentColor
            dog.notes = cleanNotes
            dog.photoData = selectedPhotoData
            dog.updatedAt = Date()
        } else {
            let newDog = Dog(
                name: trimmedName,
                breed: cleanBreed,
                sex: sex,
                isSpayedOrNeutered: isSpayedOrNeutered,
                birthDate: birthDate,
                adoptionDate: resolvedAdoption,
                microchipNumber: cleanChip,
                insuranceProvider: cleanProvider,
                insurancePolicyNumber: cleanPolicy,
                targetMinWeightKg: minKg,
                targetMaxWeightKg: maxKg,
                accentColor: accentColor,
                notes: cleanNotes,
                photoData: selectedPhotoData
            )
            modelContext.insert(newDog)

            if case .value(let weightKg) = initialWeightValidation {
                let caregiver = appState.caregiverName.trimmingCharacters(in: .whitespacesAndNewlines)
                let initialEntry = WeightEntry(
                    date: Date(),
                    weightKg: weightKg,
                    notes: "Initial weight",
                    loggedBy: caregiver.isEmpty ? "Me" : caregiver
                )
                modelContext.insert(initialEntry)
                initialEntry.dog = newDog
            }

            appState.selectDog(newDog)
        }

        try? modelContext.save()
        dismiss()
    }
}

private enum WeightParseResult {
    case empty
    case value(Double)
    case invalid
}
