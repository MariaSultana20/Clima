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
        // A translucent card keeps each day legible against the tinted gradient
        // background, which otherwise blended with the forecast's colours.
        contentView.backgroundColor = UIColor.black.withAlphaComponent(0.25)
        contentView.layer.cornerRadius = 12
        contentView.layer.masksToBounds = true

        dayLabel.font = .systemFont(ofSize: 15)
        dayLabel.textAlignment = .center
        dayLabel.textColor = .white

        iconImageView.contentMode = .scaleAspectFit
        iconImageView.tintColor = .white

        temperatureLabel.font = .boldSystemFont(ofSize: 16)
        temperatureLabel.textAlignment = .center
        temperatureLabel.textColor = .white

        let stack = UIStackView(arrangedSubviews: [dayLabel, iconImageView, temperatureLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        // Inset the content so it sits comfortably inside the card.
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8),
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
