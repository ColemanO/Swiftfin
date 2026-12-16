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

    @TabItemSelected
    private var tabItemSelected

    private let columns = Array(repeating: GridItem(.fixed(200), spacing: 40), count: 6)
    let viewModel: PagingLibraryViewModel<ItemLibrary>
    let showsFilters: Bool

    /// Changes when another row is shown
    private var rowID: ObjectIdentifier {
        ObjectIdentifier(viewModel)
    }

    private var posterGrid: some View {
        let elements = viewModel.displayedElements
        let pagingTriggerID = elements.isEmpty ? nil : elements[max(0, elements.count - 13)].id

        return LazyVGrid(columns: columns, spacing: 66) {
            ForEach(elements) { element in
                LibraryPoster(item: element, size: Self.posterSize)
                    .onAppear {
                        guard element.id == pagingTriggerID else { return }
                        viewModel.getNextPage()
                    }
            }
        }
    }

    /// Gray posters where the real ones will be
    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, spacing: 66) {
            ForEach(0 ..< 18, id: \.self) { _ in
                // The corner tvOS gives the real posters
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.complexSecondary)
                    .frame(width: Self.posterSize.width, height: Self.posterSize.height)
            }
        }
        .accessibilityHidden(true)
    }

    @ContentBuilder
    private var content: some View {
        switch viewModel.state {
        case .initial, .refreshing:
            skeletonGrid
        case .content:
            if viewModel.displayedElements.isEmpty {
                ContentUnavailableView(L10n.noItems.localizedCapitalized, systemImage: "rectangle.on.rectangle.slash")
                    .containerRelativeFrame(.vertical)
            } else {
                posterGrid
            }
        case .error:
            viewModel.error.map(ErrorView.init)
                .containerRelativeFrame(.vertical)
        }
    }

    var body: some View {
        // One scroll view for every row: the system's menu indicator follows it
        ScrollViewReader { proxy in
            ScrollView {
                content
                    .id(rowID)
                    .frame(width: 1400)
                    .padding(.top, 40)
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
            .onChange(of: rowID, initial: true) {
                proxy.scrollTo(Self.topID, anchor: .top)

                // A row visited before keeps what it loaded
                switch viewModel.state {
                case .initial, .error:
                    viewModel.refresh()
                case .content, .refreshing:
                    break
                }
            }
        }
        .frame(width: 1400)
        .errorAlert(viewModel.events)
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
