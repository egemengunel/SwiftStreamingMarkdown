//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import iosMath

public enum MarkdownMathNormalizer {
  public static func normalized(_ text: String) -> String {
    text.normalizingMath()
  }
}

// MARK: - String Extension
private extension String {
  // The renderer only reads \( \) inline math.
  func normalizingMath() -> String {
    let fixedBlocks = splitOutsideCode(by: "```") { prose in
      prose.fixingMath(String.dollarBlockMath).fixingMath(String.bracketBlockMath)
    }
    guard fixedBlocks.contains("$") || fixedBlocks.contains(#"\("#) else { return fixedBlocks }
    return fixedBlocks.splitOutsideCode(by: "```") { block in
      block.splitOutsideCode(by: "`") { span in
        guard let dollarMath = String.dollarMath else { return span }
        return dollarMath.stringByReplacingMatches(
          in: span,
          range: NSRange(span.startIndex..., in: span),
          withTemplate: #"\\($1\\)"#
        )
        .fixingMath(String.inlineMath)
      }
    }
  }

  private func splitOutsideCode(by fence: String, transform: (String) -> String) -> String {
    components(separatedBy: fence).enumerated().map { index, part in
      index.isMultiple(of: 2) ? transform(part) : part
    }
    .joined(separator: fence)
  }

  // A failed parse would draw nothing.
  private func fixingMath(_ pattern: NSRegularExpression?) -> String {
    guard let pattern else { return self }
    let text = self as NSString
    let result = NSMutableString(string: text)
    for match in pattern.matches(in: self, range: NSRange(location: 0, length: text.length)).reversed() {
      let latex = text.substring(with: match.range(at: 1))
      let fixed = latex.rewritingUnsupportedLatex()
      if MTMathListBuilder.build(from: fixed) != nil {
        result.replaceCharacters(in: match.range(at: 1), with: fixed)
      } else if pattern === String.inlineMath {
        result.replaceCharacters(in: match.range, with: "`\(latex)`")
      } else {
        result.replaceCharacters(in: match.range, with: "```\n\(latex.trimmingCharacters(in: .whitespacesAndNewlines))\n```")
      }
    }
    return result as String
  }

  // Swaps in commands iosMath knows.
  private func rewritingUnsupportedLatex() -> String {
    String.latexRewrites.reduce(self) { latex, rewrite in
      latex.replacingOccurrences(of: rewrite.pattern, with: rewrite.template, options: .regularExpression)
    }
  }

  static let dollarMath = try? NSRegularExpression(pattern: #"(?<![\\$])\$(?=\S)([^$\n]+?)(?<=\S)\$(?![\d$])"#)
  static let dollarBlockMath = try? NSRegularExpression(pattern: #"^[ \t]*\$\$(.+?)[ \t]*\$\$[ \t]*$"#, options: [.anchorsMatchLines, .dotMatchesLineSeparators])
  static let bracketBlockMath = try? NSRegularExpression(pattern: #"^[ \t]*\\\[(.+?)[ \t]*\\\][ \t]*$"#, options: [.anchorsMatchLines, .dotMatchesLineSeparators])
  static let inlineMath = try? NSRegularExpression(pattern: #"\\\((.+?)\\\)"#, options: .dotMatchesLineSeparators)

  // Includes the renderer's own rewrites.
  static let latexRewrites: [(pattern: String, template: String)] = [
    (#"\\begin\{array\}\{[^}]*\}"#, #"\\begin{matrix}"#),
    (#"\\end\{array\}"#, #"\\end{matrix}"#),
    (#"\\(hline|hdashline)(?![a-zA-Z])"#, ""),
    (#"\\operatorname\*?"#, #"\\mathrm"#),
    (#"\\(boldsymbol|bm)(?![a-zA-Z])"#, #"\\mathbf"#),
    (#"\\[dt]frac(?![a-zA-Z])"#, #"\\frac"#),
    (#"\\boxed(?![a-zA-Z])"#, ""),
    (#"\\overrightarrow(?![a-zA-Z])"#, #"\\vec"#),
    (#"\\implies(?![a-zA-Z])"#, #"\\Rightarrow"#),
    (#"\\rightleftharpoons(?![a-zA-Z])"#, #"\\Leftrightarrow"#),
    (#"\\dots(?![a-zA-Z])"#, #"\\ldots"#),
    (#"\\(big|Big|bigg|Bigg)[lr]?(?![a-zA-Z])"#, ""),
    ("'", #"^\\prime"#)
  ]
}
