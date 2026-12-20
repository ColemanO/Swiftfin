//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import FactoryKit
import SwiftUI

/// The Seerr rows on Home. Nothing is returned unless Seerr is connected and the setting is on.
@MainActor
enum SeerrHomeGroups {

    static var isAvailable: Bool {
        Container.shared.seerrService().client != nil
    }

    static func make() -> [any ContentGroup] {
        guard Defaults[.Customization.Home.showSeerr], isAvailable else { return [] }

        let viewModel = Container.shared.requestsViewModel()
        let hidesAvailable = Defaults[.Customization.Home.hideAvailableSeerr]

        func group(_ id: String, _ title: String, _ lists: [SeerrList]) -> any ContentGroup {
            SeerrContentGroup(
                id: id,
                displayTitle: title,
                viewModel: SeerrRowModel(viewModel: viewModel, lists: lists, hidesAvailable: hidesAvailable)
            )
        }

        var groups: [any ContentGroup] = []

        if Defaults[.Customization.Home.showSeerrTrending] {
            groups.append(group("seerr-trending", L10n.trending, [.trending]))
        }

        if Defaults[.Customization.Home.showSeerrPopularMovies] {
            groups.append(group("seerr-popular-movies", L10n.popularMovies, [.movies]))
        }

        if Defaults[.Customization.Home.showSeerrPopularShows] {
            groups.append(group("seerr-popular-shows", L10n.popularShows, [.shows]))
        }

        if Defaults[.Customization.Home.showSeerrUpcoming] {
            groups.append(group("seerr-upcoming", L10n.upcoming, [.upcomingMovies, .upcomingShows]))
        }

        return groups
    }
}

struct SeerrContentGroup: ContentGroup {

    let id: String
    let displayTitle: String
    let viewModel: SeerrRowModel

    var _shouldBeResolved: Bool {
        viewModel.titles.isNotEmpty
    }

    @ContentBuilder
    func body(with viewModel: SeerrRowModel) -> some View {
        SeerrHomeRow(displayTitle: displayTitle, model: viewModel)
    }
}

/// What one Seerr row on Home shows. It reads the app's shared Seerr lists, so a request
/// made anywhere updates every badge.
@MainActor
@Observable
final class SeerrRowModel: WithRefresh {

    private static let rowLength = 20

    let requestsViewModel: RequestsViewModel

    private let hidesAvailable: Bool
    private let lists: [SeerrList]

    init(viewModel: RequestsViewModel, lists: [SeerrList], hidesAvailable: Bool) {
        self.requestsViewModel = viewModel
        self.lists = lists
        self.hidesAvailable = hidesAvailable
    }

    private var isShown: (SeerrTitle) -> Bool {
        let hidesAvailable = hidesAvailable
        return { !(hidesAvailable && $0.state == .available) }
    }

    /// Titles from each list in turn, so a mixed row shows movies and shows side by side.
    var titles: [SeerrTitle] {
        let columns = lists.map { requestsViewModel.list($0).titles.filter(isShown) }
        var result: [SeerrTitle] = []
        var seen = Set<String>()
        var index = 0

        while result.count < Self.rowLength, columns.contains(where: { index < $0.count }) {
            for column in columns where index < column.count {
                let title = column[index]

                if seen.insert(title.id).inserted {
                    result.append(title)
                }
            }

            index += 1
        }

        return Array(result.prefix(Self.rowLength))
    }

    func refresh() {
        Task { await refresh() }
    }

    func refresh() async {
        requestsViewModel.sync()

        let isShown = isShown
        let target = Self.rowLength / max(lists.count, 1)

        await withTaskGroup(of: Void.self) { group in
            for list in lists {
                let model = requestsViewModel.list(list)

                group.addTask { @MainActor in
                    await model.load(atLeast: target, where: isShown)
                }
            }
        }
    }
}

struct SeerrHomeRow: View {

    private static let columns = 7

    @AdaptiveLayout
    private var viewLayout

    @Router
    private var router

    let displayTitle: String
    let model: SeerrRowModel

    var body: some View {
        ContentGroupSection {
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: viewLayout.itemSpacing) {
                    ForEach(model.titles) { title in
                        SeerrPosterCell(title: title, size: nil) {
                            router.route(to: .seerrTitle(title, viewModel: model.requestsViewModel))
                        }
                        .containerRelativeFrame(
                            .horizontal,
                            count: Self.columns,
                            span: 1,
                            spacing: viewLayout.itemSpacing
                        )
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .contentMargins(.horizontal, viewLayout.edgePadding, for: .scrollContent)
            .focusSection()
        } header: {
            Text(displayTitle)
                .font(.sectionTitle)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .edgePadding(.horizontal)
                .accessibilityAddTraits(.isHeader)
        }
        .focusSection()
    }
}
