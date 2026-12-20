//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import JellyfinAPI
import SwiftUI

struct CinematicItemSelector<Item: Poster, TopContent: View>: View {

    @Environment(\.frameForParentView)
    private var frameForParentView

    @Environment(\.posterConfiguration)
    private var posterConfiguration

    @FocusState
    private var isSectionFocused

    @FocusedValue(\.focusedPoster)
    private var focusedPoster

    @State
    private var selectedPoster: AnyPoster?

    private let action: (Item) -> Void
    private let items: [Item]
    private let topContent: (Item) -> TopContent

    init(
        items: [Item],
        action: @escaping (Item) -> Void,
        @ContentBuilder topContent: @escaping (Item) -> TopContent
    ) {
        self.items = items
        self.action = action
        self.topContent = topContent
    }

    // The cards sit lower, and the backdrop fade follows them, when there is no label underneath.
    private var showsLabels: Bool {
        posterConfiguration.isTitlePresented
    }

    private var labelShift: CGFloat {
        showsLabels ? 0 : 0.02
    }

    private var parentFrame: CGRect {
        frameForParentView[.scrollView, default: .zero].frame
    }

    private var resolvedSelectedPoster: AnyPoster? {
        selectedPoster ?? items.first.map { AnyPoster($0) }
    }

    private var selectedItem: Item? {
        resolvedSelectedPoster?._poster as? Item
    }

    private func updateSelectedPoster() {
        guard isSectionFocused, let focusedPoster else { return }

        selectedPoster = focusedPoster
    }

    @ContentBuilder
    var body: some View {
        CinematicContentGroupContainer(reservedHeight: showsLabels ? 106 : 130) {
            // Extra room so the focused (enlarged) card never covers the logo.
            VStack(alignment: .leading, spacing: 48) {
                if let selectedItem {
                    topContent(selectedItem)
                        .id(selectedItem.hashValue)
                        .transition(.opacity)
                }

                // TODO: fix intrinsic content sizing without frame
                PosterHStack(
                    elements: items,
                    displayType: .landscape,
                    size: .custom(width: 400)
                ) { item, _ in
                    action(item)
                }
                .withViewContext(.reportsFocusedPoster)
                .frame(height: showsLabels ? 254 : 205)
            }
        }
        .background(alignment: .top) {
            FadeContentTransitionView(
                item: resolvedSelectedPoster,
                debounce: 0.5
            ) { item in
                // Without a size limit the server sends the original, often 4K, backdrop.
                ImageView(
                    item?.imageSources(
                        for: .landscape,
                        environment: .init(maxWidth: 1920, quality: 80, viewContext: .isBackdrop)
                    ) ?? []
                )
                    .failure {
                        EmptyView()
                    }
                    .aspectRatio(contentMode: .fill)
            }
            .overlay {
                Color.black
                    .mask(gradient: .linear) {
                        (location: 0.43 + labelShift, opacity: 0)
                        (location: 0.52 + labelShift, opacity: 0.4)
                        (location: 0.76 + labelShift, opacity: 1)
                    }
            }
            .frame(height: parentFrame.height)
            .mask(gradient: .linear) {
                (location: 0.60 + labelShift, opacity: 1)
                (location: 0.70 + labelShift, opacity: 0.55)
                (location: 0.77 + labelShift, opacity: 0)
            }
        }
        .onChange(of: focusedPoster) {
            updateSelectedPoster()
        }
        .onChange(of: isSectionFocused) {
            updateSelectedPoster()
        }
        .focusSection()
        .focused($isSectionFocused)
    }
}

extension CinematicItemSelector where TopContent == EmptyView {

    init(
        items: [Item],
        action: @escaping (Item) -> Void = { _ in }
    ) {
        self.init(
            items: items,
            action: action
        ) { _ in
            EmptyView()
        }
    }
}
