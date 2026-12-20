//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import Foundation
import Observation

extension Container {

    /// One for the whole app, so a request made from Home shows up in the Requests tab too.
    @MainActor
    var requestsViewModel: Factory<RequestsViewModel> {
        self { @MainActor in RequestsViewModel() }
            .singleton
    }
}

/// What the Requests tab holds on to while the app runs.
@MainActor
@Observable
final class RequestsViewModel {

    private(set) var client: SeerrClient?

    var searchTerm = ""
    private(set) var searchResults: SeerrTitleListModel?

    @ObservationIgnored
    private var searchedTerm = ""

    @ObservationIgnored
    private var lists: [SeerrList: SeerrTitleListModel] = [:]

    @ObservationIgnored
    private var requests: SeerrRequestsModel?

    private var service: SeerrService {
        Container.shared.seerrService()
    }

    var address: String {
        service.address
    }

    init() {
        client = Container.shared.seerrService().client
    }

    /// Drops everything if the signed-in user or the server changed.
    func sync() {
        let current = service.client

        guard current !== client else { return }

        client = current
        lists = [:]
        requests = nil
        searchResults = nil
        searchedTerm = ""
        searchTerm = ""
    }

    func connect(to url: URL) async throws {
        try await service.connect(to: url)
        sync()
    }

    func disconnect() {
        service.disconnect()
        sync()
    }

    func list(_ list: SeerrList) -> SeerrTitleListModel {
        if let model = lists[list] {
            return model
        }

        let client = client
        let model = SeerrTitleListModel { page in
            guard let client else { throw CancellationError() }
            return try await client.page(list, page)
        }
        lists[list] = model

        return model
    }

    var myRequests: SeerrRequestsModel {
        if let requests {
            return requests
        }

        let model = SeerrRequestsModel(client: client)
        requests = model

        return model
    }

    /// Each term gets its own list, so a late reply for an earlier one goes nowhere.
    func search() {
        let term = searchTerm.trimmingCharacters(in: .whitespacesAndNewlines)

        guard term != searchedTerm else { return }
        searchedTerm = term

        guard term.isNotEmpty, let client else {
            searchResults = nil
            return
        }

        searchResults = SeerrTitleListModel { page in
            try await client.search(term, page: page)
        }
    }

    /// Keeps the badges right after a title has been requested.
    func update(_ title: SeerrTitle) {
        for model in lists.values {
            model.update(title)
        }

        searchResults?.update(title)
    }
}

@MainActor
@Observable
final class SeerrTitleListModel {

    private(set) var pager = SeerrPager()
    private(set) var error: Error?

    @ObservationIgnored
    private var isLoading = false

    private let fetch: (Int) async throws -> SeerrResultPage

    init(fetch: @escaping (Int) async throws -> SeerrResultPage) {
        self.fetch = fetch
    }

    var titles: [SeerrTitle] {
        pager.titles
    }

    /// Nothing to show yet, but it is on the way.
    var isFirstLoad: Bool {
        pager.titles.isEmpty && error == nil && pager.nextPage != nil
    }

    func loadIfNeeded() {
        guard pager.titles.isEmpty else { return }
        loadMore()
    }

    /// Runs on its own task so that moving to another row doesn't cancel it.
    func loadMore() {
        Task { await loadPage() }
    }

    /// Loads pages until at least `count` titles pass `isShown`, or there is nothing more or
    /// three pages have been tried. Used by Home, where some titles are hidden.
    func load(atLeast count: Int, where isShown: (SeerrTitle) -> Bool) async {
        var attempts = 0

        while pager.titles.filter(isShown).count < count, pager.nextPage != nil, attempts < 3 {
            guard await loadPage() else { return }
            attempts += 1
        }
    }

    /// Returns false when another load is already running or the load failed.
    @discardableResult
    private func loadPage() async -> Bool {
        guard !isLoading, pager.nextPage != nil else { return false }

        isLoading = true
        error = nil
        defer { isLoading = false }

        let before = pager.titles.count
        var attempts = 0

        do {
            // A page can be all people, so go on until something shows up
            repeat {
                guard let page = pager.nextPage else { return true }

                let reply = try await fetch(page)
                pager.append(reply, for: page)
                attempts += 1
            } while pager.titles.count == before && attempts < 3
        } catch is CancellationError {
            return false
        } catch {
            self.error = error
            return false
        }

        return true
    }

    func update(_ title: SeerrTitle) {
        pager.update(title)
    }
}

@MainActor
@Observable
final class SeerrRequestsModel {

    private static let pageSize = 20

    private(set) var rows: [SeerrRequestRow] = []
    private(set) var total: Int?
    private(set) var error: Error?

    @ObservationIgnored
    private var isLoading = false

    private let list: SeerrRequestList?

    init(client: SeerrClient?) {
        list = client.map { client in
            SeerrRequestList(
                page: { try await client.myRequests(skip: $0, take: $1) },
                details: { try await client.details($0, id: $1) }
            )
        }
    }

    /// Reads again everything already shown, to pick up changes.
    func reload() {
        load(skip: 0, take: max(Self.pageSize, rows.count))
    }

    func loadMore() {
        guard let total, rows.count < total else { return }
        load(skip: rows.count, take: Self.pageSize)
    }

    private func load(skip: Int, take: Int) {
        guard let list, !isLoading else { return }

        isLoading = true
        error = nil

        Task {
            defer { isLoading = false }

            do {
                let reply = try await list.load(skip: skip, take: take)

                if skip == 0 {
                    rows = reply.rows
                } else {
                    rows += reply.rows.filter { row in !rows.contains { $0.id == row.id } }
                }

                total = reply.total
            } catch is CancellationError {
                return
            } catch {
                self.error = error
            }
        }
    }
}
