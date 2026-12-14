# Budget

App macOS native (Swift / SwiftUI / SwiftData) de suivi d'opérations bancaires. Voir @README.md.

## Règles du projet (source de vérité : `.cursor/`)

Ces règles s'appliquent à tout code écrit ici, qu'il soit généré avec Cursor ou Claude Code.

- Architecture, placement des fichiers, nommage, MVVM : @.cursor/rules/code-architecture.md
- Revue et bonnes pratiques SwiftUI : lire `.cursor/skills/SKILL.md`, puis uniquement les fichiers de `.cursor/skills/references/` pertinents (api, views, data, navigation, design, accessibility, performance, swift, hygiene).

Avant d'écrire ou de modifier du Swift, relire la règle d'architecture ; après, appliquer la checklist du skill `swiftui-pro` sur le code touché.

## Importeurs bancaires

Un importeur par banque dans `Core/Import/<Banque>/`, conforme à `BankStatementImporter`.
