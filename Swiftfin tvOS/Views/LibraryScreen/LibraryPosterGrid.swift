//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import IdentifiedCollections
import SwiftUI

/// Six untitled posters per row, sized to match the Apple TV app.
struct LibraryPosterGrid: View {

    private static let posterSize = CGSize(width: 200, height: 300)
    private static let topID = "libraryPosterGrid-top"

    @State
    private var viewModel: PagingLibraryViewModel<ItemLibrary>

    @TabItemSelected
    private var tabItemSelected

    private let columns = Array(repeating: GridItem(.fixed(200), spacing: 40), count: 6)
    private let showsFilters: Bool

    init(library: ItemLibrary, showsFilters: Bool) {
        self._viewModel = State(initialValue: PagingLibraryViewModel(library: library))
        self.showsFilters = showsFilters
    }

    private var gridView: some View {
        let elements = viewModel.displayedElements
        let pagingTriggerID = elements.isEmpty ? nil : elements[max(0, elements.count - 13)].id

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns, spacing: 66) {
                    ForEach(elements) { element in
                        LibraryPoster(item: element, size: Self.posterSize)
                            .onAppear {
                                guard element.id == pagingTriggerID else { return }
                                viewModel.getNextPage()
                            }
                    }
                }
                .padding(.top, 160)
                .padding(.bottom, 60)
                .id(Self.topID)
            }
            .scrollClipDisabled()
            .scrollIndicators(.hidden)
            .onReceive(tabItemSelected) { event in
                if event.isRepeat, event.isRoot {
                    withAnimation {
                        proxy.scrollTo(Self.topID, anchor: .top)
                    }
                }
            }
        }
    }

    var body: some View {
        ZStack {
            switch viewModel.state {
            case .initial, .refreshing:
                ProgressView()
            case .content:
                if viewModel.displayedElements.isEmpty {
                    ContentUnavailableView(L10n.noItems.localizedCapitalized, systemImage: "rectangle.on.rectangle.slash")
                } else {
                    gridView
                }
            case .error:
                viewModel.error.map(ErrorView.init)
            }
        }
        .frame(width: 1400)
        .frame(maxHeight: .infinity)
        .errorAlert(viewModel.events)
        .onFirstAppear {
            viewModel.refresh()
        }
    }
}

private struct LibraryPoster: View {

    @Namespace
    private var namespace

    @Router
    private var router

    @SharedPoster
    var item: ItemEntry

    let size: CGSize

    init(item: ItemEntry, size: CGSize) {
        self.item = item
        self.size = size
    }

    private var poster: some View {
        PosterImage(item: item, type: .portrait)
            .frame(width: size.width, height: size.height)
    }

    var body: some View {
        Button {
            item.libraryDidSelectElement(router: router, in: namespace)
        } label: {
            poster
                .overlay {
                    item.posterOverlay(for: .portrait)
                        .posterStyle(.portrait)
                }
                .matchedTransitionSource(id: "item", in: namespace)
                .hoverEffect(.highlight)
        }
        .environment(\.posterDisplayType, .portrait)
        .buttonStyle(.borderless)
        .buttonBorderShape(.roundedRectangle)
        .posterAccessibility(for: item)
        .posterContextMenu(for: item) {
            poster
        }
    }
}
