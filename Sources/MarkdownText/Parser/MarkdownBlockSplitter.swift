//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

// Splits completed markdown into independent top-level blocks for lazy row mounting.
enum MarkdownBlockSplitter {

  static func displayMath(_ chunk: Substring) -> String? {
    guard chunk.count > 4, let closing = openingBlockMath(chunk), chunk.hasSuffix(closing) else { return nil }
    let latex = chunk.dropFirst(2).dropLast(2).trimmingCharacters(in: .whitespacesAndNewlines)
    return latex.isEmpty ? nil : latex
  }

  static func split(_ text: Substring, isStreaming: Bool = false) -> [Substring] {
    let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    guard !lines.isEmpty else { return [] }

    var blocks: [Substring] = []
    var current: [Substring] = []

    var fenceChar: Character?
    var fenceLength = 0
    var closedFenceIndex: Int?
    var mathDelimiter: String?
    var inList = false
    var inOrderedList = false
    var inTable = false
    var inBlockQuote = false

    func flush() {
      guard let first = current.first, let last = current.last else { return }
      let block = text[first.startIndex..<last.endIndex].trimmingPrefix(while: \.isWhitespace)
      if let end = block.lastIndex(where: { !$0.isWhitespace }) {
        blocks.append(block[...end])
      }
      current.removeAll(keepingCapacity: true)
      inList = false
      inOrderedList = false
      inTable = false
      inBlockQuote = false
    }

    for index in lines.indices {
      let line = lines[index]
      let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })

      // Inside fenced code block.
      if let activeFence = fenceChar {
        current.append(line)
        if isClosingFence(trimmed, char: activeFence, minLength: fenceLength) {
          fenceChar = nil
          fenceLength = 0
          if !inList {
            flush()
            closedFenceIndex = blocks.indices.last
          }
        }
        continue
      }

      // Inside multi-line block math.
      if let activeMath = mathDelimiter {
        current.append(line)
        if trimmed.trimmingCharacters(in: .whitespaces).hasSuffix(activeMath) {
          mathDelimiter = nil
          if !inList {
            flush()
          }
        }
        continue
      }

      // Blank line separates blocks unless a list continues.
      if trimmed.isEmpty {
        if inList, shouldContinueList(lines: lines, after: index, ordered: inOrderedList) {
          current.append(line)
        } else {
          flush()
        }
        continue
      }

      // Opening fenced code block.
      if let (char, count) = openingFence(trimmed) {
        let indented = hasListContinuationIndent(line)
        if !(inList && indented) {
          flush()
        }
        current.append(line)
        fenceChar = char
        fenceLength = count
        continue
      }

      // Display math block ($$...$$ or \[...\]).
      if let delimiter = openingBlockMath(trimmed) {
        if !inList {
          flush()
        }
        current.append(line)
        if !closesBlockMathOnSameLine(trimmed, closing: delimiter) {
          mathDelimiter = delimiter
        } else if !inList {
          flush()
        }
        continue
      }

      if parseATXHeading(trimmed) != nil {
        flush()
        current.append(line)
        flush()
        continue
      }

      // Thematic break when not underlining a setext heading.
      if current.isEmpty && isThematicBreak(trimmed) {
        current.append(line)
        flush()
        continue
      }

      // Table rows stay together.
      if isTableLine(trimmed) {
        if !inTable {
          flush()
          inTable = true
        }
        current.append(line)
        continue
      } else if inTable {
        flush()
      }

      // Blockquotes stay together.
      if trimmed.first == ">" {
        if !inBlockQuote {
          flush()
          inBlockQuote = true
        }
        current.append(line)
        continue
      } else if inBlockQuote {
        flush()
      }

      if let parsed = parseListMarker(trimmed) {
        if !inList {
          flush()
          inList = true
          inOrderedList = parsed.isOrdered
        }
        current.append(line)
        continue
      }

      if inList && hasListContinuationIndent(line) {
        current.append(line)
        continue
      } else if inList {
        flush()
      }

