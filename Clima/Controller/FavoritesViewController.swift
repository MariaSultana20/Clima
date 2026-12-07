//
//  FavoritesViewController.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import UIKit

protocol FavoritesViewControllerDelegate: AnyObject {
    func favoritesViewController(_ controller: FavoritesViewController, didSelectCity city: String)
}

// A modally-presented list of the user's saved cities. Tapping a row asks the
// delegate to load that city; swipe-to-delete removes it from the store.
class FavoritesViewController: UITableViewController {
    weak var delegate: FavoritesViewControllerDelegate?

    private let store = FavoritesStore()
    private var cities: [String] = []
    private let cellIdentifier = "FavoriteCityCell"

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Favourites"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellIdentifier)
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done,
                                                           target: self,
                                                           action: #selector(donePressed))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        cities = store.load()
        tableView.reloadData()
    }

    @objc private func donePressed() {
        dismiss(animated: true)
    }

    // MARK: - Table view data source

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        cities.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier, for: indexPath)
        cell.textLabel?.text = cities[indexPath.row]
        return cell
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        true
    }

    override func tableView(_ tableView: UITableView,
                            commit editingStyle: UITableViewCell.EditingStyle,
                            forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        store.remove(cities[indexPath.row])
        cities.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
    }

    // MARK: - Table view delegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let city = cities[indexPath.row]
        dismiss(animated: true) {
            self.delegate?.favoritesViewController(self, didSelectCity: city)
        }
    }
}
