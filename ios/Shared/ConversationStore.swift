import Foundation
import Messages

/// Remembers which Coucal group belongs to which chat, on this device.
///
/// Messages doesn't give extensions a chat ID or name, only anonymous IDs for
/// the people in it, so a chat is recognized by that set of IDs. If someone
/// joins or leaves the chat, the set changes and the chat is forgotten; tapping
/// a bubble can link it again only after membership is confirmed.
struct ConversationStore {
    /// Storage shared through the App Group.
    private let defaults: UserDefaults
    private let storageKey: String
    private static let legacyKey = "groupIdByConversation"

    init(userID: String, in store: UserDefaults? = nil) {
        defaults = store ?? UserDefaults(suiteName: TokenStore.appGroup) ?? .standard
        storageKey = "\(Self.legacyKey).\(userID)"
    }

    // Older builds stored links without an owner. Only adopt a link after
    // checking this account's memberships. Other accounts may still need it.
    func migrateLink(for key: String, memberOf groups: [String]) -> String? {
        guard let id = defaults.dictionary(forKey: Self.legacyKey)?[key] as? String,
              groups.contains(id) else { return nil }
        save(groupId: id, for: key)
        return id
    }

    static func key(for conversation: MSConversation) -> String {
        ([conversation.localParticipantIdentifier] + conversation.remoteParticipantIdentifiers)
            .map(\.uuidString)
            .sorted()
            .joined(separator: ",")
    }

    func groupId(for key: String) -> String? {
        mapping[key]
    }

    func save(groupId: String, for key: String) {
        var updated = mapping
        updated[key] = groupId
        defaults.set(updated, forKey: storageKey)
    }

    func forget(key: String) {
        var updated = mapping
        updated[key] = nil
        defaults.set(updated, forKey: storageKey)
    }

    /// Participant changes may have left more than one key for this group.
    /// Keep keys that have since been linked to a different group.
    func forget(groupId: String) {
        for name in [storageKey, Self.legacyKey] {
            guard let links = defaults.dictionary(forKey: name) as? [String: String] else { continue }
            defaults.set(links.filter { $0.value != groupId }, forKey: name)
        }
    }

    private var mapping: [String: String] {
        defaults.dictionary(forKey: storageKey) as? [String: String] ?? [:]
    }
}
