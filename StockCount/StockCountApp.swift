import SwiftUI

@main
struct StockCountApp: App {
    @State private var inventory = Inventory()

    var body: some Scene {
        WindowGroup { ListScreen(inventory: inventory) }
    }
}
