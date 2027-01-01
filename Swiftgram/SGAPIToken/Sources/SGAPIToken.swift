import Foundation
import SwiftSignalKit
import AccountContext
import TelegramCore
import SGConfig

// Swiftgram's server identifies an account through its bot's web app. This client has no server: nothing is asked.

public enum SGAPITokenError {
    case generic(String? = nil)
}

public func getSGApiToken(context: AccountContext, botUsername: String = SG_CONFIG.botUsername) -> Signal<String, SGAPITokenError> {
    return .fail(.generic("Swiftgram's server is not used"))
}

public func getSGSettingsURL(context: AccountContext, botUsername: String = SG_CONFIG.botUsername, url: String = SG_CONFIG.webappUrl, themeParams: [String: Any]? = nil) -> Signal<String, SGAPITokenError> {
    return .fail(.generic("Swiftgram's server is not used"))
}
