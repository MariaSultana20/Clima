//
//  WeatherManger.swift
//  Clima
//
//  Created by Maria Sultana on 7/7/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation
import _LocationEssentials

protocol WeatherManagerDelegate {
    func didUpdateWeather(_ weather: WeatherModel)
    func didUpdateForecast(_ forecast: [ForecastModel])
    func didFailWithError(_ error: Error)
}

struct WeatherManager {
    let weatherUrl = "https://api.openweathermap.org/data/2.5/weather?appid=0dc4eb295ef271fbe67c3eeede1c2ed8&units=metric"
    let forecastUrl = "https://api.openweathermap.org/data/2.5/forecast?appid=0dc4eb295ef271fbe67c3eeede1c2ed8&units=metric"

    var delegate: WeatherManagerDelegate?

    func fetchWeather(forCity city: String) {
        let url = "\(weatherUrl)&q=\(city)"
        performRequest(with: url)
    }

    func fetchWeather(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        let url = "\(weatherUrl)&lat=\(latitude)&lon=\(longitude)"
        performRequest(with: url)
    }

    func fetchForecast(forCity city: String) {
        let url = "\(forecastUrl)&q=\(city)"
        performForecastRequest(with: url)
    }

    func fetchForecast(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        let url = "\(forecastUrl)&lat=\(latitude)&lon=\(longitude)"
        performForecastRequest(with: url)
    }
    
    func performRequest(with urlString: String) {
        //Create URL
        guard let url = URL(string: urlString) else {
            print("Could not create URL")
            return
        }
        //Create a URLSession
        let urlSession = URLSession(configuration: .default)
        
        //Give a task to URLSession
        let task = urlSession.dataTask(with: url) { data, response, error in
            if let error {
                print("Found error: \(error)")
                delegate?.didFailWithError(error)
                return
            }
            if let data {
                if let weather = parseData(with: data) {
                    delegate?.didUpdateWeather(weather)
                }
            }
        }
        //start the task
        task.resume()
    }
    
    func parseData(with data: Data) -> WeatherModel? {
        let decoder = JSONDecoder()
        do {
            let weatherData = try decoder.decode(WeatherData.self, from: data)
            
            let id = weatherData.weather[0].id
            let name = weatherData.name
            let temp = weatherData.main.temp

            let weather = WeatherModel(id: id, cityName: name, temperature: temp,
                                       description: weatherData.weather[0].description,
                                       feelsLike: weatherData.main.feels_like,
                                       humidity: weatherData.main.humidity,
                                       windSpeed: weatherData.wind.speed,
                                       sunrise: weatherData.sys.sunrise,
                                       sunset: weatherData.sys.sunset,
                                       timezoneOffset: weatherData.timezone)
            
            return weather
        } catch {
            print("Found error: \(error)")
            delegate?.didFailWithError(error)
            return nil
        }
    }

    func performForecastRequest(with urlString: String) {
        //Create URL
        guard let url = URL(string: urlString) else {
            print("Could not create URL")
            return
        }
        //Create a URLSession
        let urlSession = URLSession(configuration: .default)

        //Give a task to URLSession
        let task = urlSession.dataTask(with: url) { data, response, error in
            if let error {
                print("Found error: \(error)")
                delegate?.didFailWithError(error)
                return
            }
            if let data {
                if let forecast = parseForecast(with: data) {
                    delegate?.didUpdateForecast(forecast)
                }
            }
        }
        //start the task
        task.resume()
    }

    func parseForecast(with data: Data) -> [ForecastModel]? {
        let decoder = JSONDecoder()
        do {
            let forecastData = try decoder.decode(ForecastData.self, from: data)
            return dailyForecasts(from: forecastData.list,
                                  timezoneOffset: forecastData.city.timezone)
        } catch {
            print("Found error: \(error)")
            delegate?.didFailWithError(error)
            return nil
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
