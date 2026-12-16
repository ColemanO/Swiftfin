//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

/// A column of choices beside a poster grid, like the Library in the Apple TV app.
struct LibraryScreen: View {

    @FocusState
    private var focusedEntry: LibrarySidebarEntry?

    @State
    private var selection: LibrarySidebarEntry = .movies

    private func row(for entry: LibrarySidebarEntry) -> some View {
        Button {
            selection = entry
        } label: {
            Label {
                Text(entry.displayTitle)
                    .lineLimit(1)
            } icon: {
                Image(systemName: entry.systemImage)
                    .frame(width: 40)
            }
        }
        .buttonStyle(LibrarySidebarButtonStyle(isSelected: selection == entry))
        .focused($focusedEntry, equals: entry)
    }

    private var column: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(LibrarySidebarEntry.fixed) { entry in
                    row(for: entry)
                }
            }
            .padding(.top, 160)
            .padding(.bottom, 60)
        }
        .scrollClipDisabled()
        .scrollIndicators(.hidden)
        // Coming back from the grid lands on the selected row, not the nearest one.
        .defaultFocus($focusedEntry, selection, priority: .userInitiated)
    }

    var body: some View {
        HStack(spacing: 75) {
            column
                .frame(width: 320)
                .focusSection()

            LibraryPosterGrid(library: selection.makeLibrary(), showsFilters: false)
                .id(selection.id)
                .focusSection()
        }
        .padding(.leading, 45)
        .padding(.trailing, 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .ignoresSafeArea()
    }
}

private struct LibrarySidebarButtonStyle: ButtonStyle {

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

extension TabItem {

    static var tvLibrary: TabItem {
        TabItem(
            id: "tv-library",
            title: L10n.library,
            systemImage: "rectangle.stack.fill"
        ) {
            LibraryScreen()
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}
