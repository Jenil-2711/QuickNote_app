import Foundation

/// What the leaves and the small plants in the room look like. The names are part of the files
/// Resources/season_<name>_…, made by scripts/generate_seasons.py.
enum Season: String, CaseIterable, Identifiable {
    case spring, summer, monsoon, autumn, winter

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .spring:  return "camera.macro"
        case .summer:  return "sun.max"
        case .monsoon: return "cloud.rain"
        case .autumn:  return "leaf"
        case .winter:  return "snowflake"
        }
    }

    /// The calendar of the seasons where you are.
    enum Calendar: Equatable {
        case north, south, monsoon

        /// The time zone of the Mac is enough: it follows you when you travel, needs no permission and no
        /// internet, and says only roughly where you are.
        init(timeZone: String) {
            let south = ["Australia/", "Antarctica/", "America/Argentina/", "America/Buenos_Aires", "America/Sao_Paulo", "America/Santiago",
                         "America/Montevideo", "America/Asuncion", "America/La_Paz", "America/Lima", "America/Campo_Grande", "America/Cuiaba",
                         "America/Bahia", "America/Punta_Arenas", "Africa/Johannesburg", "Africa/Harare", "Africa/Maputo", "Africa/Windhoek",
                         "Africa/Gaborone", "Africa/Lusaka", "Africa/Maseru", "Africa/Mbabane", "Africa/Blantyre", "Indian/Antananarivo",
                         "Indian/Mauritius", "Indian/Reunion", "Pacific/Auckland", "Pacific/Chatham", "Pacific/Fiji", "Pacific/Tongatapu",
                         "Pacific/Noumea", "Atlantic/Stanley"]
            let monsoon = ["Asia/Kolkata", "Asia/Calcutta", "Asia/Dhaka", "Asia/Dacca", "Asia/Kathmandu", "Asia/Katmandu", "Asia/Thimphu",
                           "Asia/Thimbu", "Asia/Colombo", "Asia/Karachi", "Indian/Maldives"]
            self = monsoon.contains(timeZone) ? .monsoon : south.contains { timeZone.hasPrefix($0) } ? .south : .north
        }

        /// `month` runs from 1 to 12.
        func season(inMonth month: Int) -> Season {
            switch self {
            case .north:
                return [.winter, .winter, .spring, .spring, .spring, .summer, .summer, .summer, .autumn, .autumn, .autumn, .winter][(month - 1) % 12]
            case .south:
                return Self.north.season(inMonth: (month + 5) % 12 + 1)
            case .monsoon:
                return [.winter, .spring, .spring, .summer, .summer, .summer, .monsoon, .monsoon, .monsoon, .autumn, .autumn, .winter][(month - 1) % 12]
            }
        }
    }

    static func now(_ date: Date, timeZone: TimeZone = .current) -> Season {
        var days = Foundation.Calendar(identifier: .gregorian)
        days.timeZone = timeZone
        return Calendar(timeZone: timeZone.identifier).season(inMonth: days.component(.month, from: date))
    }
}
