//
//  Location.ViewModel.swift
//  DebugSwift
//
//  Created by Matheus Gois on 19/12/23.
//

import CoreLocation
import Foundation

final class LocationViewModel: NSObject {
    var selectedIndex: Int = LocationToolkit.shared.indexSaved

    var hasSelectedLocation: Bool {
        LocationToolkit.shared.simulatedLocation != nil
    }

    var locations: [PresetLocation] {
        LocationToolkit.shared.presetLocations
    }

    var customDescription: String? {
        guard customSelected else { return nil }
        return coordinateString(with: LocationToolkit.shared.simulatedLocation)
    }

    var customSelected: Bool {
        guard LocationToolkit.shared.simulatedLocation != nil else { return false }
        return LocationToolkit.shared.indexSaved == -1
    }

    func resetLocation() {
        LocationToolkit.shared.simulatedLocation = nil
        selectedIndex = -1
    }

    func coordinateSummary(for location: PresetLocation) -> String {
        let latitude = abs(location.latitude)
        let latitudeDirection = location.latitude >= 0 ? "N" : "S"
        let longitude = abs(location.longitude)
        let longitudeDirection = location.longitude >= 0 ? "E" : "W"
        return String(
            format: "%.4f° %@ · %.4f° %@",
            latitude,
            latitudeDirection,
            longitude,
            longitudeDirection
        )
    }

    func coordinateString(with location: CLLocation?) -> String {
        guard let coordinate = location?.coordinate else { return "" }
        let latitudeDegreesMinutesSeconds = degreesMinutesSeconds(with: coordinate.latitude)
        let latitudeDirectionLetter = coordinate.latitude >= 0 ? "N" : "S"

        let longitudeDegreesMinutesSeconds = degreesMinutesSeconds(with: coordinate.longitude)
        let longitudeDirectionLetter = coordinate.longitude >= 0 ? "E" : "W"

        return String(format: "%@%@, %@%@", latitudeDegreesMinutesSeconds, latitudeDirectionLetter, longitudeDegreesMinutesSeconds, longitudeDirectionLetter)
    }

    func degreesMinutesSeconds(with coordinate: CLLocationDegrees) -> String {
        let seconds = Int(coordinate * 3600)
        let degrees = seconds / 3600
        var remainingSeconds = abs(seconds % 3600)
        let minutes = remainingSeconds / 60
        remainingSeconds %= 60
        return String(format: "%d°%d'%d\"", abs(degrees), minutes, remainingSeconds)
    }
}
