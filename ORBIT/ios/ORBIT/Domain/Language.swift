import Foundation

enum OrbitLanguage: String, CaseIterable {
    case spanish = "es-AR"
    case english = "en"
    var name: String { self == .spanish ? "Español (Argentina)" : "English" }
}

enum L10n {
    static var language: OrbitLanguage {
        get { OrbitLanguage(rawValue: UserDefaults.standard.string(forKey: "orbit.language") ?? "") ?? .spanish }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "orbit.language") }
    }

    static func text(_ key: String) -> String {
        let bundle = Bundle.main.path(forResource: language.rawValue, ofType: "lproj")
            .flatMap { Bundle(path: $0) } ?? .main
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: Locale(identifier: language.rawValue), arguments: arguments)
    }
}

