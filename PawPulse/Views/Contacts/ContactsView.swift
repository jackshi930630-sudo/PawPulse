import SwiftData
import SwiftUI
import UIKit

struct ContactsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @Query(sort: \CareContact.name) private var contacts: [CareContact]
    @Query(sort: \Dog.name) private var dogs: [Dog]

    @State private var showAddContact = false
    @State private var editingContact: CareContact?
    @State private var exportDog: Dog?
    @State private var selectedExportDogID: UUID?
    @State private var copiedMessage: String?

    init() {}

    private var emergencyContacts: [CareContact] {
        contacts
            .filter(\.isEmergency)
            .sorted { lhs, rhs in
                if lhs.category == .emergencyVet && rhs.category != .emergencyVet { return true }
                if rhs.category == .emergencyVet && lhs.category != .emergencyVet { return false }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    private var nonEmergencyContacts: [CareContact] {
        contacts.filter { !$0.isEmergency }
    }

    private var groupedCategories: [CareContactCategory] {
        let preferredOrder: [CareContactCategory] = [
            .primaryVet,
            .insurance,
            .groomer,
            .walker,
            .emergencyVet,
            .poisonControl
        ]
        return preferredOrder.filter { category in
            nonEmergencyContacts.contains { $0.category == category }
        }
    }

    private var activeExportDog: Dog? {
        if let id = selectedExportDogID, let match = dogs.first(where: { $0.id == id }) {
            return match
        }
        return appState.selectedDog(from: dogs) ?? dogs.first
    }

    var body: some View {
        NavigationStack {
            List {
                emergencySection

                vetExportSection

                if contacts.isEmpty {
                    Section {
                        VStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.badge.plus")
                                .font(.system(size: 40))
                                .foregroundStyle(PawPulseTheme.brandTeal)
                            Text("No Care Contacts Yet")
                                .font(.headline)
                            Text("Keep your 24/7 emergency vet, poison control, primary clinic, insurance, and sitter one tap away.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button {
                                showAddContact = true
                            } label: {
                                Label("Add First Contact", systemImage: "plus")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(PawPulseTheme.brandTeal)
                            .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                    .pawPulseFrostedListRow()
                } else {
                    ForEach(groupedCategories) { category in
                        let categoryContacts = nonEmergencyContacts.filter { $0.category == category }
                        Section {
                            ForEach(categoryContacts) { contact in
                                contactRow(contact)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        editingContact = contact
                                    }
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            deleteContact(contact)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                        Button {
                                            editingContact = contact
                                        } label: {
                                            Label("Edit", systemImage: "pencil")
                                        }
                                        .tint(PawPulseTheme.brandTeal)
                                    }
                                    .contextMenu {
                                        contactContextMenu(for: contact)
                                    }
                            }
                        } header: {
                            Label(category.rawValue, systemImage: category.icon)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(category.tint)
                                .textCase(nil)
                        }
                        .pawPulseFrostedListRow()
                    }
                }
            }
            .listStyle(.insetGrouped)
            .pawPulseScreenBackground()
            .navigationTitle("Contacts")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddContact = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Add Contact")
                }
            }
            .sheet(isPresented: $showAddContact) {
                AddEditContactView()
            }
            .sheet(item: $editingContact) { contact in
                AddEditContactView(contact: contact)
            }
            .sheet(item: $exportDog) { dog in
                HealthSummaryExportView(dog: dog)
            }
            .overlay(alignment: .bottom) {
                if let copiedMessage {
                    Label(copiedMessage, systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.82), in: Capsule())
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: copiedMessage)
        }
    }

    // MARK: - Emergency Banner Section

    @ViewBuilder
    private var emergencySection: some View {
        Section {
            if emergencyContacts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title3)
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Set Up Emergency Contacts")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text("Add your 24/7 ER vet and poison control hotline for instant one-tap calling.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button {
                        showAddContact = true
                    } label: {
                        Label("Add Emergency Vet", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
                .padding(.vertical, 6)
                .listRowBackground(Color.red.opacity(0.08))
            } else {
                ForEach(emergencyContacts) { contact in
                    emergencyCardRow(contact)
                        .listRowInsets(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: PawPulseTheme.cardCornerRadius, style: .continuous)
                                .fill(Color.red.opacity(0.09))
                        )
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                deleteContact(contact)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                editingContact = contact
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(PawPulseTheme.brandTeal)
                        }
                        .contextMenu {
                            contactContextMenu(for: contact)
                        }
                }
            }
        } header: {
            Label("Emergency Hotline & ER", systemImage: "phone.badge.waveform.fill")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.red)
                .textCase(nil)
        }
    }

    private func emergencyCardRow(_ contact: CareContact) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: contact.category.icon)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if !contact.organization.isEmpty && contact.organization != contact.name {
                        Text(contact.organization)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        Text(contact.category.rawValue)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.red)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.14), in: Capsule())

                        if !contact.hours.isEmpty {
                            Label(contact.hours, systemImage: "clock.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                Button {
                    editingContact = contact
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Edit \(contact.name)")
            }

            if !contact.phoneNumber.isEmpty {
                Button {
                    call(contact)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "phone.fill")
                        Text("Call \(contact.phoneNumber)")
                            .fontWeight(.bold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }

            HStack(spacing: 10) {
                if !contact.address.isEmpty {
                    Button {
                        openMaps(for: contact.address, label: contact.name)
                    } label: {
                        Label("Directions", systemImage: "map.fill")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }

                if !contact.phoneNumber.isEmpty {
                    Button {
                        copyToClipboard(contact.phoneNumber, feedback: "Copied phone number")
                    } label: {
                        Label("Copy #", systemImage: "doc.on.doc")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.secondary)
                }

                if !contact.address.isEmpty {
                    Button {
                        copyToClipboard(contact.address, feedback: "Copied address")
                    } label: {
                        Label("Copy Addr", systemImage: "mappin.and.ellipse")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.secondary)
                }
            }
        }
    }

    // MARK: - Vet Health Summary PDF Card

    private var vetExportSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "doc.richtext.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(PawPulseTheme.brandTeal, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Export Vet Health Summary PDF")
                            .font(.headline)
                        Text("Includes allergies, medications, vaccinations, weight history, and emergency contacts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if dogs.isEmpty {
                    Text("Add a dog profile first to generate a shareable vet health summary.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    if dogs.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(dogs) { dog in
                                    let isSelected = activeExportDog?.id == dog.id
                                    Button {
                                        selectedExportDogID = dog.id
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(dog.accentColor.color)
                                                .frame(width: 8, height: 8)
                                            Text(dog.name)
                                                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            isSelected ? PawPulseTheme.brandTeal.opacity(0.16) : Color(uiColor: .secondarySystemFill),
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(isSelected ? PawPulseTheme.brandTeal : .clear, lineWidth: 1.5)
                                        )
                                        .foregroundStyle(isSelected ? PawPulseTheme.brandTeal : Color.primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if let dog = activeExportDog {
                        Button {
                            exportDog = dog
                        } label: {
                            Label("Preview & Share \(dog.name)'s PDF", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(PawPulseTheme.brandTeal)
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .pawPulseFrostedListRow()
    }

    // MARK: - Standard Contact Row

    private func contactRow(_ contact: CareContact) -> some View {
        HStack(spacing: 12) {
            Image(systemName: contact.category.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(contact.category.tint, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(contact.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)

                if !contact.organization.isEmpty && contact.organization != contact.name {
                    Text(contact.organization)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 8) {
                    if !contact.phoneNumber.isEmpty {
                        Text(contact.phoneNumber)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !contact.hours.isEmpty {
                        Text("• \(contact.hours)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                if !contact.address.isEmpty {
                    Button {
                        openMaps(for: contact.address, label: contact.name)
                    } label: {
                        Image(systemName: "map.fill")
                            .font(.subheadline)
                            .foregroundStyle(PawPulseTheme.brandTeal)
                            .frame(width: 32, height: 32)
                            .background(PawPulseTheme.brandTeal.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Directions to \(contact.name)")
                }

                if contact.cleanPhoneURL != nil {
                    Button {
                        call(contact)
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(PawPulseTheme.brandTeal, in: Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Call \(contact.name)")
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Actions & Context Menu

    @ViewBuilder
    private func contactContextMenu(for contact: CareContact) -> some View {
        if contact.cleanPhoneURL != nil {
            Button {
                call(contact)
            } label: {
                Label("Call \(contact.phoneNumber)", systemImage: "phone.fill")
            }
        }
        if !contact.phoneNumber.isEmpty {
            Button {
                copyToClipboard(contact.phoneNumber, feedback: "Copied phone number")
            } label: {
                Label("Copy Phone Number", systemImage: "doc.on.doc")
            }
        }
        if !contact.address.isEmpty {
            Button {
                openMaps(for: contact.address, label: contact.name)
            } label: {
                Label("Open Directions in Maps", systemImage: "map.fill")
            }
            Button {
                copyToClipboard(contact.address, feedback: "Copied address")
            } label: {
                Label("Copy Address", systemImage: "mappin.and.ellipse")
            }
        }
        Divider()
        Button {
            editingContact = contact
        } label: {
            Label("Edit Contact", systemImage: "pencil")
        }
        Button(role: .destructive) {
            deleteContact(contact)
        } label: {
            Label("Delete Contact", systemImage: "trash")
        }
    }

    private func call(_ contact: CareContact) {
        guard let url = contact.cleanPhoneURL else { return }
        UIApplication.shared.open(url)
    }

    private func openMaps(for address: String, label: String) {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var components = URLComponents(string: "http://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        guard let url = components?.url else { return }
        UIApplication.shared.open(url)
    }

    private func copyToClipboard(_ value: String, feedback: String) {
        UIPasteboard.general.string = value
        copiedMessage = feedback
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            if copiedMessage == feedback {
                copiedMessage = nil
            }
        }
    }

    private func deleteContact(_ contact: CareContact) {
        modelContext.delete(contact)
        try? modelContext.save()
    }
}
