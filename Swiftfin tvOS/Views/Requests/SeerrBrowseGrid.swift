//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// Six posters per row, like the Library.
struct SeerrBrowseGrid: View {

    private static let topID = "seerrBrowseGrid-top"

    let viewModel: RequestsViewModel
    let list: SeerrTitleListModel

    @Router
    private var router

    private let columns = Array(repeating: GridItem(.fixed(SeerrPosterCell.size.width), spacing: 40), count: 6)

    private var listID: ObjectIdentifier {
        ObjectIdentifier(list)
    }

    private var posterGrid: some View {
        let titles = list.titles
        // Any of the last cells: a page can add too few to push one fixed cell out of view
        let pagingTriggerIDs = Set(titles.suffix(13).map(\.id))

        return LazyVGrid(columns: columns, spacing: 66) {
            ForEach(titles) { title in
                SeerrPosterCell(title: title) {
                    router.route(to: .seerrTitle(title, viewModel: viewModel))
                }
                .onAppear {
                    guard pagingTriggerIDs.contains(title.id) else { return }
                    list.loadMore()
                }
            }
        }
    }

    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, spacing: 66) {
            ForEach(0 ..< 18, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.complexSecondary)
                    .frame(width: SeerrPosterCell.size.width, height: SeerrPosterCell.size.height)
            }
        }
        .accessibilityHidden(true)
    }

    @ContentBuilder
    private var content: some View {
        if list.isFirstLoad {
            skeletonGrid
        } else if list.titles.isNotEmpty {
            posterGrid
        } else if let error = list.error {
            ErrorView(error: error)
                .refreshable {
                    list.loadMore()
                }
                .containerRelativeFrame(.vertical)
        } else {
            ContentUnavailableView(L10n.noResults, systemImage: "rectangle.on.rectangle.slash")
                .containerRelativeFrame(.vertical)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                content
                    .id(listID)
                    .frame(width: 1400)
                    .padding(.top, 40)
                    .padding(.bottom, 60)
                    .id(Self.topID)
            }
            .scrollClipDisabled()
            .scrollIndicators(.hidden)
            .onChange(of: listID, initial: true) {
                proxy.scrollTo(Self.topID, anchor: .top)
                list.loadIfNeeded()
            }
        }
    }
}
