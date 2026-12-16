//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Markdown

/// Parse a given text into a markdown tree, represented by `Document`
public protocol MarkdownParser {

  /// Perform the parsing
  /// - Parameter text: The incoming text
  /// - Parameter option: The option for parsing
  /// - Returns: The parse result
  func parse(text: String, option: MarkdownParseOption) async -> MarkdownParseResult
}

extension MarkdownParser {

  /// Convenience overload that parses `text` with all options disabled and
  /// returns only the parsed `Document`.
  /// - Parameter text: The incoming text
  /// - Returns: The parsed markdown `Document` tree
  public func parse(text: String) async -> Document {
    return await parse(text: text, option: .init(speculativeRewrite: false)).document
  }

  /// Convenience overload that parses `text` and produces a fully laid-out
  /// `RenderableDocument` ready to hand to `DocumentView`.
  /// - Parameters:
  ///   - text: The incoming text.
  ///   - config: Render configuration applied when building the renderable.
  /// - Returns: A `RenderableDocument` built from the parsed `Document`.
  public func parse(text: String, config: MarkdownRenderConfig) async -> RenderableDocument {
    let document = await parse(
      text: text,
      option: .init(speculativeRewrite: false, imageSupport: config.imageConfig.enabled)
    ).document
    return await RenderableDocument(document: document, config: config)
  }

  /// Reparse the unfinished row and any new rows of a standalone pipe table.
  public func parse(text: String, config: MarkdownRenderConfig, previous: RenderableDocument?) async -> RenderableDocument {
    guard text.first == "|" else { return await parse(text: text, config: config) }
    let snapshot = previous?.standaloneTable
    let options = MarkdownParseOption(speculativeRewrite: false, imageSupport: config.imageConfig.enabled)
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let count = lines.last?.isEmpty == true ? lines.count - 1 : lines.count
    // Multiline preprocessing can change earlier rows. Keep the full parser for
    // math, custom parsers and anything beyond a single pipe-delimited table.
    let standalone = self is MarkdownParserImpl && count >= 2 &&
      lines.prefix(count).allSatisfy { $0.first == "|" } &&
      !text.contains("$") && !text.contains(#"\("#) && !text.contains(#"\["#)

    if standalone, let snapshot, snapshot.streamingConfig == config,
       text.utf8.starts(with: snapshot.rawMarkdown.utf8) {
      // A partial final line can still gain delimiters, formatting or more cells.
      let completed = snapshot.rawMarkdown.hasSuffix("\n") ? snapshot.rows.count : snapshot.rows.count - 1
      if completed > 0, completed + 2 < count {
        let header = text[..<lines[2].startIndex]
        let tail = text[lines[completed + 2].startIndex...]
        let suffix = await parse(text: String(header + tail), config: config)
        if let table = suffix.standaloneTable, table.headers.count == snapshot.headers.count,
           table.rows.count == count - completed - 2 {
          let prepared = PreparedTable(prefix: snapshot.rows.prefix(completed), suffix: table, source: text, config: config)
          return RenderableDocument(renderables: [.table(id: suffix.renderables[0].id, table: prepared)])
        }
      }
    }

    let document = await parse(text: text, option: options).document
    guard document.childCount == 1, let table = document.child(at: 0) as? Markdown.Table else {
      return await RenderableDocument(document: document, config: config)
    }
    let block = table.convert(attributeContainer: NSAttributeContainer(), config: config, previous: snapshot)
    guard standalone, case .table(let id, let table) = block, table.rows.count == count - 2 else {
      return RenderableDocument(renderables: [block])
    }
    let prepared = PreparedTable(prefix: [], suffix: table, source: text, config: config)
    return RenderableDocument(renderables: [.table(id: id, table: prepared)])
  }
}

private extension RenderableDocument {
  var standaloneTable: PreparedTable? {
    guard renderables.count == 1, case .table(_, let table) = renderables[0] else { return nil }
    return table
  }
}