      current.append(line)
    }

    flush()
    // Only standalone display math and a confirmed closing fence cannot continue.
    if isStreaming, let last = blocks.last, closedFenceIndex != blocks.indices.last, displayMath(last) == nil {
      blocks.removeLast()
    }
    return blocks
  }

  static func isThematicBreak(_ trimmed: Substring) -> Bool {
    guard let marker = trimmed.first, marker == "-" || marker == "*" || marker == "_" else { return false }
    var count = 0
    for char in trimmed {
      if char == marker {
        count += 1
      } else if char != " " && char != "\t" {
        return false
      }
    }
    return count >= 3
  }

  private static func openingFence(_ trimmed: Substring) -> (Character, Int)? {
    guard let first = trimmed.first, first == "`" || first == "~" else { return nil }
    let count = trimmed.prefix(while: { $0 == first }).count
    guard count >= 3 else { return nil }
    if first == "`", trimmed.dropFirst(count).contains("`") {
      return nil
    }
    return (first, count)
  }

  private static func isClosingFence(_ trimmed: Substring, char: Character, minLength: Int) -> Bool {
    let count = trimmed.prefix(while: { $0 == char }).count
    guard count >= minLength else { return false }
    return trimmed.dropFirst(count).allSatisfy { $0 == " " || $0 == "\t" }
  }

  private static func openingBlockMath(_ trimmed: Substring) -> String? {
    if trimmed.hasPrefix("$$") { return "$$" }
    if trimmed.hasPrefix(#"\["#) { return #"\]"# }
    return nil
  }

  private static func closesBlockMathOnSameLine(_ trimmed: Substring, closing: String) -> Bool {
    let afterOpen = trimmed.dropFirst(2)
    return afterOpen.contains(closing)
  }

  static func parseATXHeading(_ trimmed: Substring) -> (level: Int, title: String)? {
    let hashes = trimmed.prefix(while: { $0 == "#" }).count
    guard (1...6).contains(hashes) else { return nil }
    let rest = trimmed.dropFirst(hashes)
    guard rest.isEmpty || rest.first == " " || rest.first == "\t" else { return nil }
    return (hashes, rest.trimmingCharacters(in: .whitespaces))
  }

  private static func isTableLine(_ trimmed: Substring) -> Bool {
    trimmed.first == "|" && trimmed.dropFirst().contains("|")
  }

  struct ListMarker {
    let marker: String
    let content: String
    let isOrdered: Bool
    let isTask: Bool
  }

  static func parseListMarker(_ trimmed: Substring) -> ListMarker? {
    if let first = trimmed.first, first == "-" || first == "*" || first == "+" {
      let after = trimmed.dropFirst()
      if after.first == " " || after.first == "\t" {
        let content = after.trimmingCharacters(in: .whitespaces)
        let isTask = content.hasPrefix("[ ] ") || content.hasPrefix("[x] ") || content.hasPrefix("[X] ")
        return ListMarker(marker: "•", content: content, isOrdered: false, isTask: isTask)
      }
    }
    let digits = trimmed.prefix(while: \.isNumber)
    if !digits.isEmpty && digits.count <= 9 {
      let afterDigits = trimmed.dropFirst(digits.count)
      if let punct = afterDigits.first, punct == "." || punct == ")" {
        let afterPunct = afterDigits.dropFirst()
        if afterPunct.first == " " || afterPunct.first == "\t" {
          return ListMarker(marker: "\(digits)\(punct)", content: afterPunct.trimmingCharacters(in: .whitespaces),
                            isOrdered: true, isTask: false)
        }
      }
    }
    return nil
  }

  private static func hasListContinuationIndent(_ line: Substring) -> Bool {
    line.hasPrefix("  ") || line.hasPrefix("\t")
  }

  private static func shouldContinueList(
    lines: [Substring],
    after blankIndex: Int,
    ordered: Bool
  ) -> Bool {
    var nextIndex = blankIndex + 1
    while nextIndex < lines.count {
      let line = lines[nextIndex]
      let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
      if trimmed.isEmpty {
        nextIndex += 1
        continue
      }
      if hasListContinuationIndent(line) {
        return true
      }
      if ordered, parseListMarker(trimmed)?.isOrdered == true {
        return true
      }
      return false
    }
    return false
  }
}
