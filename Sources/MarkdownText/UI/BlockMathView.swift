//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI
import iosMath

#if canImport(UIKit)

struct BlockMathView: UIViewRepresentable {
  let latex: String
  let color: Color
  let pointSize: CGFloat

  init(latex: String, color: Color = Color.Theme.Foreground.Primary.Primary750, pointSize: CGFloat = Typography.base.mdFont.pointSize) {
    self.latex = latex
    self.color = color
    self.pointSize = pointSize
  }

  final class Coordinator {
    var size: CGSize?
  }

  func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  func makeUIView(context: Context) -> MTMathUILabel {
    let label = MTMathUILabel()
    label.displayErrorInline = false
    label.setContentHuggingPriority(.defaultHigh, for: .vertical)
    return label
  }

  func updateUIView(_ label: MTMathUILabel, context: Context) {
    label.textColor = UIColor(color)
    if label.fontSize != pointSize {
      label.fontSize = pointSize
      context.coordinator.size = nil
    }
    if label.latex != latex {
      label.latex = latex
      context.coordinator.size = nil
    }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTMathUILabel, context: Context) -> CGSize? {
    if let size = context.coordinator.size { return size }
    let measured = uiView.sizeThatFits(.zero)
    // A spare point prevents clipping short equations.
    let size = CGSize(width: ceil(measured.width), height: ceil(measured.height) + 1)
    context.coordinator.size = size
    return size
  }
}

#elseif canImport(AppKit)

struct BlockMathView: NSViewRepresentable {
  let latex: String
  let color: Color
  let pointSize: CGFloat

  init(latex: String, color: Color = Color.Theme.Foreground.Primary.Primary750, pointSize: CGFloat = Typography.base.mdFont.pointSize) {
    self.latex = latex
    self.color = color
    self.pointSize = pointSize
  }

  func makeNSView(context: Context) -> MTMathUILabel {
    let label = MTMathUILabel()
    label.latex = latex
    label.textColor = NSColor(color)
    label.displayErrorInline = false
    label.fontSize = pointSize
    label.setContentHuggingPriority(.defaultHigh, for: .vertical)
    return label
  }

  func updateNSView(_ nsView: MTMathUILabel, context: Context) {
    nsView.textColor = NSColor(color)
    nsView.latex = latex
  }

  func sizeThatFits(_ proposal: ProposedViewSize, nsView: MTMathUILabel, context: Context) -> CGSize? {
    let size = nsView.intrinsicContentSize
    return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up) + 1)
  }
}

#endif
