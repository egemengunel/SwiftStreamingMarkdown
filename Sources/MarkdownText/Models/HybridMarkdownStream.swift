//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

public struct HybridMarkdownStream: Sendable {
  public init() {}

  var prefix: Substring = ""
  public internal(set) var blocks: [HybridMarkdownBlock] = []
  public internal(set) var tail: RenderableDocument?
}
