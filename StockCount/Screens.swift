import SwiftUI

struct ListScreen: View {
    let inventory: Inventory
    @State private var onlyDifferences = false
    @State private var adding = false
    @State private var confirmingReset = false

    private var shown: [Item] { onlyDifferences ? inventory.differences : inventory.items }

    var body: some View {
        NavigationStack {
            Group {
                if inventory.items.isEmpty {
                    ContentUnavailableView {
                        Label("No items yet", systemImage: "shippingbox")
                    } description: {
                        Text("Add the items you want to count.")
                    } actions: {
                        Button("Add item") { adding = true }.buttonStyle(.borderedProminent)
                        Button("Load sample items") { inventory.loadSample() }
                    }
                } else {
                    list
                }
            }
            .navigationTitle("Stock count")
            .navigationDestination(for: Item.ID.self) { CountScreen(inventory: inventory, id: $0) }
            .toolbar {
                if !inventory.items.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu("More", systemImage: "ellipsis.circle") {
                            ShareLink("Export CSV", item: inventory.csv)
                            Button("Start new count", systemImage: "arrow.counterclockwise") { confirmingReset = true }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) { Button("Add item", systemImage: "plus") { adding = true } }
                }
            }
            .sheet(isPresented: $adding) { AddScreen(inventory: inventory) }
            .alert("Start a new count?", isPresented: $confirmingReset) {
                Button("Clear counts", role: .destructive) { inventory.startNewCount() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears all counted numbers. Items stay in the list.")
            }
        }
    }

    private var list: some View {
        List {
            if let error = inventory.saveError { Label(error, systemImage: "exclamationmark.triangle") }
            Section {
                ProgressView(value: Double(inventory.countedItems), total: Double(inventory.items.count)) {
                    Text("\(inventory.countedItems) of \(inventory.items.count) counted")
                }
                Toggle("Only show differences", isOn: $onlyDifferences)
            }
            Section {
                if shown.isEmpty { Text("No differences so far.").foregroundStyle(.secondary) }
                ForEach(shown) { item in
                    NavigationLink(value: item.id) { ItemRow(item: item) }
                        .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { inventory.delete(item.id) } }
                }
            }
        }
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(item.name)
                Text("Expected \(item.expected)").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if let counted = item.counted, let difference = item.difference {
                VStack(alignment: .trailing) {
                    Text("\(counted)").font(.headline).monospacedDigit()
                    Text(difference == 0 ? "Matches" : difference > 0 ? "\(difference) extra" : "\(-difference) missing")
                        .font(.subheadline).foregroundStyle(difference == 0 ? Color.secondary : Color.red)
                }
            } else {
                Text("Not counted").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct CountScreen: View {
    let inventory: Inventory
    let id: Item.ID
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    private var value: Int? { Int(text) }

    var body: some View {
        Form {
            if let item = inventory.items.first(where: { $0.id == id }) {
                Section("Expected \(item.expected)") {
                    TextField("Counted number", text: $text)
                        .keyboardType(.numberPad).focused($focused).font(.largeTitle).monospacedDigit()
                    Stepper("Adjust by one", onIncrement: { text = "\((value ?? 0) + 1)" }, onDecrement: { text = "\(max(0, (value ?? 0) - 1))" })
                }
                Button("Save count") { inventory.setCount(value, for: id); dismiss() }.disabled(value == nil)
                if item.counted != nil { Button("Clear count", role: .destructive) { inventory.setCount(nil, for: id); dismiss() } }
            }
        }
        .navigationTitle(inventory.items.first { $0.id == id }?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            text = inventory.items.first { $0.id == id }?.counted.map(String.init) ?? ""
            focused = true
        }
        .onChange(of: text) { _, new in text = String(new.filter { $0.isASCII && $0.isNumber }.prefix(7)) }
    }
}

struct AddScreen: View {
    let inventory: Inventory
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var expected = ""
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Expected stock", text: $expected).keyboardType(.numberPad)
                } footer: {
                    if let problem { Text(problem).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Add item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let number = Int(expected) else { problem = "Enter the expected stock as a whole number."; return }
                        problem = inventory.add(name: name, expected: number)
                        if problem == nil { dismiss() }
                    }
                }
            }
        }
    }
}
