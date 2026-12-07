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
    func didFailWithError(_ error: Error)
}

struct WeatherManager {
    let weatherUrl = "https://api.openweathermap.org/data/2.5/weather?appid=0dc4eb295ef271fbe67c3eeede1c2ed8&units=metric"
    
    var delegate: WeatherManagerDelegate?
    
    func fetchWeather(forCity city: String) {
        let url = "\(weatherUrl)&q=\(city)"
        performRequest(with: url)
    }
    
    func fetchWeather(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        let url = "\(weatherUrl)&lat=\(latitude)&lon=\(longitude)"
        performRequest(with: url)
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
}
