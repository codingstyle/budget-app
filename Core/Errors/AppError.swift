import Foundation

enum AppError: LocalizedError {
    case persistenceUnavailable
    case householdMissing
    case importFailed(String)
    case invalidSpreadsheet
    case invalidPDF
    case accountNotFound(lastFour: String)
    case sharingUnavailable
    case sharingFailed(String)

    var errorDescription: String? {
        switch self {
        case .persistenceUnavailable:
            "La base locale n’a pas pu être ouverte."
        case .householdMissing:
            "Aucun foyer n’est disponible."
        case .importFailed(let message):
            message
        case .invalidSpreadsheet:
            "Le fichier n’est pas un relevé BNP Paribas, Crédit Agricole ou LCL reconnu."
        case .invalidPDF:
            "Le fichier PDF n’a pas pu être lu."
        case .accountNotFound(let lastFour):
            "Aucun compte ne correspond aux chiffres \(lastFour)."
        case .sharingUnavailable:
            "Le partage iCloud n’est pas disponible sur cet appareil."
        case .sharingFailed(let message):
            message
        }
    }
}
