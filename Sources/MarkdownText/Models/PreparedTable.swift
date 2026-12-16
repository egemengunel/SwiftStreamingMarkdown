//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// A snapshot crosses the SwiftUI boundary as one reference. Comparing nested arrays
// of attributed cells in every grid closure dominated main-thread time on long tables.
final class PreparedTable: Equatable {
  enum Cell {
    case text(string: AttributedString)
    case containsAttachment(string: NSAttributedString)
  }

  final class Row {
    let source: [NSAttributedString]
    let cells: [Cell]

    init(_ source: [NSAttributedString]) {
      self.source = source
      self.cells = source.map { value in
        if value.containsAttachments(in: NSRange(location: 0, length: value.length)) {
          return .containsAttachment(string: value)
        }
        return .text(string: AttributedString(value))
      }
    }
  }

  let headers: [NSAttributedString]
  let headings: [AttributedString]
  let rows: [Row]
  let rawMarkdown: String
  let streamingConfig: MarkdownRenderConfig?

  init(prefix: ArraySlice<Row>, suffix: PreparedTable, source: String, config: MarkdownRenderConfig) {
    headers = suffix.headers
    headings = suffix.headings
    rows = Array(prefix) + suffix.rows
    rawMarkdown = source
    streamingConfig = config
  }

  init(headers: [NSAttributedString], rows: [[NSAttributedString]], rawMarkdown: String, previous: PreparedTable? = nil) {
    self.streamingConfig = nil
    self.headers = headers
    self.rawMarkdown = rawMarkdown
    if let previous, previous.headers == headers {
      headings = previous.headings
    } else {
      headings = headers.map { AttributedString($0) }
    }
    self.rows = rows.enumerated().map { index, source in
      if let previous, previous.rows.indices.contains(index), previous.rows[index].source == source {
        return previous.rows[index]
      }
      return Row(source)
    }
  }

  static func == (lhs: PreparedTable, rhs: PreparedTable) -> Bool {
    lhs === rhs
  }
}
