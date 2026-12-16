//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

@testable import SwiftStreamingMarkdown
import XCTest

final class MarkdownMathNormalizerTests: XCTestCase {
  func testNormalizesMathAndLeavesCodeAlone() {
    let source = "$x$ and `$x$`\n```\n$x$\n```"
    XCTAssertEqual(MarkdownMathNormalizer.normalized(source), "\\(x\\) and `$x$`\n```\n$x$\n```")
  }

  func testUnsupportedCommandsRemainVisible() {
    XCTAssertEqual(MarkdownMathNormalizer.normalized(#"$\dfrac{1}{2}$"#), #"\(\frac{1}{2}\)"#)
    XCTAssertEqual(MarkdownMathNormalizer.normalized(#"$\unsupportedcommand{x}$"#), #"`\unsupportedcommand{x}`"#)
  }
}
