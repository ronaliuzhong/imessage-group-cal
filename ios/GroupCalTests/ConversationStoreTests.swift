import Foundation
import Testing
@testable import GroupCal

struct ConversationStoreTests {
    @Test func leavingClearsOnlyLinksToThatGroup() throws {
        let name = "ConversationStoreTests.\(UUID())"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let key = "groupIdByConversation"
        store.set(["original": "a", "expanded": "a", "other": "b"], forKey: key)
        ConversationStore.forget(groupId: "a", in: store)
        ConversationStore.forget(groupId: "a", in: store)
        #expect(store.dictionary(forKey: key) as? [String: String] == ["other": "b"])
    }
}
