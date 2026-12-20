//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import CollectionHStack
import Defaults
import SwiftUI

struct PosterHStack<
    Data: Collection
>: View where Data.Element: Poster, Data.Index == Int {

    @AdaptiveLayout
    private var viewLayout

    let elements: Data
    let displayType: PosterDisplayType
    let size: PosterDisplayType.Size
    let action: (Data.Element, Namespace.ID) -> Void

    private var layout: CollectionHStackLayout {
        #if os(tvOS)
        .grid(
            columns: displayType == .landscape ? 5 : 7,
            rows: 1,
            columnTrailingInset: 0
        )
        #else
        .minimumWidth(
            columnWidth: viewLayout.posterMinimumWidth(for: displayType, size: size),
            rows: 1,
            columnFraction: 0.5
        )
        #endif
    }

    #if os(tvOS)
    @Default(.Customization.useDefaultRowScrolling)
    private var useDefaultRowScrolling

    private var columns: Int {
        displayType == .landscape ? 5 : 7
    }

    /// A plain SwiftUI row, so focus and scrolling behave like the rest of tvOS.
    @ContentBuilder
    private var defaultScrollBody: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: viewLayout.itemSpacing) {
                ForEach(Array(elements), id: \.id) { item in
                    PosterButton(
                        item: item,
                        displayType: displayType,
                        size: size
                    ) { namespace in
                        action(item, namespace)
                    }
                    .containerRelativeFrame(
                        .horizontal,
                        count: columns,
                        span: 1,
                        spacing: viewLayout.itemSpacing
                    )
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .contentMargins(.horizontal, viewLayout.edgePadding, for: .scrollContent)
        .withViewContext(.isThumb)
    }
    #endif

    @ContentBuilder
    var body: some View {
        #if os(tvOS)
        if useDefaultRowScrolling {
            defaultScrollBody
        } else {
            collectionBody
        }
        #else
        collectionBody
        #endif
    }

    @ContentBuilder
    private var collectionBody: some View {
        CollectionHStack(
            uniqueElements: elements,
            layout: layout
        ) { item in
            PosterButton(
                item: item,
                displayType: displayType,
                size: size
            ) { namespace in
                action(item, namespace)
            }
        }
        .clipsToBounds(false)
        .insets(horizontal: viewLayout.edgePadding)
        .itemSpacing(viewLayout.itemSpacing)
        .scrollBehavior(.continuousLeadingEdge)
        .contentInsetAdjustmentBehavior(.never)
        .withViewContext(.isThumb)
    }
}
