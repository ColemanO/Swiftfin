//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// A row in a column of choices beside a grid, as in the Apple TV app.
struct SidebarColumnButtonStyle: ButtonStyle {

    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        RowBody(configuration: configuration, isSelected: isSelected)
    }

    private struct RowBody: View {

        @Environment(\.isFocused)
        private var isFocused

        let configuration: ButtonStyleConfiguration
        let isSelected: Bool

        private var background: Color {
            if isFocused {
                .white
            } else if isSelected {
                .white.opacity(0.15)
            } else {
                .clear
            }
        }

        var body: some View {
            configuration.label
                .font(.callout)
                .foregroundStyle(isFocused ? Color.black : Color.primary)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
                .background(background, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}
