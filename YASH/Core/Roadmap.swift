import Foundation

/// Turns a pasted roadmap (e.g. from ChatGPT) into ordered steps.
/// Pure text and date rules: works offline, and the user always previews the result before anything is added.
enum RoadmapPlanner {
    /// Steps in the order written. Headings ("Week 1:", "## Phase 2", "BASICS:") are skipped; bullets and numbering are stripped.
    static func parse(_ text: String) -> [String] {
        var out: [String] = []
        let bulletRx = #"^\s*([-•*–]|\d+[.)]|\(\d+\))\s+"#
        let hasBullets = text.components(separatedBy: .newlines).contains { $0.range(of: bulletRx, options: .regularExpression) != nil }
        for raw in text.components(separatedBy: .newlines) {
            var s = raw.trimmingCharacters(in: .whitespaces)
            if s.isEmpty { continue }
            if s.hasPrefix("#") { continue }                                   // markdown heading
            if s.allSatisfy({ $0 == "-" || $0 == "=" || $0 == "_" || $0 == "*" }) { continue }
            let isBullet = s.range(of: #"^([-•*–]|\d+[.)]|\(\d+\))\s+"#, options: .regularExpression) != nil
            s = s.replacingOccurrences(of: #"^([-•*–]|\d+[.)]|\(\d+\))\s+"#, with: "", options: .regularExpression)
            s = s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
            s = s.trimmingCharacters(in: .whitespaces)
            if s.isEmpty { continue }
            if !isBullet {
                if s.hasSuffix(":") { continue }                               // "Week 1:" style heading
                if hasBullets, s.range(of: #"^(week|phase|month|stage|level|day)\s*\d+"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }   // "Week 1: Basics" above its bullets
                if s.range(of: #"^(week|phase|month|stage|level|day)\s*\d+\s*[:\-–]?[^a-z]*$"#, options: [.regularExpression, .caseInsensitive]) != nil { continue }
            }
            s = s.replacingOccurrences(of: #"^(step|day)\s*\d+\s*[:\-–.]\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
            if s.count > 3 { out.append(s) }
        }
        return out
    }
}

extension RoadmapPlanner {
    /// A "# Title" line at the top, if the paste has one.
    static func title(from text: String) -> String? {
        guard let first = text.components(separatedBy: .newlines).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
              first.hasPrefix("#") else { return nil }
        let t = first.drop(while: { $0 == "#" || $0 == " " }).trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? nil : t
    }
}

/// A whole roadmap pasted in one go (e.g. copied from ChatGPT): a title for each step, with the links that belong to it.
struct ParsedStep: Equatable { var title: String; var links: [StepResource] }

extension RoadmapPlanner {
    private static func link(_ title: String, _ url: String) -> StepResource? {
        guard let u = URL(string: url), u.scheme?.hasPrefix("http") == true else { return nil }
        var r = StepResource(); r.kind = .link; r.value = u.absoluteString
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        r.title = t.isEmpty ? (u.host?.replacingOccurrences(of: "www.", with: "") ?? "Link") : t
        return r
    }

    /// Splits one line into its plain text and the links on it. Handles [name](url) and bare addresses.
    static func splitLinks(_ line: String) -> (text: String, links: [StepResource]) {
        var text = line.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
        var links: [StepResource] = []
        let md = try! NSRegularExpression(pattern: #"\[([^\]]*)\]\((https?://[^)\s]+)\)"#)
        for m in md.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let ns = text as NSString
            if let l = link(ns.substring(with: m.range(at: 1)), ns.substring(with: m.range(at: 2))) { links.insert(l, at: 0) }
            text = (text as NSString).replacingCharacters(in: m.range, with: ns.substring(with: m.range(at: 1)))
        }
        let bare = try! NSRegularExpression(pattern: #"https?://[^\s)\]>]+"#)
        for m in bare.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let ns = text as NSString
            let raw = ns.substring(with: m.range).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?"))
            if let l = link("", raw) { links.insert(l, at: 0) }
            text = ns.replacingCharacters(in: m.range, with: "")
        }
        text = text.replacingOccurrences(of: "()", with: "").replacingOccurrences(of: "[]", with: "")
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: " -–—:|,([\t"))
        return (text, links)
    }

    /// Numbered steps take the links written under them ("Resource: …", sub-bullets). With no numbering, every line is a step
    /// and a line that is only a link joins the step above it.
    static func parseDetailed(_ text: String) -> [ParsedStep] {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let numRx = #"^(\*\*)?\s*(\d+[.)]|\(\d+\)|step\s*\d+\s*[:.\-–)]|day\s*\d+\s*[:.\-–)])\s*"#
        let numbered = lines.contains { $0.range(of: numRx, options: [.regularExpression, .caseInsensitive]) != nil }
        if numbered {
            var out: [ParsedStep] = []
            for raw in lines {
                if raw.hasPrefix("#") { continue }
                if raw.range(of: numRx, options: [.regularExpression, .caseInsensitive]) != nil {
                    let stripped = raw.replacingOccurrences(of: numRx, with: "", options: [.regularExpression, .caseInsensitive])
                    let (t, links) = splitLinks(stripped)
                    if t.count > 1 { out.append(ParsedStep(title: t, links: links)) }
                } else if !out.isEmpty {
                    out[out.count - 1].links += splitLinks(raw).links      // anything with a link, under a step, belongs to it
                }
            }
            return out
        }
        var out: [ParsedStep] = []
        let stepTitles = parse(text)
        var titleIndex = 0
        for raw in lines {
            let (t, links) = splitLinks(raw.replacingOccurrences(of: #"^([-•*–]|\d+[.)]|\(\d+\))\s+"#, with: "", options: .regularExpression))
            if !links.isEmpty && t.range(of: #"^(resources?|links?|watch|read|source)?\s*[:\-–]?\s*$"#, options: [.regularExpression, .caseInsensitive]) != nil, !out.isEmpty {
                out[out.count - 1].links += links; continue
            }
            if titleIndex < stepTitles.count, !t.isEmpty, stepTitles[titleIndex].contains(t.prefix(max(1, min(t.count, 12)))) || stepTitles[titleIndex].hasPrefix(t) {
                out.append(ParsedStep(title: StepResource.extract(from: stepTitles[titleIndex]).title, links: links)); titleIndex += 1
            }
        }
        return out.isEmpty ? stepTitles.map { let e = StepResource.extract(from: $0); return ParsedStep(title: e.title, links: e.links) } : out
    }
}
