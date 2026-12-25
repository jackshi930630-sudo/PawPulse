import SwiftUI

struct DogSwitcherHeader: View {
    let dogs: [Dog]
    let selectedDog: Dog?
    let onSelect: (Dog) -> Void
    let onAddDog: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(dogs) { dog in
                    let isSelected = selectedDog?.id == dog.id
                    let hasOverdueAlert = !dog.overdueMedications.isEmpty || !dog.overdueVaccinations.isEmpty

                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            onSelect(dog)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            DogAvatarView(dog: dog, size: 28)
                                .overlay(
                                    Circle()
                                        .stroke(isSelected ? Color.white.opacity(0.65) : .clear, lineWidth: 1.5)
                                )

                            Text(dog.name)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? Color.white : Color.primary)
                                .lineLimit(1)

                            if hasOverdueAlert {
                                Circle()
                                    .fill(isSelected ? Color.white : Color.red)
                                    .frame(width: 7, height: 7)
                                    .accessibilityLabel("Has overdue items")
                            }
                        }
                        .padding(.leading, 6)
                        .padding(.trailing, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? dog.accentColor.color : PawPulseTheme.cardBackground)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(
                                    isSelected ? dog.accentColor.color : Color.primary.opacity(0.08),
                                    lineWidth: 1
                                )
                        )
                        .shadow(
                            color: isSelected ? dog.accentColor.color.opacity(0.28) : Color.black.opacity(0.04),
                            radius: isSelected ? 6 : 3,
                            x: 0,
                            y: 2
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dogAccessibilityLabel(for: dog, isSelected: isSelected, hasOverdueAlert: hasOverdueAlert))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }

                Button(action: onAddDog) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                        Text("Add")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(PawPulseTheme.brandTeal)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule(style: .continuous)
                            .fill(PawPulseTheme.brandTeal.opacity(0.10))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                PawPulseTheme.brandTeal.opacity(0.35),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add another dog")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
    }

    private func dogAccessibilityLabel(for dog: Dog, isSelected: Bool, hasOverdueAlert: Bool) -> String {
        var parts = [dog.name]
        if isSelected { parts.append("selected") }
        if hasOverdueAlert { parts.append("has overdue care items") }
        return parts.joined(separator: ", ")
    }
}
