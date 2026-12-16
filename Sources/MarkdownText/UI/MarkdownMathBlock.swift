//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI

#if canImport(UIKit)
/// A standalone display equation scaled with the user's body text size.
public struct MarkdownMathBlock: View {
  private let latex: String
  private let color: Color

  @ScaledMetric(relativeTo: .body) private var pointSize = UIFont.preferredFont(
    forTextStyle: .body,
    compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
  ).pointSize

  public init(latex: String, color: Color) {
    self.latex = latex
    self.color = color
  }

  public var body: some View {
    BlockMathView(latex: latex, color: color, pointSize: pointSize)
  }
}
#endif
