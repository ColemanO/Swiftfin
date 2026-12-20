//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// A Seerr title's poster with its state. It knows nothing about where it is shown.
struct SeerrPosterCell: View {

    static let size = CGSize(width: 200, height: 300)

    let title: SeerrTitle
    /// Nil lets the poster fill the width it is given, keeping the 2:3 shape.
    var size: CGSize? = SeerrPosterCell.size
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SeerrPosterImage(title: title)
                .aspectRatio(2 / 3, contentMode: .fit)
                .frame(width: size?.width, height: size?.height)
                .overlay(alignment: .topTrailing) {
                    if let systemImage = title.state.systemImage {
                        Image(systemName: systemImage)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(title.state.tint, in: Circle())
                            .padding(8)
                    }
                }
                .hoverEffect(.highlight)
        }
        .buttonStyle(.borderless)
        .buttonBorderShape(.roundedRectangle)
        .accessibilityLabel(title.name)
        .accessibilityValue(title.state.badgeTitle ?? "")
    }
}

/// Gray until the art arrives, with the name if there is none.
struct SeerrPosterImage: View {

    let title: SeerrTitle?

    private var name: some View {
        Text(title?.name ?? L10n.unknown)
            .font(.caption2)
            .multilineTextAlignment(.center)
            .padding(10)
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.complexSecondary)

            if let url = title?.posterURL {
                AlternateLayoutView {
                    Color.clear
                } content: {
                    ImageView(url)
                        .image { (image: Image) in
                            image.aspectRatio(contentMode: .fill)
                        }
                        .placeholder { _ in
                            EmptyView()
                        }
                        .failure {
                            name
                        }
                }
                .id(url)
            } else {
                name
            }
        }
        // The corner tvOS gives posters
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

extension SeerrState {

    /// Nil when there is nothing to point out.
    var badgeTitle: String? {
        switch self {
        case .available: L10n.available
        case .partlyAvailable: L10n.partlyAvailable
        case .blocked: L10n.blocked
        case .declined: L10n.declined
        case .failed: L10n.failed
        case .processing: L10n.processing
        case .pending: L10n.waitingForApproval
        case .approved: L10n.approved
        case .notRequested: nil
        }
    }

    var displayTitle: String {
        badgeTitle ?? L10n.notRequested
    }

    var systemImage: String? {
        switch self {
        case .available: "checkmark"
        case .partlyAvailable: "circle.lefthalf.filled"
        case .blocked: "nosign"
        case .declined: "xmark"
        case .failed: "exclamationmark"
        case .processing: "arrow.down"
        case .pending: "clock"
        case .approved: "hand.thumbsup"
        case .notRequested: nil
        }
    }

    var tint: Color {
        switch self {
        case .available, .partlyAvailable: .green
        case .blocked, .declined, .failed: .red
        case .processing, .approved: .blue
        case .pending, .notRequested: .gray
        }
    }
}
