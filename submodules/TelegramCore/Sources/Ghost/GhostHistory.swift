import Foundation
import Postbox
import SwiftSignalKit
import SGSimpleSettings

/// What this client remembers about a message: when the server deleted it, and its texts before each edit.
public final class GhostHistoryMessageAttribute: MessageAttribute {
    public struct Edit: Equatable {
        public let date: Int32
        public let text: String

        public init(date: Int32, text: String) {
            self.date = date
            self.text = text
        }
    }

    public let deletedAt: Int32?
    public let edits: [Edit]

    public init(deletedAt: Int32?, edits: [Edit]) {
        self.deletedAt = deletedAt
        self.edits = edits
    }

    required public init(decoder: PostboxDecoder) {
        self.deletedAt = decoder.decodeOptionalInt32ForKey("d")
        let dates = decoder.decodeInt32ArrayForKey("ed")
        let texts = decoder.decodeStringArrayForKey("et")
        self.edits = zip(dates, texts).map { Edit(date: $0.0, text: $0.1) }
    }

    public func encode(_ encoder: PostboxEncoder) {
        if let deletedAt = self.deletedAt {
            encoder.encodeInt32(deletedAt, forKey: "d")
        } else {
            encoder.encodeNil(forKey: "d")
        }
        encoder.encodeInt32Array(self.edits.map { $0.date }, forKey: "ed")
        encoder.encodeStringArray(self.edits.map { $0.text }, forKey: "et")
    }
}

public extension Message {
    var ghostHistory: GhostHistoryMessageAttribute? {
        for attribute in self.attributes {
            if let attribute = attribute as? GhostHistoryMessageAttribute {
                return attribute
            }
        }
        return nil
    }
}

public extension EngineMessage {
    var ghostHistory: GhostHistoryMessageAttribute? {
        return self._asMessage().ghostHistory
    }
}

private let ghostMaxStoredEdits = 30

/// Secret chats, timed messages and service messages: keeps everything except service messages and already-expired placeholders.
private func ghostCanKeepHistory(_ message: Message) -> Bool {
    guard message.id.namespace == Namespaces.Message.Cloud || message.id.peerId.namespace == Namespaces.Peer.SecretChat else {
        return false
    }
    return !message.media.contains(where: { $0 is TelegramMediaAction || $0 is TelegramMediaExpiredContent })
}

private let ghostMaxFetchedFileSize: Int64 = 100 * 1024 * 1024

/// Protects the files of a message its sender deleted or whose timer expired from the cache cleanup. In a private chat
/// it also asks for what had not been downloaded: the server often still serves a file shortly after its message is gone.
func ghostKeepMedia(of message: Message, mediaBox: MediaBox) {
    var ids: [MediaResourceId] = []
    addMessageMediaResourceIdsToRemove(message: message, resourceIds: &ids)
    mediaBox.ghostKeep(Array(Set(ids)))
    
    guard mediaBox.isMainProcess, message.id.peerId.namespace == Namespaces.Peer.CloudUser else {
        return
    }
    for media in message.effectiveMedia {
        let resource: MediaResource
        let contentType: MediaResourceUserContentType
        if let image = media as? TelegramMediaImage, let representation = largestImageRepresentation(image.representations) {
            resource = representation.resource
            contentType = .image
        } else if let file = media as? TelegramMediaFile, let size = file.size, size <= ghostMaxFetchedFileSize {
            resource = file.resource
            contentType = MediaResourceUserContentType(file: file)
        } else {
            continue
        }
        if mediaBox.completedResourcePath(resource) != nil {
            continue
        }
        let _ = fetchedMediaResource(mediaBox: mediaBox, userLocation: .peer(message.id.peerId), userContentType: contentType, reference: .media(media: .message(message: MessageReference(message), media: media), resource: resource)).start()
    }
}

