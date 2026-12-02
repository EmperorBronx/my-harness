import CoreData
import Foundation
import SwiftData

/// Ouverture du magasin sur disque avec sauvegarde, restauration et echec explicite (F-22).
///
/// Regles :
/// - avant toute ouverture d'un magasin existant qui n'est pas (ou pas prouve) au schema courant, copie complete du magasin ;
///   si la copie echoue, AUCUNE migration n'est tentee (`.backupFailed`) ;
/// - si l'ouverture/migration echoue, le magasin est restaure a l'identique (`.migrationFailed(restored:)`) ;
/// - jamais de recreation silencieuse d'un magasin vide : un magasin illisible reste en place et l'erreur est levee.
enum StoreOpener {
    /// Nombre de sauvegardes conservees (les plus recentes).
    static let retainedBackups = 3

    /// Ouvre le magasin du schema courant. `openContainer` est injectable pour simuler une migration qui echoue.
    static func open(
        storeURL: URL,
        fileManager: FileManager = .default,
        openContainer: (URL) throws -> ModelContainer = Self.openCurrent
    ) throws(HubCoreError) -> ModelContainer {
        let existed = fileManager.fileExists(atPath: storeURL.path)
        var backup: StoreBackup?
        if existed, needsMigrationBackup(storeURL, fileManager: fileManager) {
            do { backup = try StoreBackup.create(for: storeURL, fileManager: fileManager) } catch { throw .backupFailed }
        }
        do {
            let container = try openContainer(storeURL)
            writeMarker(for: storeURL)
            if backup != nil { StoreBackup.prune(for: storeURL, keeping: retainedBackups, fileManager: fileManager) }
            return container
        } catch {
            guard let backup else { throw .storeUnavailable }
            do {
                try backup.restore()
            } catch {
                throw .migrationFailed(restored: false)
            }
            throw .migrationFailed(restored: true)
        }
    }

    static func openCurrent(_ storeURL: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: HubSchemaV3.self)
        let configuration = HubCoreServices.makeConfiguration(schema: schema, storeURL: storeURL, inMemory: false)
        return try ModelContainer(for: schema, migrationPlan: HubMigrationPlan.self, configurations: [configuration])
    }

    // MARK: Detection de la version du magasin

    /// Entites que doit contenir un magasin du schema courant (les plus recentes suffisent a distinguer V3 de V1/V2).
    static let currentEntityNames: Set<String> = ["ProjectEntity", "ProjectConsentEntity"]

    static func markerURL(for storeURL: URL) -> URL {
        storeURL.deletingLastPathComponent().appending(path: storeURL.lastPathComponent + ".hubschema")
    }

    private static var currentVersionString: String {
        let v = HubSchemaV3.versionIdentifier
        return "\(v.major).\(v.minor).\(v.patch)"
    }

    /// Sauvegarde necessaire des que le magasin n'est pas PROUVE au schema courant : repere ecrit apres une ouverture reussie
    /// ET entites reelles du magasin (metadonnees Core Data). Illisible = sauvegarde (principe de precaution).
    static func needsMigrationBackup(_ storeURL: URL, fileManager: FileManager) -> Bool {
        let marker = try? String(contentsOf: markerURL(for: storeURL), encoding: .utf8)
        guard marker?.trimmingCharacters(in: .whitespacesAndNewlines) == currentVersionString else { return true }
        guard let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(ofType: NSSQLiteStoreType, at: storeURL),
              let hashes = metadata[NSStoreModelVersionHashesKey] as? [String: Any] else { return true }
        return !currentEntityNames.isSubset(of: Set(hashes.keys))
    }

    private static func writeMarker(for storeURL: URL) {
        // Echec sans consequence : au pire une sauvegarde supplementaire au prochain lancement.
        try? currentVersionString.write(to: markerURL(for: storeURL), atomically: true, encoding: .utf8)
    }
}

/// Copie complete d'un magasin SQLite (fichier principal, journal WAL, memoire partagee, dossier de support).
struct StoreBackup {
    let storeURL: URL
    let directory: URL
    let fileManager: FileManager

    static func backupsRoot(for storeURL: URL) -> URL {
        storeURL.deletingLastPathComponent().appending(path: storeURL.lastPathComponent + ".backups", directoryHint: .isDirectory)
    }

    /// Fichiers du magasin : nom exact, `-wal`, `-shm`, et le dossier cache `.<nom sans extension>_SUPPORT`.
    static func members(of storeURL: URL, fileManager: FileManager) -> [URL] {
        let directory = storeURL.deletingLastPathComponent()
        let name = storeURL.lastPathComponent
        let stem = storeURL.deletingPathExtension().lastPathComponent
        let candidates = [name, name + "-wal", name + "-shm", ".\(stem)_SUPPORT"]
        return candidates.map { directory.appending(path: $0) }.filter { fileManager.fileExists(atPath: $0.path) }
    }

    static func create(for storeURL: URL, fileManager: FileManager) throws -> StoreBackup {
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let directory = backupsRoot(for: storeURL).appending(path: "\(stamp)-\(UUID().uuidString.prefix(8))", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        for member in members(of: storeURL, fileManager: fileManager) {
            try fileManager.copyItem(at: member, to: directory.appending(path: member.lastPathComponent))
        }
        guard fileManager.fileExists(atPath: directory.appending(path: storeURL.lastPathComponent).path) else { throw CocoaError(.fileNoSuchFile) }
        return StoreBackup(storeURL: storeURL, directory: directory, fileManager: fileManager)
    }

    /// Remplace les fichiers courants par la copie. Les fichiers courants ne sont supprimes qu'apres verification de la copie.
    func restore() throws {
        let saved = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        guard saved.contains(where: { $0.lastPathComponent == storeURL.lastPathComponent }) else { throw CocoaError(.fileNoSuchFile) }
        for member in Self.members(of: storeURL, fileManager: fileManager) { try fileManager.removeItem(at: member) }
        let parent = storeURL.deletingLastPathComponent()
        for file in saved { try fileManager.copyItem(at: file, to: parent.appending(path: file.lastPathComponent)) }
    }

    /// Supprime TOUTES les sauvegardes d'avant migration (elles contiennent les conversations en clair : a purger avec « tout effacer »,
    /// SECURITE-REVUE-PROJETS §4bis point 1). `true` si plus rien n'existe sous `<magasin>.backups`.
    @discardableResult
    static func purgeAll(for storeURL: URL, fileManager: FileManager) -> Bool {
        let root = backupsRoot(for: storeURL)
        guard fileManager.fileExists(atPath: root.path) else { return true }
        do { try fileManager.removeItem(at: root) } catch { return false }
        return !fileManager.fileExists(atPath: root.path)
    }

    static func prune(for storeURL: URL, keeping count: Int, fileManager: FileManager) {
        let root = backupsRoot(for: storeURL)
        guard let all = try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        for old in all.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(count) {
            try? fileManager.removeItem(at: old)
        }
    }
}
