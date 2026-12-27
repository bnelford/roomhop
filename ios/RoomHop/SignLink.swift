import Foundation

/// A room-sign or share link (docs/room-signs.md), as found in a QR code or on
/// the clipboard.
struct SignLink {
    /// The same request, addressed to the page inside the app.
    let pageURL: URL

    /// Any host is accepted, because organizers can host their own copy. Only
    /// the documented parameters are passed on, and the page validates them.
    init?(_ text: String) {
        guard let link = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["https", "http"].contains(link.scheme?.lowercased()) else { return nil }
        let parameters = (link.percentEncodedQueryItems ?? []).filter { ["feed", "relay", "tz", "venue"].contains($0.name) }
        let room = link.percentEncodedFragment.flatMap { $0.hasPrefix("here-") ? $0 : nil }
        guard room != nil || parameters.contains(where: { $0.name == "feed" }) else { return nil }

        var page = URLComponents(url: BundleSchemeHandler.page, resolvingAgainstBaseURL: false)!
        // Without ?admin the page hides Load schedule… and the other organizer
        // tools after a scan, and the app has no address bar to get them back.
        page.percentEncodedQueryItems = [URLQueryItem(name: "admin", value: nil)] + parameters
        page.percentEncodedFragment = room
        guard let url = page.url else { return nil }
        pageURL = url
    }
}