/// Keeps `previous`'s real media when a server copy tries to replace it with `TelegramMediaExpiredContent`.
func ghostPreservingUnexpiredMedia(previous: Message, updated: StoreMessage) -> StoreMessage {
    guard GhostSettings.shared.keepsHistory else {
        return updated
    }
    let updatedHasExpired = updated.media.contains(where: { $0 is TelegramMediaExpiredContent })
    let previousHasRealMedia = previous.media.contains(where: { $0 is TelegramMediaImage || $0 is TelegramMediaFile })
    guard updatedHasExpired && previousHasRealMedia else {
        return updated
    }
    let timestamp = Int32(CFAbsoluteTimeGetCurrent() + NSTimeIntervalSince1970)
    var attributes = updated.attributes.filter {
        !($0 is GhostHistoryMessageAttribute) && !($0 is AutoclearTimeoutMessageAttribute) && !($0 is AutoremoveTimeoutMessageAttribute)
    }
    let history = previous.ghostHistory
    attributes.append(GhostHistoryMessageAttribute(deletedAt: history?.deletedAt ?? timestamp, edits: history?.edits ?? []))
    return updated.withUpdatedAttributes(attributes).withUpdatedMedia(previous.media)
}

/// Marks the stored messages of `ids` that the server deleted or whose timer expired, and returns the ids that are still to be deleted here.
func ghostKeepDeletedMessages(transaction: Transaction, mediaBox: MediaBox, ids: [MessageId]) -> [MessageId] {
    guard GhostSettings.shared.keepsHistory else {
        return ids
    }
    let timestamp = Int32(CFAbsoluteTimeGetCurrent() + NSTimeIntervalSince1970)
    return ids.filter { id in
        guard let message = transaction.getMessage(id), ghostCanKeepHistory(message) else {
            return true
        }
        if message.ghostHistory?.deletedAt != nil {
            return false
        }
        transaction.updateMessage(id, update: { currentMessage in
            var attributes = currentMessage.attributes.filter {
                !($0 is GhostHistoryMessageAttribute) && !($0 is AutoclearTimeoutMessageAttribute) && !($0 is AutoremoveTimeoutMessageAttribute)
            }
            attributes.append(GhostHistoryMessageAttribute(deletedAt: timestamp, edits: currentMessage.ghostHistory?.edits ?? []))
            return .update(StoreMessage(id: currentMessage.id, customStableId: nil, globallyUniqueId: currentMessage.globallyUniqueId, groupingKey: currentMessage.groupingKey, threadId: currentMessage.threadId, timestamp: currentMessage.timestamp, flags: StoreMessageFlags(currentMessage.flags), tags: currentMessage.tags, globalTags: currentMessage.globalTags, localTags: currentMessage.localTags, forwardInfo: currentMessage.forwardInfo.flatMap(StoreMessageForwardInfo.init), authorId: currentMessage.author?.id, text: currentMessage.text, attributes: attributes, media: currentMessage.media))
        })
        ghostKeepMedia(of: message, mediaBox: mediaBox)
        return false
    }
}

/// `updated` with the text it replaces remembered, if an edit changed it.
func ghostRememberingEdit(previous: Message, updated: StoreMessage) -> StoreMessage {
    let updated = ghostPreservingUnexpiredMedia(previous: previous, updated: updated)
    guard GhostSettings.shared.keepsHistory, ghostCanKeepHistory(previous), !previous.text.isEmpty, previous.text != updated.text else {
        return updated
    }
    let history = previous.ghostHistory
    let date = previous.editedTime ?? previous.timestamp
    let edits = (history?.edits ?? []) + [GhostHistoryMessageAttribute.Edit(date: date, text: previous.text)]
    var attributes = updated.attributes.filter { !($0 is GhostHistoryMessageAttribute) }
    attributes.append(GhostHistoryMessageAttribute(deletedAt: history?.deletedAt, edits: Array(edits.suffix(ghostMaxStoredEdits))))
    return updated.withUpdatedAttributes(attributes)
}

/// The messages of `ids` whose contents must be reported as read although reads are hidden: media with a view timer,
/// whose sender's copy and countdown depend on it. Every id when reads are not hidden.
func ghostMessageContentsToRead(transaction: Transaction, ids: [MessageId]) -> [MessageId] {
    guard GhostSettings.shared.suppressesRead else {
        return ids
    }
    return ids.filter { id in
        guard let message = transaction.getMessage(id) else {
            return false
        }
        return message.hasMediaViewTimer || message.media.contains(where: { $0 is TelegramMediaExpiredContent })
    }
}
