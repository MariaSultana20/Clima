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
    @IBOutlet weak var unitLabel: UILabel!

    let weatherManager = WeatherManager()
    var locationManager = CLLocationManager()
    var forecast: [ForecastModel] = []

    var favoritesStore = FavoritesStore()
    private var currentCity: String?

    // Remembers the last city shown so it can be restored on launch when location
    // is unavailable (e.g. permission denied or no fix yet).
    private let lastCityKey = "lastSearchedCity"
    private var hasLoadedWeather = false

    // The in-flight weather request. Cancelled before each new load so rapid
    // searches can't deliver stale, out-of-order results.
    private var loadTask: Task<Void, Never>?

    // Built in code and placed alongside the city label so the storyboard needs no changes.
    private let saveCityButton = UIButton(type: .system)
    private let favoritesButton = UIButton(type: .system)

    // °C / °F toggle, built in code and inserted below the search row.
    private let unitControl = UISegmentedControl(items: ["°C", "°F"])

    // Shown while a weather request is in flight.
    private let loadingIndicator = UIActivityIndicatorView(style: .large)

    // Transient bottom card shown when a searched place has no match, plus the
    // pending work item that auto-dismisses it.
    private var tipCard: UIView?
    private var tipCardDismissWork: DispatchWorkItem?

    // Pull down on the forecast strip to re-fetch the current city.
    private let refreshControl = UIRefreshControl()

    // A tinted gradient over the background image that changes with the current
    // condition and time of day.
    private let backgroundOverlay = UIView()
    private let gradientLayer = CAGradientLayer()

    override func viewDidLoad() {
        super.viewDidLoad()

        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestLocation()

        searchField.delegate = self

        forecastCollectionView.dataSource = self
        forecastCollectionView.register(ForecastCell.self,
                                        forCellWithReuseIdentifier: ForecastCell.reuseIdentifier)
        forecastCollectionView.backgroundColor = .clear
        forecastCollectionView.alwaysBounceVertical = true
        refreshControl.addTarget(self, action: #selector(refreshWeather), for: .valueChanged)
        forecastCollectionView.refreshControl = refreshControl

        setupBackgroundOverlay()
        setupSearchField()
        setupFavoriteControls()
        setupUnitControl()
        setupLoadingIndicator()
    }

    // Gives the search field a fully rounded (pill) shape with inset padding, since the
    // storyboard's default rounded-rect style only draws softly rounded corners.
    private func setupSearchField() {
        searchField.borderStyle = .none
        searchField.layer.masksToBounds = true

        // Horizontal padding so the text isn't flush against the rounded edges.
        let padding = CGFloat(14)
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: padding, height: 0))
        searchField.leftViewMode = .always
        searchField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: padding, height: 0))
        searchField.rightViewMode = .always
    }

    // Inserts the gradient overlay just above the background image and below the
    // content, so tinting it leaves the foreground labels readable.
    private func setupBackgroundOverlay() {
        backgroundOverlay.isUserInteractionEnabled = false
        // The per-condition gradient colours carry 0.6–0.8 alpha, which dimmed the
        // background image too much. Scaling the whole overlay down keeps the tint
        // while letting the background read noticeably brighter.
        backgroundOverlay.alpha = 0.5
        backgroundOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(backgroundOverlay, at: 1)
        NSLayoutConstraint.activate([
            backgroundOverlay.topAnchor.constraint(equalTo: view.topAnchor),
            backgroundOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backgroundOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backgroundOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        backgroundOverlay.layer.addSublayer(gradientLayer)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = backgroundOverlay.bounds
        // Keep the search field a pill as its laid-out height settles.
        searchField.layer.cornerRadius = searchField.bounds.height / 2
    }

    private func setupLoadingIndicator() {
        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)
        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    @IBAction func locationButtonPressed(_ sender: UIButton) {
        locationManager.requestLocation()
    }

    // Re-fetches the current city when the user pulls to refresh. With nothing yet
    // shown there's nothing to refresh, so just stop the control.
    @objc private func refreshWeather() {
        guard let city = currentCity else {
            refreshControl.endRefreshing()
            return
        }
        loadWeather(forCity: city)
    }

    // MARK: - Loading weather

    private func loadWeather(forCity city: String) {
        loadWeather(weather: { try await self.weatherManager.fetchWeather(forCity: city) },
                    forecast: { try await self.weatherManager.fetchForecast(forCity: city) })
    }

    private func loadWeather(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        loadWeather(weather: { try await self.weatherManager.fetchWeather(latitude: latitude, longitude: longitude) },
                    forecast: { try await self.weatherManager.fetchForecast(latitude: latitude, longitude: longitude) })
    }

    // Fetches current weather + forecast, cancelling any previous in-flight request.
    // Errors surface as an alert (unless the request was superseded/cancelled); the
    // forecast is best-effort so a forecast failure won't hide the weather.
    private func loadWeather(weather: @escaping () async throws -> WeatherModel,
                             forecast: @escaping () async throws -> [ForecastModel]) {
        loadTask?.cancel()
        loadingIndicator.startAnimating()
        loadTask = Task {
            do {
                let weather = try await weather()
                if Task.isCancelled { return }
                update(with: weather)
                let forecast = (try? await forecast()) ?? []
                if Task.isCancelled { return }
                update(forecast: forecast)
                loadingIndicator.stopAnimating()
                refreshControl.endRefreshing()
            } catch {
                // A cancelled request (superseded by a newer search) surfaces as an
                // error too. When cancelled, a newer request now owns the spinner, so
                // only alert and stop animating when this task wasn't cancelled.
                if !Task.isCancelled {
                    presentError(error)
                    loadingIndicator.stopAnimating()
                    refreshControl.endRefreshing()
                }
            }
        }
    }

    // MARK: - UI updates

    private func update(with weather: WeatherModel) {
        currentCity = weather.cityName
        hasLoadedWeather = true
        UserDefaults.standard.set(weather.cityName, forKey: lastCityKey)
        temperatureLabel.text = weather.temperatureString
        cityLabel.text = weather.cityName
        updateSaveButton()
        timeLabel.text = weather.localTimeString
        descriptionLabel.text = weather.descriptionString
        feelsLikeLabel.text = weather.feelsLikeString
        humidityLabel.text = weather.humidityString
        windLabel.text = weather.windString
        sunriseLabel.text = weather.sunriseString
        sunsetLabel.text = weather.sunsetString
        conditionImageView.image = UIImage(systemName: weather.weatherIconName)
        weatherStateLabel.text = weather.weatherStateString
        unitLabel.text = weather.unitSymbol
        updateBackground(for: weather)
    }

    // Tints the background gradient based on the weather condition and day/night.
    private func updateBackground(for weather: WeatherModel) {
        let colors = backgroundColors(for: weather.id, isDay: weather.isDaytime)
        gradientLayer.colors = colors.map { $0.cgColor }
    }

    private func backgroundColors(for id: Int, isDay: Bool) -> [UIColor] {
        switch id {
        case 200..<300: // Thunderstorm
            return [UIColor(red: 0.20, green: 0.22, blue: 0.30, alpha: 0.75),
                    UIColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 0.75)]
        case 300..<600: // Drizzle + rain
            return [UIColor(red: 0.30, green: 0.40, blue: 0.52, alpha: 0.70),
                    UIColor(red: 0.16, green: 0.22, blue: 0.30, alpha: 0.70)]
        case 600..<700: // Snow
            return [UIColor(red: 0.80, green: 0.85, blue: 0.92, alpha: 0.60),
                    UIColor(red: 0.55, green: 0.62, blue: 0.72, alpha: 0.60)]
        case 700..<800: // Fog / mist
            return [UIColor(red: 0.62, green: 0.64, blue: 0.66, alpha: 0.60),
                    UIColor(red: 0.42, green: 0.44, blue: 0.47, alpha: 0.60)]
        case 800: // Clear
            return isDay
                ? [UIColor(red: 0.35, green: 0.62, blue: 0.92, alpha: 0.60),
                   UIColor(red: 0.16, green: 0.40, blue: 0.70, alpha: 0.60)]
                : [UIColor(red: 0.09, green: 0.13, blue: 0.28, alpha: 0.80),
                   UIColor(red: 0.03, green: 0.05, blue: 0.12, alpha: 0.80)]
        default: // Clouds (801..<900)
            return isDay
                ? [UIColor(red: 0.52, green: 0.60, blue: 0.70, alpha: 0.60),
                   UIColor(red: 0.34, green: 0.42, blue: 0.52, alpha: 0.60)]
                : [UIColor(red: 0.18, green: 0.22, blue: 0.30, alpha: 0.75),
                   UIColor(red: 0.08, green: 0.11, blue: 0.16, alpha: 0.75)]
        }
    }

    private func update(forecast: [ForecastModel]) {
        self.forecast = forecast
        forecastCollectionView.reloadData()
    }

    private func presentError(_ error: Error) {
        // A missing city is a routine "no match" rather than a failure, so surface it as a
        // brief, non-blocking tip card instead of a modal alert.
        if case WeatherError.cityNotFound = error {
            showTipCard(message: "No such place found. Check the spelling and try again.")
            return
        }
        let message = (error as? WeatherError)?.errorDescription
            ?? "Something went wrong. Please try again."
        let alert = UIAlertController(title: "Couldn't load weather",
                                      message: message,
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    // MARK: - Tip card

    // Dismisses an on-screen tip card so a new one doesn't stack on top of it.
    private func dismissTipCard() {
        tipCardDismissWork?.cancel()
        tipCardDismissWork = nil
        tipCard?.removeFromSuperview()
        tipCard = nil
    }

    // Animates the current tip card out when its close button is tapped.
    @objc private func tipCardCloseTapped() {
        guard let card = tipCard else { return }
        tipCardDismissWork?.cancel()
        tipCardDismissWork = nil
        UIView.animate(withDuration: 0.3, animations: {
            card.transform = CGAffineTransform(translationX: 0, y: 80)
            card.alpha = 0
        }) { _ in
            if self.tipCard === card { self.dismissTipCard() }
        }
    }

    // Slides a rounded card up from the bottom with a short message, then auto-dismisses
    // after a few seconds. Replaces any card already showing.
    private func showTipCard(message: String) {
        dismissTipCard()

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        card.layer.cornerRadius = 14
        card.layer.masksToBounds = true

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = message
        label.textColor = .white
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.numberOfLines = 0
        label.textAlignment = .center
        card.addSubview(label)

        // Close button in the top-right so the card can be dismissed before it times out.
        let closeButton = UIButton(type: .system)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        let smallConfig = UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: smallConfig), for: .normal)
        closeButton.tintColor = .white
        closeButton.addTarget(self, action: #selector(tipCardCloseTapped), for: .touchUpInside)
        card.addSubview(closeButton)

        view.addSubview(card)
        tipCard = card

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            closeButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            closeButton.widthAnchor.constraint(equalToConstant: 22),
            closeButton.heightAnchor.constraint(equalToConstant: 22),
            label.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -8),
            card.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])

        // Animate up from just below its resting position.
        card.transform = CGAffineTransform(translationX: 0, y: 80)
        card.alpha = 0
        UIView.animate(withDuration: 0.3, delay: 0, options: .curveEaseOut) {
            card.transform = .identity
            card.alpha = 1
        }

        let work = DispatchWorkItem { [weak self] in
            guard let self, self.tipCard === card else { return }
            UIView.animate(withDuration: 0.3, animations: {
                card.transform = CGAffineTransform(translationX: 0, y: 80)
                card.alpha = 0
            }) { _ in
                if self.tipCard === card { self.dismissTipCard() }
            }
        }
        tipCardDismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    // MARK: - Unit toggle

    // Inserts the °C/°F control just below the search row and seeds it from the
    // stored preference so the UI matches what the next fetch will request.
    private func setupUnitControl() {
        unitControl.selectedSegmentIndex = UnitPreference.current == .metric ? 0 : 1
        unitControl.addTarget(self, action: #selector(unitChanged), for: .valueChanged)
        unitLabel.text = UnitPreference.current.temperatureSymbol

        guard let searchRow = searchField.superview,
              let mainStack = searchRow.superview as? UIStackView,
              let index = mainStack.arrangedSubviews.firstIndex(of: searchRow) else { return }
        mainStack.insertArrangedSubview(unitControl, at: index + 1)
    }

    @objc private func unitChanged() {
        UnitPreference.current = unitControl.selectedSegmentIndex == 0 ? .metric : .imperial
        unitLabel.text = UnitPreference.current.temperatureSymbol
        // Re-fetch so the displayed values reflect the newly chosen units.
        if let city = currentCity { loadWeather(forCity: city) }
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
        if let cityName = textField.text, !cityName.isEmpty {
            loadWeather(forCity: cityName)
        }
        searchField.text = ""
    }
}

//MARK: - FavoritesViewControllerDelegate
extension WeatherViewController: FavoritesViewControllerDelegate {
    func favoritesViewController(_ controller: FavoritesViewController, didSelectCity city: String) {
        loadWeather(forCity: city)
    }
}

//MARK: - CLLocationManagerDelegate
extension WeatherViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let location = locations.last {
            locationManager.stopUpdatingLocation()
            loadWeather(latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        print(error)
        loadLastCityIfNeeded()
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        switch status {
        case .denied, .restricted:
            loadLastCityIfNeeded()
        default:
            break
        }
    }

    // Falls back to the last-viewed city if we haven't yet shown any weather.
    private func loadLastCityIfNeeded() {
        guard !hasLoadedWeather,
              let city = UserDefaults.standard.string(forKey: lastCityKey) else { return }
        loadWeather(forCity: city)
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
