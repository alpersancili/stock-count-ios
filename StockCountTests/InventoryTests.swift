import Foundation
import Testing
@testable import StockCount

@MainActor
struct InventoryTests {
    let file = URL.temporaryDirectory.appending(path: UUID().uuidString + ".json")

    @Test func differencesOnlyIncludeCountedItems() {
        let inventory = Inventory(file: file)
        _ = inventory.add(name: "Hammer", expected: 10)
        _ = inventory.add(name: "Nails", expected: 5)
        #expect(inventory.differences.isEmpty)
        inventory.setCount(8, for: inventory.items[0].id)
        #expect(inventory.differences.map(\.name) == ["Hammer"])
        #expect(inventory.items[0].difference == -2)
        #expect(inventory.countedItems == 1)
    }

    @Test func countsAreStillThereAfterRestart() {
        let first = Inventory(file: file)
        _ = first.add(name: "Hammer", expected: 10)
        first.setCount(0, for: first.items[0].id)
        #expect(Inventory(file: file).items == first.items)
    }

    @Test func badItemsAreRefused() {
        let inventory = Inventory(file: file)
        #expect(inventory.add(name: "  ", expected: 1) != nil)
        #expect(inventory.add(name: "Hammer", expected: -1) != nil)
        #expect(inventory.add(name: "Hammer", expected: 1) == nil)
        #expect(inventory.add(name: "hammer ", expected: 1) != nil)
        #expect(inventory.items.count == 1)
    }

    @Test func unreadableFileIsKept() throws {
        try Data("not json".utf8).write(to: file)
        let inventory = Inventory(file: file)
        #expect(inventory.items.isEmpty && inventory.saveError != nil)
        let names = try FileManager.default.contentsOfDirectory(atPath: URL.temporaryDirectory.path)
        #expect(names.contains { $0.hasPrefix(file.lastPathComponent + ".broken") })
    }

    @Test func csvIsSafe() {
        let inventory = Inventory(file: file)
        _ = inventory.add(name: "Pipe, 2\"", expected: 3)
        inventory.setCount(4, for: inventory.items[0].id)
        #expect(inventory.csv == "name,expected,counted,difference\n\"Pipe, 2\"\"\",3,4,1\n")
        #expect(Inventory.field("=1+1") == "'=1+1")
    }
}
