import Foundation

/// Traduit un `PreferenceSpec` en commandes concrètes.
///
/// Tout passe par `/usr/bin/defaults` et `/usr/bin/killall`, avec des arguments
/// structurés — jamais de chaîne shell. Les deux binaires sont gelés par le
/// planificateur au même titre que n'importe quelle autre commande.
enum PreferenceCommandFactory {
    static let defaultsPath = "/usr/bin/defaults"
    static let killallPath = "/usr/bin/killall"

    /// Commande d'écriture du réglage. Son échec fait échouer l'action.
    static func writeCommand(for spec: PreferenceSpec, option: PreferenceOption) -> CommandSpec {
        CommandSpec(
            [defaultsPath],
            arguments: ["write", spec.domain, spec.key] + option.value.defaultsArguments,
            preview: spec.writePreview(for: option)
        )
    }

    /// Commandes de relance. Leur échec est toléré : `killall` renvoie un code
    /// non nul quand le processus visé n'est simplement pas en cours d'exécution,
    /// ce qui n'est pas une erreur du point de vue de l'utilisateur.
    static func relaunchCommands(for spec: PreferenceSpec) -> [CommandSpec] {
        spec.relaunch.map { process in
            CommandSpec(
                [killallPath],
                arguments: [process],
                preview: "/usr/bin/killall \(process)"
            )
        }
    }

    /// Lecture de l'état courant, pour afficher la position réelle de
    /// l'interrupteur. `defaults read` sort en erreur quand la clé est absente :
    /// l'appelant retombe alors sur `fallbackOptionID`.
    static func readCommand(for spec: PreferenceSpec) -> CommandSpec {
        CommandSpec(
            [defaultsPath],
            arguments: ["read", spec.domain, spec.key],
            preview: spec.readPreview
        )
    }

    /// Toutes les commandes d'une application de réglage, dans l'ordre.
    static func applyCommands(for spec: PreferenceSpec, option: PreferenceOption) -> [CommandSpec] {
        [writeCommand(for: spec, option: option)] + relaunchCommands(for: spec)
    }
}
