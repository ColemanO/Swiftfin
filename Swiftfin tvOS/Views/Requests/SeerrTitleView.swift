//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Observation
import SwiftUI

@MainActor
@Observable
private final class SeerrTitleViewModel {

    private(set) var title: SeerrTitle
    private(set) var hasDetails = false
    private(set) var isRequesting = false
    private(set) var error: Error?

    var isShowingError = false
    var selectedSeasons: Set<Int> = []

    private let client: SeerrClient?
    private let onChange: (SeerrTitle) -> Void

    init(title: SeerrTitle, client: SeerrClient?, onChange: @escaping (SeerrTitle) -> Void) {
        self.title = title
        self.client = client
        self.onChange = onChange
    }

    var requestableSeasons: [SeerrSeason] {
        let numbers = Set(SeerrSeasonRules.requestable(title))

        return title.seasons.filter { numbers.contains($0.seasonNumber) }
    }

    var canRequest: Bool {
        hasDetails && title.canRequest && (title.mediaType == .movie || selectedSeasons.isNotEmpty)
    }

    func load() async {
        guard let client else { return }

        do {
            title = try await client.details(title.mediaType, id: title.tmdbID)

            // All missing seasons start selected. Coming back keeps the choice.
            let requestable = Set(SeerrSeasonRules.requestable(title))

            if hasDetails {
                selectedSeasons.formIntersection(requestable)
            } else {
                selectedSeasons = requestable
            }
            hasDetails = true
            onChange(title)
        } catch {
            show(error)
        }
    }

    func request() {
        guard let client, canRequest, !isRequesting else { return }

        isRequesting = true

        Task {
            defer { isRequesting = false }

            do {
                try await client.request(title.mediaType, id: title.tmdbID, seasons: selectedSeasons.sorted())
                await load()
            } catch {
                show(error)
            }
        }
    }

    private func show(_ error: Error) {
        guard !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }

        self.error = error
        isShowingError = true
    }
}

/// One title, with what can be done about it.
struct SeerrTitleView: View {

    @Router
    private var router

    @State
    private var viewModel: SeerrTitleViewModel

    init(title: SeerrTitle, client: SeerrClient?, onChange: @escaping (SeerrTitle) -> Void) {
        _viewModel = State(initialValue: SeerrTitleViewModel(title: title, client: client, onChange: onChange))
    }

    private var title: SeerrTitle {
        viewModel.title
    }

    private var itemID: String? {
        title.mediaInfo?.jellyfinMediaId.flatMap { $0.isEmpty ? nil : $0 }
    }

    private var showsRequest: Bool {
        viewModel.hasDetails && title.canRequest
    }

    private var actions: some View {
        HStack(spacing: 30) {
            if let itemID {
                Button(L10n.openInSwiftfin, systemImage: "play.fill") {
                    router.route(to: .item(id: itemID))
                }
            }

            if showsRequest {
                Button {
                    viewModel.request()
                } label: {
                    if viewModel.isRequesting {
                        ProgressView()
                    } else {
                        Label(L10n.request, systemImage: "plus")
                    }
                }
                // Stays highlightable while sending; a second press is ignored
                .disabled(!viewModel.canRequest)
            }

            // Without something to highlight, the remote's back button has nowhere to go
            if itemID == nil, !showsRequest {
                Button(L10n.close) {
                    router.dismiss()
                }
            }
        }
        .focusSection()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 80) {
            SeerrPosterImage(title: title)
                .frame(width: 400, height: 600)

            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(title.name)
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text([title.year, title.state.displayTitle].compactMap(\.self).joined(separator: " · "))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    if let overview = title.overview, overview.isNotEmpty {
                        Text(overview)
                            .font(.caption)
                            .lineLimit(8)
                    }

                    actions

                    if viewModel.hasDetails, title.mediaType == .tv, title.canRequest {
                        SeerrSeasonPicker(seasons: viewModel.requestableSeasons, selection: $viewModel.selectedSeasons)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 20)
            }
        }
        .padding(.horizontal, 100)
        .padding(.top, 60)
        .task {
            await viewModel.load()
        }
        .alert(L10n.error, isPresented: $viewModel.isShowingError, presenting: viewModel.error) { _ in
            Button(L10n.dismiss, role: .cancel) {}
        } message: { error in
            Text(error.localizedDescription)
        }
    }
}

extension NavigationRoute {

    @MainActor
    static func seerrTitle(_ title: SeerrTitle, viewModel: RequestsViewModel) -> NavigationRoute {
        let client = viewModel.client

        return NavigationRoute(id: "seerr-title-\(title.id)") {
            SeerrTitleView(title: title, client: client) { [weak viewModel] updated in
                viewModel?.update(updated)
            }
        }
    }
}
