import OSLog
import Messages
import SwiftUI

let startupLog = Logger(subsystem: "Coucal", category: "Startup")

/// The iMessage extension's entry point: Messages creates this when someone
/// opens Coucal in a conversation. The screens themselves are SwiftUI
/// (MessagesRootView); the logic is in ChatModel.
final class MessagesViewController: MSMessagesAppViewController {
    private let model = ChatModel()
    private var opening: Task<Void, Never>?

    private func open(_ conversation: MSConversation) {
        opening?.cancel()
        opening = Task { [model] in
            guard !Task.isCancelled else { return }
            await model.activate(in: conversation)
            startupLog.notice("Activation returned")
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        startupLog.notice("Controller loaded")
        model.retryOpening = { [weak self] in
            guard let self, let chat = self.activeConversation else { return }
            self.open(chat)
        }
        model.currentStyle = { [weak self] in self?.presentationStyle ?? .compact }
        model.requestStyle = { [weak self] style in
            guard self?.presentationStyle != style else { return }
            self?.requestPresentationStyle(style)
        }
        model.activeChatKey = { [weak self] in
            self?.activeConversation.map { ConversationStore.key(for: $0) }
        }
        model.insertMessage = { [weak self] message in
            guard let conversation = self?.activeConversation else { throw CancellationError() }
            try await conversation.insert(message)
        }
        model.sendMessage = { [weak self] message in
            guard let conversation = self?.activeConversation else { throw CancellationError() }
            try await conversation.send(message)
        }
        model.openURL = { [weak self] url in
            // Extensions can't open other apps directly; this asks Messages to.
            self?.extensionContext?.open(url)
        }

        let host = UIHostingController(rootView: MessagesRootView(model: model))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        startupLog.notice("SwiftUI attached")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let empty = view.bounds.isEmpty
        startupLog.notice("View appeared, empty bounds: \(empty, privacy: .public)")
    }

    /// Runs each time Coucal opens in a conversation, including by tapping
    /// one of its bubbles.
    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        startupLog.notice("Activation requested")
        open(conversation)
    }

    /// A Coucal bubble was tapped while the extension was already open.
    override func didSelect(_ message: MSMessage, conversation: MSConversation) {
        super.didSelect(message, conversation: conversation)
        Task { await model.selected(message) }
    }
}
