//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct SeerrSearchView: View {

    @Bindable
    var viewModel: RequestsViewModel

    var body: some View {
        VStack(spacing: 20) {
            TextField(L10n.search, text: $viewModel.searchTerm)
                .autocorrectionDisabled()
                .padding(.top, 20)

            if let results = viewModel.searchResults {
                SeerrBrowseGrid(viewModel: viewModel, list: results)
            } else {
                Spacer()
            }
        }
        // Waits for typing to pause
        .task(id: viewModel.searchTerm) {
            try? await Task.sleep(for: .milliseconds(600))

            guard !Task.isCancelled else { return }

            viewModel.search()
        }
    }
}
