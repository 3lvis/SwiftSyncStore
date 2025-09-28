import SwiftUI

public struct ContentView: View {
    @State private var store = ItemsStore(service: MockItemsService(seed: [
        Item(title: "Buy milk"),
        Item(title: "Walk dog", updatedAt: Date().addingTimeInterval(-3600))
    ]))
    
    @State private var showingAdd = false
    @State private var editing: Item? = nil
    @State private var alertMessage: String?
    @State private var bootTask: Task<Void, Error>? = nil
    
    public var body: some View {
        NavigationView {
            List {
                if store.isBooting { HStack { ProgressView(); Text("Syncing…") } }
                
                ForEach(store.items) { item in
                    Button(action: { editing = item }) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.title).font(.body)
                                Text(item.updatedAt, style: .time).font(.caption)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task {
                                do { try await store.delete(id: item.id) }
                                catch { alertMessage = "Delete failed: \(error.localizedDescription)" }
                            }
                        } label: { Label("Delete", systemImage: "trash") }
                    }
                }
            }
            .navigationTitle("Items Store Demo")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Refresh") {
                        Task {
                            do { try await store.refresh() }
                            catch { alertMessage = "Refresh failed: \(error.localizedDescription)" }
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) { Button(action: { showingAdd = true }) { Image(systemName: "plus") } }
            }
            .sheet(isPresented: $showingAdd) {
                ItemEditor { title in
                    let it = Item(title: title)
                    Task {
                        do { try await store.upsert(it) }
                        catch { alertMessage = "Create failed: \(error.localizedDescription)" }
                    }
                    showingAdd = false
                }
            }
            .sheet(item: $editing) { item in
                ItemEditor(initial: item.title) { newTitle in
                    var copy = item
                    copy.title = newTitle
                    Task {
                        do { try await store.upsert(copy) }
                        catch { alertMessage = "Update failed: \(error.localizedDescription)" }
                    }
                    editing = nil
                }
            }
            .alert(item: Binding(get: { alertMessage.map { AlertError(message: $0) } }, set: { _ in alertMessage = nil })) { a in
                Alert(title: Text(a.message))
            }
            .onAppear {
                bootTask = store.start()
                Task {
                    do { try await bootTask?.value }
                    catch { alertMessage = "Boot failed: \(error.localizedDescription)" }
                }
            }
        }
    }
}

public struct AlertError: Identifiable {
    public let id = UUID()
    public let message: String
}
