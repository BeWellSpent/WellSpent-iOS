import Foundation

/// The captions for a bank link paused or disconnected because its owner stopped using the app (#141).
nonisolated enum PlaidInactivityText {
    static func paused(owner: String, since: Date, locale: Locale = AppLanguageStore.currentLocale) -> String {
        let date = since.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        return String(localized: "\(owner) hasn't used WellSpent since \(date), so syncing is paused. It resumes when they're back; after 60 days the link is disconnected.",
                      bundle: AppLanguageStore.currentBundle, locale: locale)
    }

    static func disconnected(at: Date, locale: Locale = AppLanguageStore.currentLocale) -> String {
        let date = at.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale))
        return String(localized: "Disconnected \(date) after 60 days without using WellSpent. Nothing imported was lost.",
                      bundle: AppLanguageStore.currentBundle, locale: locale)
    }
}
