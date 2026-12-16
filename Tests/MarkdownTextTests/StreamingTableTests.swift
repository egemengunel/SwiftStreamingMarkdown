//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

@testable import SwiftStreamingMarkdown
import XCTest

final class StreamingTableTests: XCTestCase {
  func testGrowingTableReusesUnchangedRows() async throws {
    let parser = MarkdownParserImpl()
    let header = "| Item | Value |\n| --- | --- |\n"
    let source = header + (1...100).map { "| Row \($0) | \($0) |" }.joined(separator: "\n")
    let initial = await parser.parse(text: source, config: .default)
    let next = await parser.parse(text: source + "\n| Row 101 | A", config: .default, previous: initial)
    let finished = await parser.parse(text: source + "\n| Row 101 | ABC |", config: .default, previous: next)
    let first = try table(in: initial)
    let second = try table(in: next)
    let third = try table(in: finished)
    XCTAssertEqual(first.rows.count, 100)
    XCTAssertEqual(second.rows.count, 101)
    XCTAssertEqual(third.rows.count, 101)
    for (old, new) in zip(first.rows, third.rows) {
      XCTAssertTrue(old === new)
    }
    XCTAssertFalse(second.rows.last === third.rows.last)
    XCTAssertTrue(finished.plainText.hasSuffix("Row 101\tABC"))
  }

  func testChangedFormattingInvalidatesRowEvenWhenTextMatches() async throws {
    let parser = MarkdownParserImpl()
    let header = "| Item | Value |\n| --- | --- |\n"
    let initial = await parser.parse(text: header + "| Test | A |", config: .default)
    let next = await parser.parse(text: header + "| Test | **A** |", config: .default, previous: initial)
    let first = try table(in: initial)
    let second = try table(in: next)
    XCTAssertEqual(initial.plainText, next.plainText)
    XCTAssertFalse(first.rows.first === second.rows.first)
  }

  func testAppendMatchesFullParseAcrossRowBoundaries() async throws {
    let parser = MarkdownParserImpl()
    var source = "| Item | Value |\n| --- | --- |\n| A | One |\n| B | Tw"
    var previous = await parser.parse(text: source, config: .default, previous: nil)
    let original = try table(in: previous)
    for chunk in ["o |\n", "| C | **Thr", "ee** |\n| D | a\\|b |\n| E | 5 |"] {
      source += chunk
      let next = await parser.parse(text: source, config: .default, previous: previous)
      let full = await parser.parse(text: source, config: .default)
      XCTAssertEqual(next.plainText, full.plainText)
      let snapshot = try table(in: next)
      XCTAssertTrue(original.rows.first === snapshot.rows.first)
      XCTAssertEqual(snapshot.rawMarkdown, source)
      previous = next
    }
    let mixed = source + "\n\nNext paragraph"
    let next = await parser.parse(text: mixed, config: .default, previous: previous)
    let full = await parser.parse(text: mixed, config: .default)
    XCTAssertEqual(next.plainText, full.plainText)
  }

  func testEarlierEditAndMathFallBackToFullContent() async throws {
    let parser = MarkdownParserImpl()
    let header = "| Item | Value |\n| --- | --- |\n"
    let initial = await parser.parse(text: header + "| A | 1 |\n| B | 2 |", config: .default, previous: nil)
    for source in [header + "| A | 3 |\n| B | 2 |", header + "| A | 1 |\n| B | 2 |\n| C | \\(x\\) |"] {
      let next = await parser.parse(text: source, config: .default, previous: initial)
      let full = await parser.parse(text: source, config: .default)
      XCTAssertEqual(next.plainText, full.plainText)
    }
  }

  private func table(in document: RenderableDocument) throws -> PreparedTable {
    try XCTUnwrap(document.renderables.first.flatMap { block -> PreparedTable? in
      guard case .table(_, let table) = block else { return nil }
      return table
    })
  }
}
