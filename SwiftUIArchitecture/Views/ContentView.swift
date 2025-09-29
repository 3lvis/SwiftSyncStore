import SwiftUI

public struct ContentView: View {
    @State private var store: ItemsStore
    @State private var showingAdd = false
    @State private var editing: Item? = nil
    @State private var alertMessage: String?
    @State private var bootTask: Task<Void, Error>? = nil

    public init(store: ItemsStore) {
        _store = State(initialValue: store)
    }

    public var body: some View {
        NavigationStack {
            ItemsList(
                items: store.items,
                isBooting: store.isBooting,
                onTap: { editing = $0 },
                onDelete: delete
            )
            .navigationTitle("Items Store Demo")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Refresh") { Task { await refresh() } }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showingAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingAdd) {
                ItemEditor(initial: "", mode: .new) { title in
                    let draft = Item(title: title)
                    Task {
                        do { try await store.upsert(draft) }
                        catch { alertMessage = "Create failed: \(error.localizedDescription)" }
                    }
                }
            }
            .sheet(item: $editing) { item in
                ItemEditor(initial: item.title, mode: .edit) { newTitle in
                    var copy = item
                    copy.title = newTitle
                    Task {
                        do { try await store.upsert(copy) }
                        catch { alertMessage = "Update failed: \(error.localizedDescription)" }
                    }
                }
            }
            .alert(
                item: Binding(
                    get: { alertMessage.map { AlertError(message: $0) } },
                    set: { _ in alertMessage = nil }
                )
            ) { a in
                Alert(title: Text(a.message))
            }
            .task {
                bootTask = store.start()
                do { try await bootTask?.value }
                catch { alertMessage = "Boot failed: \(error.localizedDescription)" }
            }
        }
    }

    // MARK: Intents

    private func refresh() async {
        do { try await store.refresh() }
        catch { alertMessage = "Refresh failed: \(error.localizedDescription)" }
    }

    private func delete(_ offsets: IndexSet) {
        let ids: [String] = offsets.compactMap { index in
            store.items.indices.contains(index) ? store.items[index].id : nil
        }

        Task {
            for id in ids {
                do { try await store.delete(id: id) }
                catch { alertMessage = "Delete failed: \(error.localizedDescription)" }
            }
        }
    }
}

struct ItemsList: View {
    let items: [Item]
    let isBooting: Bool
    let onTap: (Item) -> Void
    let onDelete: (IndexSet) -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            List {
                ForEach(items) { item in
                    ItemRow(item: item) { onTap(item) }
                }
                .onDelete(perform: onDelete)
            }

            SyncBadge(isVisible: isBooting)
                .padding(.trailing, 16)
                .padding(.bottom, 16)
                .accessibilityHidden(!isBooting)
        }
        .animation(.easeInOut(duration: 0.25), value: isBooting)
    }
}

struct ItemRow: View {
    let item: Item
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.body)
                    Text(item.updatedAt, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct SyncBadge: View {
    let isVisible: Bool

    var body: some View {
        Group {
            if isVisible {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Syncing…")
                        .font(.caption)
                        .monospacedDigit()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .shadow(radius: 4, y: 2)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
    }
}

public struct AlertError: Identifiable {
    public let id = UUID()
    public let message: String
}

#Preview("ContentView") {
    let store = ItemsStore(service: MockItemsService(seed: [
        Item(title: "Buy milk"),
        Item(title: "Walk dog", updatedAt: Date().addingTimeInterval(-3600))
    ], delay: 0))
    ContentView(store: store)
}
