import Foundation

nonisolated enum NovelReadingError: LocalizedError {
    case hidden
    case missingText

    var errorDescription: String? {
        switch self {
        case .hidden: "作品受阅读权限或当前内容过滤设置限制。"
        case .missingText: "无法读取这篇小说的正文。"
        }
    }
}

nonisolated struct NovelDocument: Sendable {
    enum Block: Sendable {
        case text(AttributedString)
        case chapter(String)
        case jump(page: Int)
        case image(url: URL?, artworkID: Int?)
    }

    let pages: [[Block]]

    @concurrent
    static func read(from data: Data) async throws -> Self {
        let html = String(decoding: data, as: UTF8.self)
        guard let json = novelObject(in: html),
              let object = try JSONSerialization.jsonObject(with: json) as? [String: Any],
              let text = object["text"] as? String else {
            throw NovelReadingError.missingText
        }
        let images = object["images"] as? [String: Any] ?? [:]
        let illustrations = object["illusts"] as? [String: Any] ?? [:]
        let pages = try text.components(separatedBy: "[newpage]").map { page in
            try Task.checkCancellation()
            var blocks: [Block] = []
            var start = page.startIndex
            func appendText(until end: String.Index) {
                let value = page[start..<end].trimmingCharacters(in: .newlines)
                if !value.isEmpty { blocks.append(.text(inlineText(value))) }
            }

            for match in page.matches(of: #/\[(chapter|jump|uploadedimage|pixivimage):([^\]\n]+)\]/#) {
                appendText(until: match.range.lowerBound)
                let value = String(match.2)
                switch match.1 {
                case "chapter":
                    blocks.append(.chapter(value))
                case "jump":
                    if let number = Int(value), number > 0 { blocks.append(.jump(page: number)) }
                case "uploadedimage":
                    let image = images[value] as? [String: Any]
                    let url = imageURL(in: image?["urls"], sizes: ["1200x1200", "original", "480mw"])
                    blocks.append(.image(url: url, artworkID: nil))
                default:
                    let attachment = illustrations[value] as? [String: Any]
                    let illustration = attachment?["illust"] as? [String: Any]
                    let url = imageURL(in: illustration?["images"], sizes: ["medium", "original", "small"])
                    let id = value.split(separator: "-").first.flatMap { Int($0) }
                    blocks.append(.image(url: url, artworkID: id))
                }
                start = match.range.upperBound
            }
            appendText(until: page.endIndex)
            return blocks
        }
        return Self(pages: pages)
    }

    private static func imageURL(in value: Any?, sizes: [String]) -> URL? {
        guard let urls = value as? [String: Any] else { return nil }
        for size in sizes {
            if let string = urls[size] as? String, let url = URL(string: string),
               ["https", "http"].contains(url.scheme) {
                return url
            }
        }
        return nil
    }

    // The web reader embeds a JSON object alongside other JavaScript properties.
    private static func novelObject(in html: String) -> Data? {
        guard let marker = html.range(of: #"(?<!\w)(?:"novel"|novel)\s*:\s*(?=\{)"#, options: .regularExpression) else {
            return nil
        }
        let bytes = html[marker.upperBound...].utf8
        var depth = 0
        var quoted = false
        var escaped = false
        for index in bytes.indices {
            let byte = bytes[index]
            if quoted {
                if escaped {
                    escaped = false
                } else if byte == UInt8(ascii: "\\") {
                    escaped = true
                } else if byte == UInt8(ascii: "\"") {
                    quoted = false
                }
            } else {
                switch byte {
                case UInt8(ascii: "\""): quoted = true
                case UInt8(ascii: "{"): depth += 1
                case UInt8(ascii: "}"):
                    depth -= 1
                    if depth == 0 { return Data(bytes[...index]) }
                default: break
                }
            }
        }
        return nil
    }

    private static func inlineText(_ value: String) -> AttributedString {
        var result = AttributedString()
        var start = value.startIndex
        for match in value.matches(of: #/\[\[(rb|jumpuri):([^\]\n]+?)[>＞]([^\]\n]+)\]\]/#) {
            result += AttributedString(value[start..<match.range.lowerBound])
            let label = match.2.trimmingCharacters(in: .whitespaces)
            let target = match.3.trimmingCharacters(in: .whitespaces)
            var span = AttributedString(label)
            if match.1 == "rb" {
                span += AttributedString("（\(target)）")
            } else if let url = URL(string: target), ["http", "https"].contains(url.scheme) {
                span.link = url
            }
            result += span
            start = match.range.upperBound
        }
        result += AttributedString(value[start...])
        return result
    }
}
