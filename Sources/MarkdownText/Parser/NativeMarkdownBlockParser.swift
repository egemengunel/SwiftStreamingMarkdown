//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

// Parses prose, headings, flat lists, blockquotes and breaks into native SwiftUI models.
enum NativeMarkdownBlockParser {

  static func parse(_ chunk: String) -> HybridMarkdownBlock? {
    guard !requiresRichDocument(chunk) else { return nil }

    let lines = chunk.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    guard let firstLine = lines.first else { return nil }
    let firstTrimmed = firstLine.drop(while: { $0 == " " || $0 == "\t" })

    if lines.count == 1 && MarkdownBlockSplitter.isThematicBreak(firstTrimmed) {
      return .thematicBreak
    }

    if lines.count == 1, let (level, body) = MarkdownBlockSplitter.parseATXHeading(firstTrimmed) {
      guard !body.isEmpty, let attributed = parseInlineMarkdown(body) else { return nil }
      return .heading(level: level, text: attributed)
    }

    if let items = parseFlatList(lines) {
      return .list(items: items)
    }

    if let quote = parseSimpleBlockQuote(lines) {
      return .blockQuote(quote)
    }

    // Reject setext headings or unparsed special blocks so SwiftStreamingMarkdown handles them.
    if lines.count >= 2, let second = lines.dropFirst().first {
      let trimmedSecond = second.trimmingCharacters(in: .whitespaces)
      if trimmedSecond.count >= 3,
        trimmedSecond.allSatisfy({ $0 == "=" }) || trimmedSecond.allSatisfy({ $0 == "-" }) {
        return nil
      }
    }
    if firstTrimmed.first == "|" || firstTrimmed.first == ">" {
      return nil
    }

    let paragraphSource = lines
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .joined(separator: " ")
    guard let attributed = parseInlineMarkdown(paragraphSource) else { return nil }
    return .paragraph(attributed)
  }

  private static func requiresRichDocument(_ chunk: String) -> Bool {
    if chunk.contains(#"\("#) || chunk.contains(#"\["#) || chunk.contains("$$") {
      return true
    }
    if chunk.contains("```") || chunk.contains("~~~") || chunk.contains("![") {
      return true
    }
    // GFM tables contain a pipe separator row.
    if chunk.contains("|") && chunk.contains("---") {
      return true
    }
    return false
  }

  private static func parseFlatList(_ lines: [Substring]) -> [HybridMarkdownBlock.ListItem]? {
    var items: [HybridMarkdownBlock.ListItem] = []
    var currentMarker: String?
    var currentParts: [String] = []

    func flushItem() -> Bool {
      guard let marker = currentMarker else { return true }
      let joined = currentParts.joined(separator: " ")
      guard let attributed = parseInlineMarkdown(joined) else { return false }
      items.append(.init(id: items.count, marker: marker, text: attributed))
      currentMarker = nil
      currentParts.removeAll(keepingCapacity: true)
      return true
    }

    for line in lines {
      let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
      if trimmed.isEmpty { continue }

      // Nested lists fall back to SwiftStreamingMarkdown.
      let leadingSpaces = line.prefix(while: { $0 == " " }).count
      if leadingSpaces >= 2 || line.first == "\t" {
        if MarkdownBlockSplitter.parseListMarker(trimmed) != nil {
          return nil
        }
        guard currentMarker != nil else { return nil }
        currentParts.append(trimmed.trimmingCharacters(in: .whitespaces))
        continue
      }

      if let parsed = MarkdownBlockSplitter.parseListMarker(trimmed), !parsed.isTask {
        guard flushItem() else { return nil }
        currentMarker = parsed.marker
        currentParts = [parsed.content]
      } else {
        return nil
      }
    }

    guard flushItem(), !items.isEmpty else { return nil }
    return items
  }

  private static func parseSimpleBlockQuote(_ lines: [Substring]) -> AttributedString? {
    var stripped: [String] = []
    for line in lines {
      let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
      guard trimmed.first == ">" else { return nil }
      let inner = trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
      if inner.hasPrefix(">") || inner.hasPrefix("#") || MarkdownBlockSplitter.parseListMarker(inner[...]) != nil {
        return nil
      }
      stripped.append(inner)
    }
    let joined = stripped.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !joined.isEmpty else { return nil }
    return parseInlineMarkdown(joined)
  }

  private static func parseInlineMarkdown(_ raw: String) -> AttributedString? {
    let options = AttributedString.MarkdownParsingOptions(
      interpretedSyntax: .inlineOnlyPreservingWhitespace
    )
    guard var attributed = try? AttributedString(markdown: raw, options: options) else {
      return nil
    }
    for run in attributed.runs {
      if let intent = run.inlinePresentationIntent, intent.contains(.code) {
        attributed[run.range].font = Font.system(.callout, design: .monospaced)
        #if canImport(UIKit)
        attributed[run.range].backgroundColor = Color(.systemGray6)
        #else
        attributed[run.range].backgroundColor = Color(nsColor: .controlBackgroundColor)
        #endif
      }
    }
    return attributed
  }
}
