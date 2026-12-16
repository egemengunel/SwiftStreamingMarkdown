//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

@testable import SwiftStreamingMarkdown
import XCTest

final class HybridMarkdownTests: XCTestCase {
  func testCodeClosesBeforeResponseFinishes() async {
    let parser = HybridMarkdownParser.shared
    let start = "# Title\n\n~~~swift\nlet x = 1\n"
    let partial = await parser.parseStream(start, isStreaming: true, previous: .init(), config: .default)
    XCTAssertEqual(partial.blocks.count, 1)
    XCTAssertNotNil(partial.tail)

    let text = start + "~~~\n\nNext"
    let closed = await parser.parseStream(text, isStreaming: true, previous: partial, config: .default)
    XCTAssertEqual(closed.blocks.count, 2)
    XCTAssertEqual(closed.tail?.plainText, "Next")
    let final = await parser.parseStream(text, isStreaming: false, previous: closed, config: .default)
    XCTAssertEqual(final.blocks.count, 3)
    XCTAssertNil(final.tail)
    XCTAssertEqual(Array(final.blocks.prefix(2)), closed.blocks)
  }

  func testReplacingPrefixDiscardsOldBlocks() async {
    let parser = HybridMarkdownParser.shared
    let initial = await parser.parseStream("# Old\n\nBody\n\nMore", isStreaming: true, previous: .init(), config: .default)
    let next = await parser.parseStream("New", isStreaming: false, previous: initial, config: .default)
    XCTAssertEqual(next.blocks, [.paragraph(AttributedString("New"))])
  }

  #if canImport(UIKit)
  @MainActor
  func testParagraphReuseAndWidthInvalidation() {
    let cache = ParagraphViewCache.shared
    cache.clearCache()
    defer { cache.clearCache() }
    let text = NSMutableAttributedString(string: String(repeating: "Long paragraph ", count: 20))
    let view = cache.createOrReuseView(contents: text, lineSpacing: 5)
    view.setParagraphContents(text, lineSpacing: 5, animatedByWord: false)
    let narrow = view.measuredSize(for: 100)
    XCTAssertGreaterThan(narrow.height, view.measuredSize(for: 300).height)
    XCTAssertFalse(view === cache.createOrReuseView(contents: text, lineSpacing: 5))
    cache.recycle(view)
    let reused = cache.createOrReuseView(contents: text, lineSpacing: 5)
    XCTAssertTrue(reused === view)
    XCTAssertEqual(narrow, reused.measuredSize(for: 100))
    reused.setParagraphContents(NSMutableAttributedString(string: "Short"), lineSpacing: 5, animatedByWord: false)
    XCTAssertLessThan(reused.measuredSize(for: 100).height, narrow.height)
  }
  #endif
}
