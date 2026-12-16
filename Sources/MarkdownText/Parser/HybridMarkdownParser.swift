//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

// Serializes iosMath normalization and markdown parsing off the main actor.
public actor HybridMarkdownParser {
  public static let shared = HybridMarkdownParser()

  public func parseStream(
    _ text: String,
    isStreaming: Bool,
    previous: HybridMarkdownStream,
    config: MarkdownRenderConfig
  ) async -> HybridMarkdownStream {
    guard !Task.isCancelled else { return previous }
    let remaining = text.trimmingPrefix(previous.prefix)
    var result = remaining.startIndex == text.startIndex ? HybridMarkdownStream() : previous
    let end = isStreaming ? remaining.lastIndex(where: \.isNewline) ?? remaining.startIndex : remaining.endIndex
    let chunks = MarkdownBlockSplitter.split(remaining[..<end], isStreaming: isStreaming)
    for chunk in chunks {
      guard !Task.isCancelled else { return previous }
      let normalized = MarkdownMathNormalizer.normalized(String(chunk))
      if let block = await buildBlock(from: normalized, config: config) {
        result.blocks.append(block)
      }
    }
    var tail = remaining
    if let last = chunks.last {
      let rest = text[last.endIndex...]
      tail = rest.drop(while: { !$0.isNewline }).drop(while: \.isNewline)
    }
    result.prefix = isStreaming ? text[..<tail.startIndex] : ""
    result.tail = nil
    if !tail.isEmpty, !Task.isCancelled {
      let normalized = MarkdownMathNormalizer.normalized(String(tail))
      let document = await MarkdownParserImpl().parse(text: normalized, config: config, previous: previous.tail)
      if document != .empty {
        result.tail = document
      }
    }
    return result
  }

  public func parseBatch(
    _ texts: [String],
    config: MarkdownRenderConfig
  ) async -> [(String, [HybridMarkdownBlock])] {
    var results: [(String, [HybridMarkdownBlock])] = []
    results.reserveCapacity(texts.count)

    for text in texts {
      if Task.isCancelled { break }
      let normalized = MarkdownMathNormalizer.normalized(text)
      let chunks = MarkdownBlockSplitter.split(normalized[...])
      var blocks: [HybridMarkdownBlock] = []
      blocks.reserveCapacity(chunks.count)
      for chunk in chunks {
        if Task.isCancelled { return results }
        if let block = await buildBlock(from: String(chunk), config: config) {
          blocks.append(block)
        }
      }
      if !blocks.isEmpty {
        results.append((text, blocks))
      }
    }

    return results
  }

  private func buildBlock(
    from chunk: String,
    config: MarkdownRenderConfig
  ) async -> HybridMarkdownBlock? {
    if let latex = MarkdownBlockSplitter.displayMath(chunk[...]) {
      return .math(latex)
    }
    if let native = NativeMarkdownBlockParser.parse(chunk) {
      return native
    }
    let doc = await MarkdownParserImpl().parse(text: chunk, config: config)
    return doc == .empty ? nil : .document(doc)
  }
}
