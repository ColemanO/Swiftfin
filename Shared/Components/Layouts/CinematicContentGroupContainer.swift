//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct CinematicContentGroupContainer<Content: View>: View {

    @Environment(\.frameForParentView)
    private var frameForParentView

    private let content: Content
    private let reservedHeight: CGFloat

    /// - Parameter reservedHeight: Height left under the container so the next group peeks in.
    init(reservedHeight: CGFloat = 75, @ContentBuilder content: () -> Content) {
        self.reservedHeight = reservedHeight
        self.content = content()
    }

    private var resolvedHeight: CGFloat {
        let parentHeight = frameForParentView[.scrollView, default: .zero].frame.height

        return max(parentHeight - reservedHeight, 0)
    }

    @ContentBuilder
    var body: some View {
        content
            .frame(minHeight: resolvedHeight, alignment: .bottomLeading)
            .frame(maxWidth: .infinity)
    }
}
