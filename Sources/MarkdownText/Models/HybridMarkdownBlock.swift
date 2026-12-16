//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

public enum HybridMarkdownBlock: Equatable, Sendable {
  public struct ListItem: Identifiable, Equatable, Sendable {
    public let id: Int
    let marker: String
    let text: AttributedString
  }

  case paragraph(AttributedString)
  case heading(level: Int, text: AttributedString)
  case list(items: [ListItem])
  case blockQuote(AttributedString)
  case thematicBreak
  case math(String)
  case document(RenderableDocument)
}
