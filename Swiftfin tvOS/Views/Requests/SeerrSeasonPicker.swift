//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// Which of a show's missing seasons to ask for.
struct SeerrSeasonPicker: View {

    let seasons: [SeerrSeason]

    @Binding
    var selection: Set<Int>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.seasons)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            ForEach(seasons, id: \.seasonNumber) { season in
                let isSelected = selection.contains(season.seasonNumber)

                Button {
                    selection.formSymmetricDifference([season.seasonNumber])
                } label: {
                    HStack {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")

                        Text(season.name ?? "\(L10n.season) \(season.seasonNumber)")
                            .lineLimit(1)

                        Spacer()
                    }
                    .font(.callout)
                    .frame(width: 500)
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .focusSection()
    }
}
