import SwiftUI

public struct ItemEditor: View {
    public enum Mode { case new, edit }

    @Environment(\.dismiss) private var dismiss
    private let mode: Mode
    private let originalTitle: String
    public var onSave: (String) -> Void

    @State private var title: String
    @FocusState private var titleFocused: Bool

    public init(
        initial: String = "",
        mode: Mode = .new,
        onSave: @escaping (String) -> Void
    ) {
        self.mode = mode
        self.originalTitle = initial
        self.onSave = onSave
        _title = State(initialValue: initial)
    }

    public var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                    .focused($titleFocused)
                    .submitLabel(.done)
                    .onSubmit(saveIfValid)
            }
            .navigationTitle(mode == .new ? "New Item" : "Edit Item")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveIfValid() }
                        .disabled(!isValid || isUnchangedWhenEditing)
                }
            }
            .task { titleFocused = true }
        }
    }

    // MARK: - Validation

    private var trimmed: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isValid: Bool { !trimmed.isEmpty }

    private var isUnchangedWhenEditing: Bool {
        mode == .edit && trimmed == originalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveIfValid() {
        guard isValid else { return }
        onSave(trimmed)
        dismiss()
    }
}

#Preview("New") {
    ItemEditor(initial: "", mode: .new) { _ in }
}

#Preview("Edit") {
    ItemEditor(initial: "Walk dog", mode: .edit) { _ in }
}
