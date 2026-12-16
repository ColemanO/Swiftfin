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

    @State
    private var viewModel = LibraryScreenViewModel()

    @Router
    private var router

    private func isLiveTV(_ entry: LibrarySidebarEntry) -> Bool {
        if case let .library(view) = entry {
            view.collectionType == .livetv
        } else {
            false
        }
    }

    private func row(for entry: LibrarySidebarEntry) -> some View {
        Button {
            if isLiveTV(entry) {
                router.route(to: .liveTV)
            } else {
                selection = entry
            }
        } label: {
            Label {
                Text(entry.displayTitle)
                    .lineLimit(1)
            } icon: {
                Image(systemName: entry.systemImage)
                    .font(.caption)
                    .frame(width: 44, height: 44)
                    .background(.gray.opacity(0.25), in: Circle())
            }
        }
        .buttonStyle(LibrarySidebarButtonStyle(isSelected: selection == entry))
        .focused($focusedEntry, equals: entry)
    }

    @ContentBuilder
    private func section(_ title: String, entries: [LibrarySidebarEntry]) -> some View {
        if entries.isNotEmpty {
            Text(title)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .padding(.top, 24)

            ForEach(entries) { entry in
                row(for: entry)
            }
        }
    }

    private var column: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(LibrarySidebarEntry.fixed) { entry in
                    row(for: entry)
                }

                section(L10n.libraries, entries: viewModel.libraries.map(LibrarySidebarEntry.library))

                section(L10n.genres, entries: viewModel.genres.map(LibrarySidebarEntry.genre))
            }
            // The top safe area supplies the rest of the 160
            .padding(.top, 40)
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

            LibraryPosterGrid(viewModel: viewModel.posters(for: selection))
                .focusSection()
        }
        .padding(.leading, 45)
        .padding(.trailing, 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        // The top stays inside the safe area, where the system draws the menu indicator
        .ignoresSafeArea(edges: [.horizontal, .bottom])
        // Arriving from the posters, a menu or the sidebar returns to the row being shown.
        // Without this, wherever focus happens to land would replace it.
        .onChange(of: focusedEntry) { previous, current in
            if previous == nil, current != nil, current != selection {
                focusedEntry = selection
            }
        }
        // Like the Apple TV app, highlighting a row shows it. The pause avoids
        // reloading the grid for every row passed on the way down.
        .task(id: focusedEntry) {
            guard let focusedEntry, focusedEntry != selection, !isLiveTV(focusedEntry) else { return }

            try? await Task.sleep(for: .milliseconds(150))

            guard !Task.isCancelled else { return }

            selection = focusedEntry
        }
        .task {
            await viewModel.load()
        }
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
