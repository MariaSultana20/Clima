//
//  WeatherIcon.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation

// Shared mapping from an OpenWeatherMap condition id to an SF Symbol name.
// Used by both the current-weather view model (`WeatherModel`) and the
// forecast view model (`ForecastModel`) so the icon logic lives in one place.
enum WeatherIcon {
    static func name(for id: Int) -> String {
        switch id {
        case 200..<300:
            return "cloud.bolt"
        case 300..<400:
            return "cloud.drizzle"
        case 500..<600:
            return "cloud.rain"
        case 600..<700:
            return "cloud.snow"
        case 700..<800:
            return "cloud.fog"
        case 800:
            return "sun.max"
        case 801..<900:
            return "cloud.sun"
        default:
            return "questionmark.diamond"
        }
    }
}
