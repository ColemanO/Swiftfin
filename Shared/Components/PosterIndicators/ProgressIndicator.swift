//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import SwiftUI

struct ProgressIndicator: View {

    @AdaptiveLayout
    private var viewLayout

    @AppTheme
    private var theme

    let title: String
    let progress: Double
    let posterDisplayType: PosterDisplayType

    private let indicators: [QuadrantItem]

    init(
        title: String,
        progress: Double,
        posterDisplayType: PosterDisplayType,
        @ArrayBuilder<QuadrantItem> indicators: () -> [QuadrantItem]
    ) {
        self.title = title
        self.progress = progress
        self.posterDisplayType = posterDisplayType
        self.indicators = indicators()
    }

    private var inset: CGFloat {
        viewLayout.value(standard: 6, large: 10)
    }

    private var backgroundOpacity: Double {
        #if os(tvOS)
        0.85
        #else
        0.65
        #endif
    }

    private var normalizedProgress: Double {
        progress.isFinite ? clamp(progress, min: 0, max: 1) : 0
    }

    @ContentBuilder
    private var progressBar: some View {
        ProgressView(value: normalizedProgress)
            .progressViewStyle(.playback)
            .foregroundStyle(theme.accentColor)
            .frame(height: 6)
            .padding(.horizontal, 5)
            .padding(.bottom, 5)
            .accessibilityHidden(true)
    }

    @ContentBuilder
    private var compactProgressBar: some View {
        Rectangle()
            .fill(theme.accentColor)
            .scaleEffect(x: normalizedProgress, y: 1, anchor: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 6)
            .accessibilityHidden(true)
    }

    @ContentBuilder
    private var runtime: some View {
        Text(title)
            .font(.system(.footnote, design: .rounded, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, viewLayout.value(standard: 8, large: 12))
            .padding(.vertical, viewLayout.value(standard: 3, large: 5))
            .background(.black.opacity(0.72), in: Capsule())
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
            }
    }

    @ContentBuilder
    private var indicatorTrack: some View {
        Quadrant(.bottomTrailing, isFloating: true) {
            indicators
        }
    }

    @ContentBuilder
    private func landscapeView(showsIndicators: Bool) -> some View {
        VStack(spacing: inset) {
            HStack(spacing: inset) {
                runtime

                Spacer(minLength: 0)

                if showsIndicators {
                    indicatorTrack
                }
            }
            .padding(.horizontal, inset)

            progressBar
        }
    }

    #if os(tvOS)
    private var isStacked: Bool {
        posterDisplayType != .landscape
    }

    private var tvBarWidth: CGFloat {
        isStacked ? 64 : 60
    }

    @ContentBuilder
    private var tvPlayIcon: some View {
        Image(systemName: "play.fill")
            .font(.caption2)
    }

    @ContentBuilder
    private var tvBar: some View {
        Capsule()
            .fill(.white.opacity(0.35))
            .frame(width: tvBarWidth, height: 5)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(.white)
                    .frame(width: tvBarWidth * normalizedProgress, height: 5)
            }
    }

    @ContentBuilder
    private var tvText: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // Apple TV style: play icon, short white bar and the text, bottom left.
    // Wide cards keep it on one line; tall and square cards are too narrow, so the text drops below.
    @ContentBuilder
    private func tvView(showsIndicators: Bool) -> some View {
        Group {
            if isStacked {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        tvPlayIcon
                        tvBar

                        Spacer(minLength: 0)

                        if showsIndicators {
                            indicatorTrack
                        }
                    }

                    tvText
                }
            } else {
                HStack(spacing: 10) {
                    tvPlayIcon
                    tvBar
                    tvText

                    Spacer(minLength: 0)

                    if showsIndicators {
                        indicatorTrack
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, inset)
        .padding(.bottom, inset)
        .padding(.top, inset * 4)
        .accessibilityElement(children: .combine)
    }
    #endif

    @ContentBuilder
    private func compactView(showsIndicators: Bool) -> some View {
        VStack(alignment: .trailing, spacing: inset) {
            if showsIndicators {
                indicatorTrack
                    .padding(.horizontal, inset)
            }

            // Badges sit above the bar so progress uses the full poster width.
            compactProgressBar
        }
    }

    @ContentBuilder
    var body: some View {
        Group {
            #if os(tvOS)
            tvView(showsIndicators: !indicators.isEmpty)
            #else
            if posterDisplayType == .landscape {
                landscapeView(showsIndicators: !indicators.isEmpty)
            } else {
                compactView(showsIndicators: !indicators.isEmpty)
            }
            #endif
        }
        .background {
            LinearGradient(
                colors: [.clear, .black.opacity(backgroundOpacity)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .colorScheme(.dark)
    }
}
