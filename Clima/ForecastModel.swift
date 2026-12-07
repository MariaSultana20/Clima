//
//  ForecastModel.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation

// View model for a single day in the upcoming forecast.
struct ForecastModel {
    let id: Int
    let temperature: Double
    let date: Date
    let timezoneOffset: Int

    var iconName: String {
        WeatherIcon.name(for: id)
    }

    var temperatureString: String {
        "\(String(format: "%0.0f", temperature))°"
    }

    // Short weekday name (e.g. "Mon") in the queried city's local time.
    var dayString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        formatter.timeZone = TimeZone(secondsFromGMT: timezoneOffset)
        return formatter.string(from: date)
    }
}
