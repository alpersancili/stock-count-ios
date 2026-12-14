import Foundation

struct Item: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var expected: Int
    var counted: Int?

    var difference: Int? { counted.map { $0 - expected } }
}

/// The count list and its rules. No UI here, so it is easy to test.
@MainActor @Observable
final class Inventory {
    private(set) var items: [Item] = []
    private(set) var saveError: String?
    private let file: URL

    init(file: URL = .documentsDirectory.appending(path: "stock-count.json")) {
        self.file = file
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            items = try JSONDecoder().decode([Item].self, from: Data(contentsOf: file))
        } catch {
            // Keep the unreadable file, so a later save cannot destroy it.
            try? FileManager.default.moveItem(at: file, to: file.appendingPathExtension("broken-\(Int(Date().timeIntervalSince1970))"))
            saveError = "The saved list could not be read. A copy was kept and a new list was started."
        }
    }

    var countedItems: Int { items.count { $0.counted != nil } }
    var differences: [Item] { items.filter { ($0.difference ?? 0) != 0 } }

    /// Returns a message when the item cannot be added.
    func add(name: String, expected: Int) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return "Enter a name." }
        if expected < 0 { return "Expected stock cannot be below 0." }
        if items.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) { return "\(name) is already in the list." }
        items.append(Item(name: name, expected: expected))
        save()
        return nil
    }

    func setCount(_ count: Int?, for id: Item.ID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].counted = count.map { max(0, $0) }
        save()
    }

    func delete(_ id: Item.ID) {
        items.removeAll { $0.id == id }
        save()
    }

    func startNewCount() {
        for i in items.indices { items[i].counted = nil }
        save()
    }

    func loadSample() {
        guard items.isEmpty else { return }
        items = [("Hammer", 42), ("Screw box", 130), ("Paint 10 L", 18), ("Work gloves", 75), ("LED bulb", 210)].map { Item(name: $0.0, expected: $0.1) }
        save()
    }

    var csv: String {
        let rows = items.map { item in
            [Self.field(item.name), "\(item.expected)", item.counted.map(String.init) ?? "", item.difference.map(String.init) ?? ""].joined(separator: ",")
        }
        return (["name,expected,counted,difference"] + rows).joined(separator: "\n") + "\n"
    }

    /// Quotes commas and quotes, and stops a name like "=1+1" from running as a spreadsheet formula.
    static func field(_ text: String) -> String {
        let safe = "=+-@".contains(text.first ?? " ") ? "'" + text : text
        guard safe.contains(where: { ",\"\n\r".contains($0) }) else { return safe }
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private func save() {
        do {
            try JSONEncoder().encode(items).write(to: file, options: .atomic)
            saveError = nil
        } catch {
            saveError = "Changes could not be saved: \(error.localizedDescription)"
        }
    }
}
