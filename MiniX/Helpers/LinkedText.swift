import Foundation

/*
 * Turns a post's text into text with clickable links. Finds web addresses the way Mail
 * does, with or without "https://": "see github.com/vojto/minix" gets a link too.
 * Clicking opens the link in the browser.
 */

enum LinkedText {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        let matches = detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? []
        for match in matches {
            guard let url = match.url,
                  let range = Range(match.range, in: text),
                  let linkRange = Range(range, in: result) else { continue }
            result[linkRange].link = url
        }
        return result
    }
}
