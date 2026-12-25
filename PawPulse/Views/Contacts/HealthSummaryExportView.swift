import PDFKit
import SwiftData
import SwiftUI
import UIKit

struct HealthSummaryExportView: View {
    let dog: Dog

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \CareContact.name) private var contacts: [CareContact]

    @State private var selectedUnit: WeightUnit = .lbs
    @State private var didInitializeUnit = false
    @State private var pdfData: Data?
    @State private var pdfURL: URL?
    @State private var generationError: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                headerControls

                Divider()

                ZStack {
                    if let pdfData {
                        PDFKitPreview(data: pdfData)
                            .ignoresSafeArea(edges: .horizontal)
                    } else if let generationError {
                        VStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.orange)
                            Text("Unable to Generate PDF")
                                .font(.headline)
                            Text(generationError)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            Button("Try Again") {
                                regeneratePDF()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(PawPulseTheme.brandTeal)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(PawPulseTheme.pageBackground)
                    } else {
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("Preparing \(dog.name)'s Vet Summary…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(PawPulseTheme.pageBackground)
                    }
                }
            }
            .pawPulseScreenBackground()
            .navigationTitle("Vet Health Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomShareBar
            }
            .onAppear {
                if !didInitializeUnit {
                    didInitializeUnit = true
                    selectedUnit = appState.weightUnit
                }
                regeneratePDF()
            }
            .onChange(of: selectedUnit) { _, _ in
                regeneratePDF()
            }
            .onChange(of: contacts.count) { _, _ in
                regeneratePDF()
            }
        }
    }

    private var headerControls: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(dog.accentColor.color)
                .frame(width: 36, height: 36)
                .overlay {
                    Text(String(dog.name.prefix(1)).uppercased())
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(dog.name)
                    .font(.headline)
                Text([dog.breed.isEmpty ? "Dog" : dog.breed, dog.ageDescription].joined(separator: " • "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("Unit", selection: $selectedUnit) {
                ForEach(WeightUnit.allCases) { unit in
                    Text(unit.rawValue).tag(unit)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 112)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(PawPulseTheme.cardMaterial)
    }

    private var bottomShareBar: some View {
        VStack(spacing: 6) {
            if let pdfURL {
                ShareLink(
                    item: pdfURL,
                    preview: SharePreview(
                        "\(dog.name) Health Summary.pdf",
                        icon: Image(systemName: "doc.richtext.fill")
                    )
                ) {
                    Label("Share, AirDrop, Save or Print PDF", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(PawPulseTheme.brandTeal)
            } else {
                if let generationError {
                    Text(generationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
                Button {
                    regeneratePDF()
                } label: {
                    Label("Generate PDF", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(PawPulseTheme.brandTeal)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func regeneratePDF() {
        generationError = nil
        let data = HealthReportPDFGenerator.generatePDF(
            for: dog,
            contacts: contacts,
            weightUnit: selectedUnit
        )
        pdfData = data

        do {
            let url = try writeTemporaryPDF(data: data)
            pdfURL = url
        } catch {
            pdfURL = nil
            generationError = error.localizedDescription
        }
    }

    private func writeTemporaryPDF(data: Data) throws -> URL {
        let baseName = dog.name.isEmpty ? "Dog" : dog.name
        let safeName = baseName
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        let finalName = safeName.isEmpty ? "Dog" : safeName
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateStamp = formatter.string(from: Date())
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PawPulse_\(finalName)_Health_Report_\(dateStamp).pdf")
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }
}

private struct PDFKitPreview: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.backgroundColor = UIColor.secondarySystemBackground
        pdfView.document = PDFDocument(data: data)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        if pdfView.document?.dataRepresentation() != data {
            pdfView.document = PDFDocument(data: data)
            pdfView.goToFirstPage(nil)
        }
    }
}
