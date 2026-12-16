//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

#if canImport(UIKit)
public struct HybridMarkdownBlockView: View {
  let block: HybridMarkdownBlock
  let config: MarkdownRenderConfig
  let bodyFont: Font
  let titleFont: Font
  let subtitleFont: Font
  let subheadingFont: Font
  let primary: Color
  let secondary: Color
  let quoteRule: Color

  public init(
    block: HybridMarkdownBlock, config: MarkdownRenderConfig,
    bodyFont: Font, titleFont: Font, subtitleFont: Font, subheadingFont: Font,
    primary: Color, secondary: Color, quoteRule: Color
  ) {
    self.block = block
    self.config = config
    self.bodyFont = bodyFont
    self.titleFont = titleFont
    self.subtitleFont = subtitleFont
    self.subheadingFont = subheadingFont
    self.primary = primary
    self.secondary = secondary
    self.quoteRule = quoteRule
  }

  public var body: some View {
    switch block {
    case .paragraph(let text):
      Text(text)
        .font(bodyFont)
        .foregroundStyle(primary)
        .lineSpacing(5)
        .textSelection(.enabled)

    case .heading(let level, let text):
      Text(text)
        .font(headingFont(for: level))
        .foregroundStyle(primary)
        .accessibilityAddTraits(.isHeader)
        .textSelection(.enabled)

    case .list(let items):
      VStack(alignment: .leading, spacing: 6) {
        ForEach(items) { item in
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(item.marker)
              .font(bodyFont)
              .foregroundStyle(secondary)
            Text(item.text)
              .font(bodyFont)
              .foregroundStyle(primary)
              .lineSpacing(5)
              .frame(maxWidth: .infinity, alignment: .leading)
              .textSelection(.enabled)
          }
        }
      }

    case .blockQuote(let text):
      HStack(alignment: .top, spacing: 12) {
        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
          .fill(quoteRule)
          .frame(width: 3)
        Text(text)
          .font(bodyFont)
          .foregroundStyle(secondary)
          .lineSpacing(5)
          .frame(maxWidth: .infinity, alignment: .leading)
          .textSelection(.enabled)
      }
      .fixedSize(horizontal: false, vertical: true)

    case .thematicBreak:
      Divider()

    case .math(let latex):
      ScrollView(.horizontal) {
        MarkdownMathBlock(latex: latex, color: primary)
      }
      .scrollIndicators(.hidden)

    case .document(let document):
      DocumentView(renderableDocument: document, config: config)
    }
  }

  private func headingFont(for level: Int) -> Font {
    switch level {
    case 1: titleFont
    case 2: subtitleFont
    default: subheadingFont
    }
  }
}
#endif
