//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

@DefaultDecodable
struct PosterConfiguration: Hashable, Storable, WithDefaultValue {

    var indicators: PosterIndicator = .all
    var unplayedStyle: UnplayedIndicatorType = .indicator
    var useSeriesLandscapeBackdrop: Bool = true
    var subtitleField: PosterSubtitleField = .none
    var isTitlePresented: Bool = PosterConfiguration.defaultIsTitlePresented

    /// Apple TV leaves the text off by default, because the artwork carries the title.
    static let defaultIsTitlePresented: Bool = {
        #if os(tvOS)
        false
        #else
        true
        #endif
    }()

    static let `default` = PosterConfiguration()
}
