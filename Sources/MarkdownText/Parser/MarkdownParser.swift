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
    await parse(text: text, config: config, previous: nil)
  }

  /// Reuse prepared cells when extending a standalone streaming table.
  public func parse(text: String, config: MarkdownRenderConfig, previous: RenderableDocument?) async -> RenderableDocument {
    let document = await parse(
      text: text,
      option: .init(speculativeRewrite: false, imageSupport: config.imageConfig.enabled)
    ).document
    if let previous, previous.renderables.count == 1, case .table(_, let snapshot) = previous.renderables[0],
       document.childCount == 1, let table = document.child(at: 0) as? Markdown.Table {
      let block = table.convert(attributeContainer: NSAttributeContainer(), config: config, previous: snapshot)
      return RenderableDocument(renderables: [block])
    }
    return await RenderableDocument(document: document, config: config)
  }
}
