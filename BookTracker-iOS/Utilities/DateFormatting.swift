import Foundation

extension Date {
    /// "12 Mar", farklı yıldaysa "12 Mar 2024"
    var shortTurkishText: String {
        let isThisYear = Calendar.current.isDate(self, equalTo: Date(), toGranularity: .year)
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        return formatted((isThisYear ? style : style.year()).locale(Constants.locale))
    }

    var longTurkishText: String {
        formatted(.dateTime.day().month(.wide).year().locale(Constants.locale))
    }
}
