//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

class ParagraphViewCache {
  @WithLock
  private var cachedViews: [MDParagraphView] = []
  private let maxCacheSize = 16

  private init() {}

  static let shared: ParagraphViewCache = .init()

  #if canImport(UIKit)
  // Only dismantled views are eligible. SwiftUI may temporarily detach a live
  // paragraph while scrolling, so a missing superview alone isn't ownership.
  @MainActor
  func createOrReuseView(contents: NSMutableAttributedString, lineSpacing: CGFloat?) -> ParagraphUIView {
    let cached = $cachedViews.mutate { views -> ParagraphUIView? in
      let match = views.lastIndex {
        $0.paragraphContents === contents && $0.lineSpacing == lineSpacing && $0.superview == nil && $0.window == nil
      }
      guard let index = match ?? views.firstIndex(where: { $0.superview == nil && $0.window == nil }) else {
        return nil
      }
      return views.remove(at: index)
    }
    return cached ?? ParagraphUIView()
  }

  @MainActor
  func recycle(_ view: ParagraphUIView) {
    view.prepareForReuse()
    $cachedViews.mutate { views in
      if views.count >= maxCacheSize { views.removeFirst() }
      views.append(view)
    }
  }
  #endif

  func clearCache() {
    $cachedViews.mutate { $0.removeAll() }
  }
}
