import Foundation

/// A Wikipedia edition. `code` is its subdomain, which is also the prefix
/// other editions use to link to it (Alemannic is "als", not ISO "gsw").
public struct WikipediaLanguage: Identifiable, Hashable, Sendable {
    public let code: String
    public let name: String         // in English
    public let nativeName: String
    public var id: String { code }
}

/// An English article found by a search, with its title in the language asked
/// for (nil when that edition has no version of it).
public struct WikipediaHit: Identifiable, Hashable, Sendable {
    public let title: String
    public let localTitle: String?
    public var id: String { title }
}

/// How much of an article to take, in characters, cut at a paragraph.
public enum WikipediaLength: String, CaseIterable, Sendable {
    case excerpt, long, whole

    public var label: String {
        switch self {
        case .excerpt: return "Excerpt"
        case .long: return "Long"
        case .whole: return "Whole Article"
        }
    }

    var limit: Int? {
        switch self {
        case .excerpt: return 2_000
        case .long: return 8_000
        case .whole: return nil
        }
    }
}

/// Sample text from Wikipedia (CC BY-SA 4.0) in any of its languages. Every
/// call returns nil when Wikipedia can't be reached or answers nonsense.
public enum WikipediaClient {

    // MARK: Requests

    // Wikimedia's User-Agent policy wants a way to reach whoever runs the client.
    private static let userAgent = "TypeProofing/2.0 (https://www.dograytype.com; font proofing app by Dogray Type Foundry)"

    private static func query(_ code: String, site: String = "wikipedia.org",
                              _ parameters: [String: String]) async -> [String: Any]? {
        var components = URLComponents(string: "https://\(code).\(site)/w/api.php")
        let all = parameters.merging(["format": "json", "formatversion": "2", "maxlag": "5"]) { a, _ in a }
        components?.queryItems = all.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private static func pages(_ response: [String: Any]?) -> [[String: Any]]? {
        guard let response else { return nil }
        // A search with no matches has no "query" at all.
        return (response["query"] as? [String: Any])?["pages"] as? [[String: Any]] ?? []
    }

    // MARK: Languages

    /// Every open Wikipedia edition, by English name.
    public static func languages() async -> [WikipediaLanguage]? {
        guard let matrix = await query("meta", site: "wikimedia.org", [
            "action": "sitematrix", "smtype": "language",
            "smlangprop": "name|localname|site", "smsiteprop": "url|code",
        ])?["sitematrix"] as? [String: Any] else { return nil }

        var out: [WikipediaLanguage] = []
        for case let language as [String: Any] in matrix.values {
            guard let sites = language["site"] as? [[String: Any]],
                  let wiki = sites.first(where: { $0["code"] as? String == "wiki" && $0["closed"] == nil }),
                  let host = (wiki["url"] as? String).flatMap(URL.init(string:))?.host,
                  let code = host.split(separator: ".").first.map(String.init) else { continue }
            let native = language["name"] as? String ?? code
            out.append(WikipediaLanguage(code: code, name: language["localname"] as? String ?? native, nativeName: native))
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: Articles

    /// English articles matching `text`, each followed to `language`'s
    /// edition: titles can be searched in English whatever the language.
    public static func search(_ text: String, language: String) async -> [WikipediaHit]? {
        var parameters = [
            "action": "query", "generator": "search", "gsrsearch": text,
            "gsrnamespace": "0", "gsrlimit": "12",
        ]
        if language != "en" {
            parameters.merge(["prop": "langlinks", "lllang": language, "lllimit": "max"]) { a, _ in a }
        }
        guard let found = pages(await query("en", parameters)) else { return nil }
        return found
            .sorted { ($0["index"] as? Int ?? 0) < ($1["index"] as? Int ?? 0) }
            .compactMap { page in
                guard let title = page["title"] as? String else { return nil }
                let link = (page["langlinks"] as? [[String: Any]])?.first?["title"] as? String
                return WikipediaHit(title: title, localTitle: language == "en" ? title : link)
            }
    }

    /// The running text of an article.
    public static func article(_ title: String, language: String, length: WikipediaLength) async -> String? {
        let found = pages(await query(language, [
            "action": "query", "prop": "extracts", "explaintext": "1", "redirects": "1", "titles": title,
        ]))
        guard let extract = found?.first?["extract"] as? String else { return nil }
        let text = runningText(extract, limit: length.limit)
        return text.isEmpty ? nil : text
    }

    /// The longest of ten random articles: a single random one is usually a
    /// stub of a sentence or two.
    public static func randomArticle(language: String, length: WikipediaLength) async -> String? {
        let found = pages(await query(language, [
            "action": "query", "generator": "random", "grnnamespace": "0", "grnlimit": "10", "prop": "info",
        ]))
        guard let longest = found?.max(by: { ($0["length"] as? Int ?? 0) < ($1["length"] as? Int ?? 0) }),
              let title = longest["title"] as? String else { return nil }
        return await article(title, language: language, length: length)
    }

    // MARK: Text

    /// Where an article's running text ends: its lists of links and sources.
    private static let stopHeadings: Set<String> = [
        "See also", "References", "Further reading", "External links", "Notes", "Gallery", "Image gallery",
        "انظر أيضًا", "انظر أيضا", "المراجع", "مراجع", "وصلات خارجية", "مصادر", "قراءات إضافية", "ملاحظات",
        "الهوامش", "معرض الصور", "معرض صور",
    ]

    /// A paragraph this long is prose, not an entry in a list of sources.
    private static let proseLength = 200

    /// An article's paragraphs without its headings, up to the first heading
    /// that opens its lists of links and sources. Those headings are known in
    /// English and Arabic only; in any other language the closing sections are
    /// told by what they hold, and go when they have no paragraph of prose.
    static func runningText(_ extract: String, limit: Int?) -> String {
        var sections: [[String]] = [[]]     // paragraphs; the first is the introduction
        for line in extract.split(separator: "\n") {
            let line = line.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.hasPrefix("=="), line.hasSuffix("==") {
                if stopHeadings.contains(line.trimmingCharacters(in: CharacterSet(charactersIn: "= "))) { break }
                sections.append([])
            } else {
                sections[sections.count - 1].append(line)
            }
        }
        while sections.count > 1, !sections[sections.count - 1].contains(where: { $0.count >= proseLength }) {
            sections.removeLast()
        }
        // The plain text writes a mixed number as "1+1⁄4": a no-break space instead.
        let paragraphs = sections.joined().map {
            $0.replacingOccurrences(of: #"(\d)\+(\d+⁄\d)"#, with: "$1\u{00A0}$2", options: .regularExpression)
        }
        guard let limit else { return paragraphs.joined(separator: "\n") }

        var kept: [String] = []
        var count = 0
        for paragraph in paragraphs {
            if count + paragraph.count > limit { break }
            kept.append(paragraph)
            count += paragraph.count
        }
        if kept.isEmpty, let first = paragraphs.first {     // one paragraph longer than the limit: cut at a word
            let clipped = first.prefix(limit)
            return String(clipped[..<(clipped.lastIndex(of: " ") ?? clipped.endIndex)])
        }
        return kept.joined(separator: "\n")
    }
}
