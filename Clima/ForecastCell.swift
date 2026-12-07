//
//  ForecastCell.swift
//  Clima
//
//  Created by Maria Sultana on 12/8/26.
//  Copyright © 2026 App Brewery. All rights reserved.
//

import UIKit

// A single day in the horizontal forecast strip: weekday, condition icon, temperature.
// Its subviews are built in code so the storyboard collection view needs no prototype cell.
class ForecastCell: UICollectionViewCell {
    static let reuseIdentifier = "ForecastCell"

    private let dayLabel = UILabel()
    private let iconImageView = UIImageView()
    private let temperatureLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        dayLabel.font = .systemFont(ofSize: 15)
        dayLabel.textAlignment = .center
        dayLabel.textColor = UIColor(named: "weatherColor")

        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = UIColor(named: "weatherColor")

        temperatureLabel.font = .boldSystemFont(ofSize: 16)
        temperatureLabel.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [dayLabel, iconImageView, temperatureLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 40),
            iconImageView.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    func configure(with model: ForecastModel) {
        dayLabel.text = model.dayString
        iconImageView.image = UIImage(systemName: model.iconName)
        temperatureLabel.text = model.temperatureString
    }
}
