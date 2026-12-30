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
        ConversationStore(userID: "one", in: store).forget(groupId: "a")
        ConversationStore(userID: "one", in: store).forget(groupId: "a")
        #expect(store.dictionary(forKey: key) as? [String: String] == ["other": "b"])
    }

    @Test func switchingAccountsKeepsChatLinksSeparate() throws {
        let name = "ConversationStoreTests.\(UUID())"
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let personal = ConversationStore(userID: "one", in: store)
        let reviewer = ConversationStore(userID: "two", in: store)
        store.set(["chat": "family"], forKey: "groupIdByConversation")
        #expect(reviewer.migrateLink(for: "chat", memberOf: []) == nil)
        #expect(personal.migrateLink(for: "chat", memberOf: ["family"]) == "family")
        #expect(reviewer.groupId(for: "chat") == nil)
        reviewer.save(groupId: "demo", for: "chat")
        #expect(personal.groupId(for: "chat") == "family")
        reviewer.forget(key: "chat")
        #expect(reviewer.groupId(for: "chat") == nil)
        #expect(personal.groupId(for: "chat") == "family")
    }
}
