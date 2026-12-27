import UIKit
import UniformTypeIdentifiers

/// "Share to YASH": takes the first link in what was shared, queues it for the app, shows a short confirmation.
final class ShareViewController: UIViewController {
    private let card = UIView()
    private let icon = UIImageView()
    private let label = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        card.backgroundColor = UIColor(red: 0.76, green: 0.26, blue: 0.20, alpha: 1)
        card.layer.cornerRadius = 22
        card.translatesAutoresizingMaskIntoConstraints = false
        icon.image = UIImage(systemName: "bookmark.fill"); icon.tintColor = .white
        icon.preferredSymbolConfiguration = .init(pointSize: 30, weight: .semibold)
        label.text = "Saving…"; label.textColor = .white; label.textAlignment = .center; label.numberOfLines = 2
        label.font = .systemFont(ofSize: 16, weight: .bold)
        let stack = UIStackView(arrangedSubviews: [icon, label]); stack.axis = .vertical; stack.spacing = 10; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack); view.addSubview(card)
        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor), card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: 220),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24), stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16), stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
        ])
        Task { await handle() }
    }

    private func handle() async {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        var found: String?
        var title = ""
        outer: for item in items {
            if title.isEmpty, let t = item.attributedContentText?.string ?? item.attributedTitle?.string, t.count < 80, !t.contains("http") { title = t }
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                   let v = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier), let u = v as? URL {
                    found = u.absoluteString; break outer
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let v = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier), let s = v as? String, let u = Self.firstLink(in: s) {
                    found = u; break outer
                }
            }
            if found == nil, let s = item.attributedContentText?.string, let u = Self.firstLink(in: s) { found = u; break }
        }
        await MainActor.run {
            if let link = found, PendingShares.add(urlString: link, title: title) {
                icon.image = UIImage(systemName: "checkmark.circle.fill"); label.text = "Saved to YASH"
            } else {
                icon.image = UIImage(systemName: "exclamationmark.circle.fill"); label.text = "No link found to save"
            }
        }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        extensionContext?.completeRequest(returningItems: nil)
    }

    private static func firstLink(in text: String) -> String? {
        let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        return d?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))?.url?.absoluteString
    }
}
