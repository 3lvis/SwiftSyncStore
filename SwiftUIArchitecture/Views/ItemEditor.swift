import SwiftUI

public struct ItemEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    public var onSave: (String) -> Void
    
    public init(initial: String = "", onSave: @escaping (String) -> Void) {
        _title = State(initialValue: initial)
        self.onSave = onSave
    }
    
    public var body: some View {
        NavigationView {
            Form { TextField("Title", text: $title) }
                .navigationTitle("Item")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { onSave(title); dismiss() }
                            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }
}
