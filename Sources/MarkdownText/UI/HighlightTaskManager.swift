//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import HighlightSwift
import SwiftUI

actor HighlightTaskManager {
  struct Request: Hashable {
    let code: String
    let theme: CodeBlockConfig.Theme
    let scheme: ColorScheme
  }

  static let shared = HighlightTaskManager()

  // Each Highlight owns a JSContext. Share it across blocks and keep a small
  // recent history so scrolling a finished block offscreen doesn't reimport HTML.
  private let highlighter = Highlight()
  private var recent: [(Request, AttributedString)] = []

  func highlighted(_ request: Request) async -> AttributedString? {
    if let cached = recent.first(where: { $0.0 == request }) {
      return cached.1
    }
    guard !Task.isCancelled else { return nil }
    let colors = request.theme.highlightColors(for: request.scheme)
    guard let result = try? await highlighter.attributedText(request.code, colors: colors),
          !Task.isCancelled else { return nil }
    if recent.count == 8 { recent.removeFirst() }
    recent.append((request, result))
    return result
  }
}
