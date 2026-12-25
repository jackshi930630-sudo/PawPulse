import SwiftData
import SwiftUI

struct AddEditContactView: View {
    var contact: CareContact? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var organization: String = ""
    @State private var category: CareContactCategory = .primaryVet
    @State private var phoneNumber: String = ""
    @State private var email: String = ""
    @State private var address: String = ""
    @State private var hours: String = ""
    @State private var isEmergency: Bool = false
    @State private var notes: String = ""
    @State private var showDeleteConfirmation: Bool = false
    @State private var didLoadExisting: Bool = false

    private var isEditing: Bool { contact != nil }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !organization.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Role & Priority") {
                    Picker("Category", selection: $category) {
                        ForEach(CareContactCategory.allCases) { item in
                            Label(item.rawValue, systemImage: item.icon)
                                .tag(item)
                        }
                    }
                    .onChange(of: category) { _, newCategory in
                        if !isEditing {
                            if newCategory == .emergencyVet || newCategory == .poisonControl {
                                isEmergency = true
                            }
                        }
                    }

                    Toggle(isOn: $isEmergency) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Emergency Contact")
                                Text("Pins to the red emergency banner at the top")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "phone.badge.waveform.fill")
                                .foregroundStyle(.red)
                        }
                    }
                    .tint(.red)
                }

                Section("Details") {
                    TextField("Contact Name (e.g. Dr. Patel)", text: $name)
                        .textContentType(.name)
                    TextField("Clinic or Organization", text: $organization)
                        .textContentType(.organizationName)
                    TextField("Phone Number", text: $phoneNumber)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    TextField("Email (optional)", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Location & Hours") {
                    TextField("Street Address", text: $address, axis: .vertical)
                        .textContentType(.fullStreetAddress)
                        .lineLimit(2...4)
                    TextField("Hours (e.g. 24/7 or Mon–Fri 8am–6pm)", text: $hours)
                }

                Section("Notes") {
                    TextField(
                        "Policy ID, parking info, preferred doctor, after-hours instructions…",
                        text: $notes,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                }

                if isEditing {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Delete Contact", systemImage: "trash")
                                Spacer()
                            }
                        }
                    }
                }
                }
                .pawPulseFrostedListRow()
            }
            .pawPulseScreenBackground()
            .navigationTitle(isEditing ? "Edit Contact" : "New Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog(
                "Delete this contact?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete Contact", role: .destructive) {
                    if let contact {
                        modelContext.delete(contact)
                        try? modelContext.save()
                    }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                guard !didLoadExisting, let contact else { return }
                didLoadExisting = true
                name = contact.name
                organization = contact.organization
                category = contact.category
                phoneNumber = contact.phoneNumber
                email = contact.email
                address = contact.address
                hours = contact.hours
                isEmergency = contact.isEmergency
                notes = contact.notes
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedOrg = organization.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? trimmedOrg : trimmedName
        let trimmedPhone = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHours = hours.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        if let contact {
            contact.name = resolvedName
            contact.organization = trimmedOrg
            contact.category = category
            contact.phoneNumber = trimmedPhone
            contact.email = trimmedEmail
            contact.address = trimmedAddress
            contact.hours = trimmedHours
            contact.isEmergency = isEmergency
            contact.notes = trimmedNotes
        } else {
            let newContact = CareContact(
                name: resolvedName,
                organization: trimmedOrg,
                category: category,
                phoneNumber: trimmedPhone,
                email: trimmedEmail,
                address: trimmedAddress,
                hours: trimmedHours,
                isEmergency: isEmergency,
                notes: trimmedNotes
            )
            modelContext.insert(newContact)
        }

        try? modelContext.save()
        dismiss()
    }
}
