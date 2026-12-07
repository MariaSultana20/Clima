//
//  FavoritesStore.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation

// Persists the user's favourite city names in UserDefaults as a simple [String].
// A lightweight string list doesn't warrant SwiftData, so UserDefaults keeps it simple.
struct FavoritesStore {
    private let defaults: UserDefaults
    private let key = "favoriteCities"

    // Accepts an injected UserDefaults so tests can use an isolated suite.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // The saved cities, in the order they were added.
    func load() -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    // Case-insensitive membership check for the currently displayed city.
    func contains(_ city: String) -> Bool {
        load().contains { $0.caseInsensitiveCompare(city) == .orderedSame }
    }

    // Adds a city if it isn't already saved (case-insensitive).
    func add(_ city: String) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !contains(trimmed) else { return }
        var cities = load()
        cities.append(trimmed)
        save(cities)
    }

    // Removes a city if present (case-insensitive).
    func remove(_ city: String) {
        let cities = load().filter { $0.caseInsensitiveCompare(city) != .orderedSame }
        save(cities)
    }

    // Toggles a city's saved state and returns whether it is saved afterwards.
    @discardableResult
    func toggle(_ city: String) -> Bool {
        if contains(city) {
            remove(city)
            return false
        } else {
            add(city)
            return true
        }
    }

    private func save(_ cities: [String]) {
        defaults.set(cities, forKey: key)
    }
}
