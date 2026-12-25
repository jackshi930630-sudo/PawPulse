import PhotosUI
import SwiftData
import SwiftUI
import UIKit

struct AskPawPulseView: View {
    let initialDog: Dog?
    private let analyzer: any PetPhotoAnalyzing
    private let isBackendConfigured: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \Dog.createdAt) private var dogs: [Dog]

    @AppStorage("pawpulse.askConsentGiven") private var askConsentGiven: Bool = false

    @State private var selectedDogID: UUID?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var question: String = ""
    @State private var includeHealthContext: Bool = true
    @State private var showContextPreview: Bool = false
    @State private var showCameraPicker: Bool = false
    @State private var showAddDog: Bool = false
    @State private var showConsentSheet: Bool = false
    @State private var pendingAnalyzeAfterConsent: Bool = false
    @State private var isAnalyzing: Bool = false
    @State private var analysis: PetPhotoAnalysis?
    @State private var errorMessage: String?
    @State private var didCopyAnswer: Bool = false
    @State private var feedbackTrigger: Int = 0

    init(
        initialDog: Dog? = nil,
        analyzer: any PetPhotoAnalyzing = PetPhotoAnalyzerFactory.makeDefault(),
        isBackendConfigured: Bool = PetPhotoAnalyzerFactory.isConfigured()
    ) {
        self.initialDog = initialDog
        self.analyzer = analyzer
        self.isBackendConfigured = isBackendConfigured
        _selectedDogID = State(initialValue: initialDog?.id)
    }

    private var selectedDog: Dog? {
        if let id = selectedDogID, let match = dogs.first(where: { $0.id == id }) {
            return match
        }
        return initialDog ?? appState.selectedDog(from: dogs)
    }

    private var currentContext: DogHealthContext? {
        guard includeHealthContext, let dog = selectedDog else { return nil }
        return DogHealthContext.build(from: dog, weightUnit: appState.weightUnit)
    }

    private var canAsk: Bool {
        selectedImage != nil &&
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !isAnalyzing
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !dogs.isEmpty {
                        DogSwitcherHeader(
                            dogs: dogs,
                            selectedDog: selectedDog,
                            onSelect: { dog in
                                selectedDogID = dog.id
                            },
                            onAddDog: {
                                showAddDog = true
                            }
                        )
                    }

                    VStack(spacing: 16) {
                        disclaimerBanner

                        if !isBackendConfigured {
                            notConfiguredBanner
                        }

                        photoCard

                        questionCard

                        if selectedDog != nil {
                            healthContextCard
                        }

                        askButton

                        if let errorMessage {
                            errorCard(errorMessage)
                        }

                        if let analysis {
                            resultCard(analysis)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .pawPulseScreenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Ask PawPulse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sensoryFeedback(.success, trigger: feedbackTrigger)
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await loadPhotoItem(newItem)
                }
            }
            .sheet(isPresented: $showCameraPicker) {
                CameraImagePickerView { captured in
                    selectedImage = captured
                    errorMessage = nil
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showAddDog) {
                AddEditDogView()
            }
            .sheet(isPresented: $showConsentSheet) {
                privacyConsentSheet
            }
        }
    }

    // MARK: - Banners

    private var disclaimerBanner: some View {
        HStack(spacing: 9) {
            Image(systemName: "stethoscope")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PawPulseTheme.brandTeal)
            Text(AskPawPulsePrompts.disclaimerText)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PawPulseTheme.cardMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(PawPulseTheme.brandTeal.opacity(0.22), lineWidth: 1)
        )
    }

    private var notConfiguredBanner: some View {
        HealthCard(
            title: "Not Set Up Yet",
            icon: "wrench.and.screwdriver.fill",
            tint: .orange
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Firebase AI Logic isn't connected in this build yet. You can still preview photos, prompts, and the health profile summary below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("To enable Gemini answers:\n1. Create or link a Firebase project and enable AI Logic (Gemini Developer API).\n2. Register iOS bundle ID `com.pawpulse.doghealth` and add `GoogleService-Info.plist` to the app target.\n3. Enable App Check (App Attest + debug token) and rebuild in Xcode.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text("Full steps: docs/ASK_PAWPULSE_SETUP.md")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(PawPulseTheme.brandTeal)
            }
        }
    }

    // MARK: - Photo Picker Card

    private var photoCard: some View {
        HealthCard(
            title: "Photo",
            icon: "camera.viewfinder",
            tint: PawPulseTheme.brandTeal,
            trailingText: selectedImage == nil ? "Required" : "Ready"
        ) {
            VStack(spacing: 12) {
                if let image = selectedImage {
                    ZStack(alignment: .topTrailing) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                            )

                        Button {
                            selectedImage = nil
                            selectedPhotoItem = nil
                            analysis = nil
                            errorMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.black.opacity(0.55))
                                .padding(8)
                        }
                        .accessibilityLabel("Remove photo")
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.largeTitle)
                            .foregroundStyle(PawPulseTheme.brandTeal.opacity(0.8))
                        Text("Add a clear, well-lit photo of food, a label, skin, stool, or anything you have a question about.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.primary.opacity(0.04))
                    )
                }

                HStack(spacing: 10) {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showCameraPicker = true
                        } label: {
                            Label("Take Photo", systemImage: "camera.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(PawPulseTheme.brandTeal)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("Photo Library", systemImage: "photo.fill")
                            .font(.subheadline.weight(.semibold))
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
            }
        }
    }

    // MARK: - Question Card

    private var questionCard: some View {
        HealthCard(
            title: "Your Question",
            icon: "text.bubble.fill",
            tint: PawPulseTheme.brandTeal
        ) {
            VStack(alignment: .leading, spacing: 10) {
                TextField(
                    "Ask about this photo (e.g., Is this ingredient safe?)",
                    text: $question,
                    axis: .vertical
                )
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 150), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(AskPawPulsePrompts.quickPrompts, id: \.self) { prompt in
                        let isSelected = question == prompt
                        Button {
                            question = prompt
                        } label: {
                            Text(prompt)
                                .font(.caption.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? .white : PawPulseTheme.brandTeal)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? PawPulseTheme.brandTeal : PawPulseTheme.brandTeal.opacity(0.11))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Health Profile Context Card

    private var healthContextCard: some View {
        let preview = selectedDog.map { DogHealthContext.build(from: $0, weightUnit: appState.weightUnit) }

        return HealthCard(
            title: "Dog Health Context",
            icon: "list.clipboard.fill",
            tint: PawPulseTheme.brandTeal
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Toggle(isOn: $includeHealthContext) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Include health profile")
                            .font(.subheadline.weight(.medium))
                        Text(
                            selectedDog.map { "Shares \($0.name)'s allergies, active meds, recent symptoms & diagnoses" }
                                ?? "Attach the selected dog's compact profile"
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                }
                .tint(PawPulseTheme.brandTeal)

                if includeHealthContext, let preview {
                    DisclosureGroup("Preview what will be sent", isExpanded: $showContextPreview) {
                        Text(preview.summaryText)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.primary.opacity(0.05))
                            )
                            .padding(.top, 6)
                    }
                    .font(.caption.weight(.semibold))
                } else {
                    Text("No profile details will be sent — only your photo and question.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Ask Button

    private var askButton: some View {
        Button {
            handleAskTapped()
        } label: {
            HStack(spacing: 8) {
                if isAnalyzing {
                    ProgressView()
                        .tint(.white)
                    Text("Analyzing…")
                } else {
                    Image(systemName: "sparkles")
                    Text("Ask PawPulse")
                }
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                    .fill(canAsk ? PawPulseTheme.brandTeal : Color.secondary.opacity(0.45))
            )
        }
        .buttonStyle(.plain)
        .disabled(!canAsk)
    }

    // MARK: - Error & Result Cards

    private func errorCard(_ message: String) -> some View {
        HealthCard(
            title: isBackendConfigured ? "Couldn't Complete Request" : "Setup Required",
            icon: "exclamationmark.triangle.fill",
            tint: .orange
        ) {
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
        }
    }

    private func resultCard(_ result: PetPhotoAnalysis) -> some View {
        let shareText = """
        Ask PawPulse (\(selectedDog?.name ?? "Dog"))
        Q: \(question.trimmingCharacters(in: .whitespacesAndNewlines))

        \(result.answerMarkdown)

        \(AskPawPulsePrompts.disclaimerText)
        """

        return HealthCard(
            title: "Answer",
            icon: "sparkles",
            tint: PawPulseTheme.brandTeal,
            trailingText: result.modelName
        ) {
            VStack(alignment: .leading, spacing: 12) {
                AskMarkdownView(markdown: result.answerMarkdown)

                Divider()

                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = result.answerMarkdown
                        didCopyAnswer = true
                        feedbackTrigger += 1
                    } label: {
                        Label(didCopyAnswer ? "Copied" : "Copy", systemImage: didCopyAnswer ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(PawPulseTheme.brandTeal.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)

                    ShareLink(item: shareText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(PawPulseTheme.brandTeal.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }

                Text(AskPawPulsePrompts.disclaimerText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Privacy Consent Sheet

    private var privacyConsentSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                ZStack {
                    Circle()
                        .fill(PawPulseTheme.brandTeal.opacity(0.14))
                        .frame(width: 54, height: 54)
                    Image(systemName: "hand.raised.fill")
                        .font(.title2)
                        .foregroundStyle(PawPulseTheme.brandTeal)
                }

                Text("Before Using Ask PawPulse")
                    .font(.title3.weight(.bold))

                Text("When you tap Ask PawPulse, your selected photo, question, and (if enabled) a compact summary of your dog's health profile are sent to Google's Gemini service through Firebase AI Logic to generate an informational answer.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    Label("You can toggle off the health profile summary at any time.", systemImage: "switch.2")
                    Label("Answers aren't saved inside PawPulse and aren't a veterinary diagnosis.", systemImage: "lock.shield")
                    Label("Avoid including faces, IDs, or personal contact details in photos.", systemImage: "eye.slash")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Spacer()

                VStack(spacing: 10) {
                    Button {
                        askConsentGiven = true
                        showConsentSheet = false
                        if pendingAnalyzeAfterConsent {
                            pendingAnalyzeAfterConsent = false
                            Task {
                                await runAnalysis()
                            }
                        }
                    } label: {
                        Text("I Understand — Continue")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                                    .fill(PawPulseTheme.brandTeal)
                            )
                    }
                    .buttonStyle(.plain)

                    Button("Cancel") {
                        pendingAnalyzeAfterConsent = false
                        showConsentSheet = false
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
                }
            }
            .padding(20)
            .navigationTitle("Privacy Notice")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Actions

    private func handleAskTapped() {
        guard canAsk else { return }
        if !askConsentGiven {
            pendingAnalyzeAfterConsent = true
            showConsentSheet = true
            return
        }
        Task {
            await runAnalysis()
        }
    }

    @MainActor
    private func runAnalysis() async {
        guard let image = selectedImage else { return }
        let trimmedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuestion.isEmpty else { return }

        isAnalyzing = true
        didCopyAnswer = false
        errorMessage = nil

        do {
            let output = try await analyzer.analyze(
                image: image,
                question: trimmedQuestion,
                context: currentContext
            )
            analysis = output
            feedbackTrigger += 1
        } catch {
            analysis = nil
            errorMessage = error.localizedDescription
        }

        isAnalyzing = false
    }

    @MainActor
    private func loadPhotoItem(_ item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                selectedImage = image
                errorMessage = nil
            } else {
                errorMessage = PetPhotoAnalyzerError.invalidImage.errorDescription
            }
        } catch {
            errorMessage = PetPhotoAnalyzerError.invalidImage.errorDescription
        }
    }
}

// MARK: - Lightweight Markdown Renderer

private struct AskMarkdownView: View {
    let markdown: String

    private enum Block: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case bullet(id: Int, text: String)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _), .bullet(let id, _), .paragraph(let id, _):
                return id
            }
        }
    }

    private var blocks: [Block] {
        var result: [Block] = []
        let lines = markdown.components(separatedBy: .newlines)
        var nextID = 0

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("### ") {
                result.append(.heading(id: nextID, level: 3, text: String(line.dropFirst(4))))
            } else if line.hasPrefix("## ") {
                result.append(.heading(id: nextID, level: 2, text: String(line.dropFirst(3))))
            } else if line.hasPrefix("# ") {
                result.append(.heading(id: nextID, level: 1, text: String(line.dropFirst(2))))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                result.append(.bullet(id: nextID, text: String(line.dropFirst(2))))
            } else {
                result.append(.paragraph(id: nextID, text: line))
            }
            nextID += 1
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    inlineMarkdownText(text)
                        .font(level == 1 ? .headline : .subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .padding(.top, 2)
                case .bullet(_, let text):
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(PawPulseTheme.brandTeal)
                        inlineMarkdownText(text)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                case .paragraph(_, let text):
                    inlineMarkdownText(text)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inlineMarkdownText(_ source: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        if let attributed = try? AttributedString(markdown: source, options: options) {
            return Text(attributed)
        }
        return Text(source)
    }
}

// MARK: - Camera UIImagePickerController Wrapper

private struct CameraImagePickerView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImagePicked: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let parent: CameraImagePickerView

        init(parent: CameraImagePickerView) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
