//
//  ViewController.swift
//  Clima
//
//  Created by Angela Yu on 01/09/2019.
//  Copyright © 2019 App Brewery. All rights reserved.
//

import UIKit
import CoreLocation

class WeatherViewController: UIViewController {
    @IBOutlet weak var conditionImageView: UIImageView!
    @IBOutlet weak var weatherStateLabel: UILabel!
    @IBOutlet weak var temperatureLabel: UILabel!
    @IBOutlet weak var cityLabel: UILabel!
    @IBOutlet weak var timeLabel: UILabel!
    @IBOutlet weak var descriptionLabel: UILabel!
    @IBOutlet weak var feelsLikeLabel: UILabel!
    @IBOutlet weak var humidityLabel: UILabel!
    @IBOutlet weak var windLabel: UILabel!
    @IBOutlet weak var sunriseLabel: UILabel!
    @IBOutlet weak var sunsetLabel: UILabel!
    @IBOutlet weak var searchField: UITextField!
    @IBOutlet weak var forecastCollectionView: UICollectionView!
    
    var weatherManager = WeatherManager()
    var locationManager = CLLocationManager()
    var forecast: [ForecastModel] = []

    var favoritesStore = FavoritesStore()
    private var currentCity: String?

    // Built in code and placed alongside the city label so the storyboard needs no changes.
    private let saveCityButton = UIButton(type: .system)
    private let favoritesButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()

        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestLocation()

        searchField.delegate = self
        weatherManager.delegate = self

        forecastCollectionView.dataSource = self
        forecastCollectionView.register(ForecastCell.self,
                                        forCellWithReuseIdentifier: ForecastCell.reuseIdentifier)
        forecastCollectionView.backgroundColor = .clear

        setupFavoriteControls()
    }

    @IBAction func locationButtonPressed(_ sender: UIButton) {
        locationManager.requestLocation()
    }

    // MARK: - Favourites

    // Wraps the storyboard city label in a horizontal row with a save (star) button
    // and a favourites-list button, keeping the UI in code to avoid storyboard churn.
    private func setupFavoriteControls() {
        saveCityButton.setImage(UIImage(systemName: "star"), for: .normal)
        saveCityButton.tintColor = .label
        saveCityButton.addTarget(self, action: #selector(saveCityButtonPressed), for: .touchUpInside)

        favoritesButton.setImage(UIImage(systemName: "list.bullet"), for: .normal)
        favoritesButton.tintColor = .label
        favoritesButton.addTarget(self, action: #selector(favoritesButtonPressed), for: .touchUpInside)

        guard let verticalStack = cityLabel.superview as? UIStackView,
              let index = verticalStack.arrangedSubviews.firstIndex(of: cityLabel) else { return }

        verticalStack.removeArrangedSubview(cityLabel)

        let row = UIStackView(arrangedSubviews: [cityLabel, saveCityButton, favoritesButton])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        verticalStack.insertArrangedSubview(row, at: index)
    }

    @objc private func saveCityButtonPressed() {
        guard let city = currentCity else { return }
        favoritesStore.toggle(city)
        updateSaveButton()
    }

    @objc private func favoritesButtonPressed() {
        let favoritesVC = FavoritesViewController(style: .plain)
        favoritesVC.delegate = self
        present(UINavigationController(rootViewController: favoritesVC), animated: true)
    }

    // Reflects whether the currently displayed city is saved.
    private func updateSaveButton() {
        let saved = currentCity.map { favoritesStore.contains($0) } ?? false
        saveCityButton.setImage(UIImage(systemName: saved ? "star.fill" : "star"), for: .normal)
    }
}

//MARK: - UITextFieldDelegate
extension WeatherViewController: UITextFieldDelegate {
    @IBAction func searchButtonPressed(_ sender: UIButton) {
        searchField.endEditing(true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        searchField.endEditing(true)
        return true
    }
    
    func textFieldShouldEndEditing(_ textField: UITextField) -> Bool {
        if textField.text != "" {
            textField.placeholder = "Search City"
            return true
        } else {
            textField.placeholder = "Please, Type Something!"
            return false
        }
    }
    
    func textFieldDidEndEditing(_ textField: UITextField) {
        //fetch weather data
        if let cityName = textField.text {
            weatherManager.fetchWeather(forCity: cityName)
            weatherManager.fetchForecast(forCity: cityName)
        }
        searchField.text = ""
    }
}

//MARK: - WeatherManagerDelegate
extension WeatherViewController: WeatherManagerDelegate {
    func didUpdateWeather(_ weather: WeatherModel) {
        DispatchQueue.main.async {
            self.currentCity = weather.cityName
            self.temperatureLabel.text = weather.temperatureString
            self.cityLabel.text = weather.cityName
            self.updateSaveButton()
            self.timeLabel.text = weather.localTimeString
            self.descriptionLabel.text = weather.descriptionString
            self.feelsLikeLabel.text = weather.feelsLikeString
            self.humidityLabel.text = weather.humidityString
            self.windLabel.text = weather.windString
            self.sunriseLabel.text = weather.sunriseString
            self.sunsetLabel.text = weather.sunsetString
            self.conditionImageView.image = UIImage(systemName: weather.weatherIconName)
            self.weatherStateLabel.text = weather.weatherStateString
        }
    }
    
    func didUpdateForecast(_ forecast: [ForecastModel]) {
        DispatchQueue.main.async {
            self.forecast = forecast
            self.forecastCollectionView.reloadData()
        }
    }

    func didFailWithError(_ error: any Error) {
        print(error)
    }
}

//MARK: - FavoritesViewControllerDelegate
extension WeatherViewController: FavoritesViewControllerDelegate {
    func favoritesViewController(_ controller: FavoritesViewController, didSelectCity city: String) {
        weatherManager.fetchWeather(forCity: city)
        weatherManager.fetchForecast(forCity: city)
    }
}

//MARK: - CLLocationManagerDelegate
extension WeatherViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            locationManager.stopUpdatingLocation()
            let lat = location.coordinate.latitude
            let lon = location.coordinate.longitude
            weatherManager.fetchWeather(latitude: lat, longitude: lon)
            weatherManager.fetchForecast(latitude: lat, longitude: lon)
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        print(error)
    }
}

//MARK: - UICollectionViewDataSource
extension WeatherViewController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        forecast.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ForecastCell.reuseIdentifier,
                                                      for: indexPath)
        if let forecastCell = cell as? ForecastCell {
            forecastCell.configure(with: forecast[indexPath.item])
        }
        return cell
    }
}
