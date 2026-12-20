//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import Defaults
import Engine
#if os(tvOS)
import FactoryKit
#endif
import SwiftUI

extension CustomizeSettingsView {

    struct HomeSection: View {

        @Default(.Customization.Home.showRecentlyAdded)
        private var showRecentlyAdded
        @Default(.Customization.Home.showRecentlyPlayed)
        private var showRecentlyPlayed
        @Default(.Customization.Home.showLatestInLibraries)
        private var showLatestInLibraries
        @Default(.Customization.Home.maxNextUp)
        private var maxNextUp
        @Default(.Customization.Home.resumeNextUp)
        private var resumeNextUp
        #if os(tvOS)
        @Default(.Customization.Home.showSeerr)
        private var showSeerr
        @Default(.Customization.Home.showSeerrTrending)
        private var showSeerrTrending
        @Default(.Customization.Home.showSeerrPopularMovies)
        private var showSeerrPopularMovies
        @Default(.Customization.Home.showSeerrPopularShows)
        private var showSeerrPopularShows
        @Default(.Customization.Home.showSeerrUpcoming)
        private var showSeerrUpcoming
        @Default(.Customization.Home.hideAvailableSeerr)
        private var hideAvailableSeerr
        @Default(.Customization.Home.mergeContinueWatching)
        private var mergeContinueWatching
        @Default(.Customization.useDefaultRowScrolling)
        private var useDefaultRowScrolling
        #endif

        @ContentBuilder
        var body: some View {
            Section(L10n.home) {
                #if os(tvOS)
                Toggle(L10n.mergeNextUpIntoContinue, isOn: $mergeContinueWatching)
                Toggle(L10n.useDefaultRowScrolling, isOn: $useDefaultRowScrolling)
                #endif
                Toggle(L10n.recentlyAdded, isOn: $showRecentlyAdded)
                Toggle(L10n.latestInEachLibrary, isOn: $showLatestInLibraries)
                Toggle(L10n.recentlyPlayed, isOn: $showRecentlyPlayed)
                Toggle(L10n.nextUpRewatch, isOn: $resumeNextUp)

                StateAdapter(initialValue: false) { isNextUpDaysPresented in
                    ChevronButton {
                        isNextUpDaysPresented.wrappedValue = true
                    } label: {
                        LabeledContent {
                            if maxNextUp > 0 {
                                Text(
                                    Duration.seconds(maxNextUp),
                                    format: .units(allowed: [.days], width: .abbreviated)
                                )
                                .foregroundStyle(.secondary)
                            } else {
                                Text(L10n.disabled)
                                    .foregroundStyle(.secondary)
                            }
                        } label: {
                            Text(L10n.nextUpDays)
                        }
                    }
                    .alert(
                        L10n.nextUpDays,
                        isPresented: isNextUpDaysPresented
                    ) {
                        TextField(
                            L10n.days,
                            value: $maxNextUp,
                            format: .dayInterval(range: 0 ... 1000)
                        )
                        .keyboardType(.numberPad)
                    } message: {
                        Text(L10n.nextUpDaysDescription)
                    }
                }
            }

            #if os(tvOS)
            // Only offered once a Seerr server is connected for this user
            if Container.shared.seerrService().client != nil {
                Section("Seerr") {
                    Toggle(L10n.seerrShowDiscovery, isOn: $showSeerr)

                    if showSeerr {
                        Toggle(L10n.trending, isOn: $showSeerrTrending)
                        Toggle(L10n.popularMovies, isOn: $showSeerrPopularMovies)
                        Toggle(L10n.popularShows, isOn: $showSeerrPopularShows)
                        Toggle(L10n.upcoming, isOn: $showSeerrUpcoming)
                        Toggle(L10n.seerrHideAvailable, isOn: $hideAvailableSeerr)
                    }
                }
            }
            #endif
        }
    }
}
