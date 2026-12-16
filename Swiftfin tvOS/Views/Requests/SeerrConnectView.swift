//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import FactoryKit
import SwiftUI

struct SeerrConnectView: View {

    let viewModel: RequestsViewModel

    @State
    private var address = ""

    @State
    private var pendingURL: URL?

    @State
    private var isAskingConsent = false

    @State
    private var isConnecting = false

    @State
    private var message: String?

    private var username: String {
        Container.shared.currentUserSession()?.user.username ?? ""
    }

    private func check() {
        guard let url = SeerrClient.baseURL(from: address) else {
            message = L10n.seerrInvalidAddress
            return
        }

        message = nil
        pendingURL = url
        isAskingConsent = true
    }

    private func connect(to url: URL) {
        isConnecting = true

        Task {
            defer { isConnecting = false }

            do {
                try await viewModel.connect(to: url)
            } catch {
                message = [error.localizedDescription, (error as? LocalizedError)?.recoverySuggestion]
                    .compactMap(\.self)
                    .joined(separator: " ")
            }
        }
    }

    var body: some View {
        VStack(spacing: 30) {
            Text(L10n.requests)
                .font(.title2)
                .fontWeight(.semibold)

            Text(L10n.seerrConnectDescription)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            TextField(L10n.seerrServerAddress, text: $address)
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if let message {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Button(action: check) {
                if isConnecting {
                    ProgressView()
                } else {
                    Text(L10n.connect)
                }
            }
            .disabled(isConnecting || address.isEmpty)
        }
        .font(.callout)
        .frame(width: 900)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert(L10n.seerrConsentTitle, isPresented: $isAskingConsent, presenting: pendingURL) { url in
            Button(L10n.connect) {
                connect(to: url)
            }

            Button(L10n.cancel, role: .cancel) {}
        } message: { url in
            Text(L10n.seerrConsentMessage(url.absoluteString, username))
        }
    }
}
