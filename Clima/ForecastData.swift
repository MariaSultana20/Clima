//
//  ForecastData.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import Foundation

// DTOs for the OpenWeatherMap `/data/2.5/forecast` endpoint. The response is a
// list of 3-hour readings plus a `city` object that carries the timezone offset.
struct ForecastData: Codable {
    let list: [ForecastEntry]
    let city: ForecastCity
}

struct ForecastEntry: Codable {
    let dt: Int
    let main: Main
    let weather: [Weather]
}

struct ForecastCity: Codable {
    let timezone: Int
}
