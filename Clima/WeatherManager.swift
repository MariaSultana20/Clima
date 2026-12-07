//
//  WeatherManger.swift
//  Clima
//
//  Created by Maria Sultana on 7/7/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation
import CoreLocation

// The user's preferred measurement system, persisted in UserDefaults. Drives both
// the OpenWeatherMap `units` query parameter and the symbols shown in the UI.
enum UnitPreference: String {
    case metric
    case imperial

    private static let key = "unitPreference"

    static var current: UnitPreference {
        get { UnitPreference(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .metric }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    // OpenWeatherMap's `units` value (also our raw value): "metric" or "imperial".
    var apiValue: String { rawValue }
    var temperatureSymbol: String { self == .metric ? "C" : "F" }
    var windUnit: String { self == .metric ? "m/s" : "mph" }
}

// A user-facing error for weather requests. `errorDescription` is shown directly
// in the error alert, so each case carries a friendly, actionable message.
enum WeatherError: LocalizedError {
    case invalidURL
    case requestFailed
    case cityNotFound
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "That place couldn't be looked up. Please try a different search."
        case .requestFailed:
            return "Couldn't reach the weather service. Check your connection and try again."
        case .cityNotFound:
            return "We couldn't find that place. Check the spelling and try again."
        case .decodingFailed:
            return "The weather data couldn't be read. Please try again."
        }
    }
}

// Fetches current weather and forecast data from OpenWeatherMap using async/await.
// Methods are `async throws` so callers get results directly and errors propagate
// to the UI, replacing the previous delegate + completion-handler plumbing.
struct WeatherManager {
    private let appid = "0dc4eb295ef271fbe67c3eeede1c2ed8"

    // Units are read from the stored preference per request, so a toggle + re-fetch
    // immediately returns values in the chosen system.
    private var units: String { UnitPreference.current.apiValue }

    private var weatherBase: String {
        "https://api.openweathermap.org/data/2.5/weather?appid=\(appid)&units=\(units)"
    }

    private var forecastBase: String {
        "https://api.openweathermap.org/data/2.5/forecast?appid=\(appid)&units=\(units)"
    }

    // MARK: - Current weather

    func fetchWeather(forCity city: String) async throws -> WeatherModel {
        let query = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? city
        return try await fetchWeather(urlString: "\(weatherBase)&q=\(query)")
    }

    func fetchWeather(latitude: CLLocationDegrees, longitude: CLLocationDegrees) async throws -> WeatherModel {
        try await fetchWeather(urlString: "\(weatherBase)&lat=\(latitude)&lon=\(longitude)")
    }

    private func fetchWeather(urlString: String) async throws -> WeatherModel {
        let data = try await requestData(from: urlString)
        do {
            let weatherData = try JSONDecoder().decode(WeatherData.self, from: data)
            return WeatherModel(id: weatherData.weather[0].id,
                                cityName: weatherData.name,
                                temperature: weatherData.main.temp,
                                description: weatherData.weather[0].description,
                                feelsLike: weatherData.main.feels_like,
                                humidity: weatherData.main.humidity,
                                windSpeed: weatherData.wind.speed,
                                sunrise: weatherData.sys.sunrise,
                                sunset: weatherData.sys.sunset,
                                timezoneOffset: weatherData.timezone)
        } catch {
            throw WeatherError.decodingFailed
        }
    }

    // MARK: - Forecast

    func fetchForecast(forCity city: String) async throws -> [ForecastModel] {
        let query = city.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? city
        return try await fetchForecast(urlString: "\(forecastBase)&q=\(query)")
    }

    func fetchForecast(latitude: CLLocationDegrees, longitude: CLLocationDegrees) async throws -> [ForecastModel] {
        try await fetchForecast(urlString: "\(forecastBase)&lat=\(latitude)&lon=\(longitude)")
    }

    private func fetchForecast(urlString: String) async throws -> [ForecastModel] {
        let data = try await requestData(from: urlString)
        do {
            let forecastData = try JSONDecoder().decode(ForecastData.self, from: data)
            return dailyForecasts(from: forecastData.list, timezoneOffset: forecastData.city.timezone)
        } catch {
            throw WeatherError.decodingFailed
        }
    }

    // MARK: - Networking

    // Performs the request and maps transport/HTTP failures to WeatherError.
    // OpenWeather returns HTTP 404 for unknown cities, which we surface as `.cityNotFound`.
    private func requestData(from urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else { throw WeatherError.invalidURL }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 404 { throw WeatherError.cityNotFound }
                guard (200..<300).contains(http.statusCode) else { throw WeatherError.requestFailed }
            }
            return data
        } catch let error as WeatherError {
            throw error
        } catch {
            throw WeatherError.requestFailed
        }
    }

    // The /forecast endpoint returns readings in 3-hour steps. Reduce them to one
    // representative entry per day (the reading closest to local midday) so the UI
    // can show a simple day-by-day forecast.
    private func dailyForecasts(from entries: [ForecastEntry], timezoneOffset: Int) -> [ForecastModel] {
        guard let timeZone = TimeZone(secondsFromGMT: timezoneOffset) else { return [] }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone

        // Bucket entries by their local calendar day.
        var entriesByDay: [Date: [ForecastEntry]] = [:]
        for entry in entries {
            let date = Date(timeIntervalSince1970: TimeInterval(entry.dt))
            let day = calendar.startOfDay(for: date)
            entriesByDay[day, default: []].append(entry)
        }

        // For each day (in order), pick the entry whose local hour is nearest to midday.
        return entriesByDay.keys.sorted().compactMap { day in
            guard let entry = entriesByDay[day]?.min(by: { lhs, rhs in
                let lhsDate = Date(timeIntervalSince1970: TimeInterval(lhs.dt))
                let rhsDate = Date(timeIntervalSince1970: TimeInterval(rhs.dt))
                let lhsHour = calendar.component(.hour, from: lhsDate)
                let rhsHour = calendar.component(.hour, from: rhsDate)
                return abs(lhsHour - 12) < abs(rhsHour - 12)
            }) else { return nil }

            return ForecastModel(id: entry.weather[0].id,
                                 temperature: entry.main.temp,
                                 date: Date(timeIntervalSince1970: TimeInterval(entry.dt)),
                                 timezoneOffset: timezoneOffset)
        }
    }
}
