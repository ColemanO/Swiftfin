//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

/// Keeps the most recently used values, up to a limit.
struct RecentCache<Key: Hashable, Value> {

    private let limit: Int
    private var values: [Key: Value] = [:]
    /// Least recently used first
    private var keys: [Key] = []

    init(limit: Int) {
        self.limit = limit
    }

    mutating func value(for key: Key, orMake make: () -> Value) -> Value {
        keys.removeAll { $0 == key }
        keys.append(key)

        if let value = values[key] {
            return value
        }

        let value = make()
        values[key] = value

        if keys.count > limit {
            values[keys.removeFirst()] = nil
        }

        return value
    }
}
