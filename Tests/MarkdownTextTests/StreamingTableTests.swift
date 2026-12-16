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

  private func table(in document: RenderableDocument) throws -> PreparedTable {
    try XCTUnwrap(document.renderables.first.flatMap { block -> PreparedTable? in
      guard case .table(_, let table) = block else { return nil }
      return table
    })
  }
}
