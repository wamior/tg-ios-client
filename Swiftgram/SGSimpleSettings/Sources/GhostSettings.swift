import Foundation
import SGAppGroupIdentifier

/// Options of this client, shared by every account in the app. They live in the app group, so the notification
/// extensions follow them too.
public final class GhostSettings {
    public static let shared = GhostSettings()
    public static let didChangeNotification = Notification.Name("GhostSettingsDidChange")

    public enum Key: String, CaseIterable {
        case ghostMode = "ghost.mode"
        case hideRead = "ghost.hideRead"
        case hideOnline = "ghost.hideOnline"
        case hideTyping = "ghost.hideTyping"
        case hideStoryViews = "ghost.hideStoryViews"
        case keepHistory = "ghost.keepHistory"
        case ignoreCopyProtection = "ghost.ignoreCopyProtection"
        case disableAds = "ghost.disableAds"
    }

    private let defaults: UserDefaults

    private init() {
        self.defaults = UserDefaults(suiteName: sgAppGroupIdentifier()) ?? .standard
        var values: [String: Any] = [:]
        for key in Key.allCases {
            values[key.rawValue] = true
        }
        self.defaults.register(defaults: values)
    }

    public subscript(key: Key) -> Bool {
        get {
            return self.defaults.bool(forKey: key.rawValue)
        }
        set {
            self.defaults.set(newValue, forKey: key.rawValue)
            NotificationCenter.default.post(name: GhostSettings.didChangeNotification, object: nil)
        }
    }

    public var suppressesRead: Bool { return self[.ghostMode] && self[.hideRead] }
    public var suppressesOnline: Bool { return self[.ghostMode] && self[.hideOnline] }
    public var suppressesTyping: Bool { return self[.ghostMode] && self[.hideTyping] }
    public var suppressesStoryViews: Bool { return self[.ghostMode] && self[.hideStoryViews] }
    public var keepsHistory: Bool { return self[.keepHistory] }
    public var ignoresCopyProtection: Bool { return self[.ignoreCopyProtection] }
    public var disablesAds: Bool { return self[.disableAds] }

    /// Whether the API function `name` must not be sent. Secret chats (`readEncryptedHistory`) are never held back:
    /// their timers depend on it.
    public func suppressesRequest(_ name: String) -> Bool {
        switch name {
        case "messages.readHistory", "channels.readHistory", "messages.readDiscussion", "messages.readSavedHistory", "messages.readMessageContents", "channels.readMessageContents":
            return self.suppressesRead
        case "stories.readStories", "stories.incrementStoryViews":
            return self.suppressesStoryViews
        case "messages.getSponsoredMessages", "contacts.getSponsoredPeers":
            return self.disablesAds
        default:
            return false
        }
    }
}
