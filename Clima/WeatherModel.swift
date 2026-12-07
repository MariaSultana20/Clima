//
//  WeatherModel.swift
//  Clima
//
//  Created by Maria Sultana on 7/7/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation

struct WeatherModel {
    let id: Int
    let cityName: String
    let temperature: Double
    let description: String
    let feelsLike: Double
    let humidity: Int
    let windSpeed: Double
    let sunrise: Int
    let sunset: Int
    let timezoneOffset: Int

    var temperatureString: String {
        String(format: "%0.1f", temperature)
    }

    var descriptionString: String {
        description.capitalized
    }

    var feelsLikeString: String {
        "Feels like: \(String(format: "%0.1f", feelsLike))°"
    }

    var humidityString: String {
        "Humidity: \(humidity)%"
    }

    var windString: String {
        "Wind: \(String(format: "%0.1f", windSpeed)) \(UnitPreference.current.windUnit)"
    }

    // The temperature unit symbol ("C"/"F") matching the current preference.
    var unitSymbol: String {
        UnitPreference.current.temperatureSymbol
    }

    // Whether it is currently daytime at the queried location, from the API's
    // sunrise/sunset. All three are absolute (UTC) timestamps, so no offset needed.
    var isDaytime: Bool {
        let now = Date().timeIntervalSince1970
        return now >= TimeInterval(sunrise) && now < TimeInterval(sunset)
    }

    var sunriseString: String {
        "Sunrise: \(timeString(from: sunrise))"
    }

    var sunsetString: String {
        "Sunset: \(timeString(from: sunset))"
    }

    // The current local time at the queried location, in 12-hour AM/PM format.
    // Uses an explicit format and a fixed POSIX locale so it always reads as AM/PM,
    // regardless of the device's locale (unlike the locale-based timeString helper).
    var localTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: timezoneOffset)
        return formatter.string(from: Date())
    }

    // Formats a UTC Unix timestamp into the queried city's local time.
    private func timeString(from unix: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(unix))
        let formatter = DateFormatter()
        formatter.timeStyle = .short          // locale-based 12h/24h
        formatter.timeZone = TimeZone(secondsFromGMT: timezoneOffset)
        return formatter.string(from: date)
    }
    
    var weatherIconName: String {
        WeatherIcon.name(for: id)
    }

    // A single-word summary of the weather state, derived from the condition id.
    var weatherStateString: String {
        switch id {
        case 200..<300:
            return "Thunderstorm"
        case 300..<400:
            return "Drizzle"
        case 500..<600:
            return "Rain"
        case 600..<700:
            return "Snow"
        case 700..<800:
            return "Fog"
        case 800:
            return "Clear"
        case 801..<900:
            return "Cloudy"
        default:
            return "Unknown"
        }
    }
}
