import CoreData

/// Owns the Core Data stack.
///
/// A store that fails to open is never deleted or recreated: the error is
/// reported and the files are left exactly as they were for recovery.
struct PersistenceController {
    enum Location {
        case standard
        case file(URL)
        case inMemory
    }

    /// Loaded once: loading the same model twice makes Core Data entity lookup ambiguous.
    private static let model: NSManagedObjectModel = {
        guard let url = Bundle.main.url(forResource: "AnoLife", withExtension: "momd"),
              let model = NSManagedObjectModel(contentsOf: url) else {
            fatalError("The data model is missing from the app bundle.")
        }
        return model
    }()

    let container: NSPersistentContainer

    init(location: Location = .standard) throws {
        container = NSPersistentContainer(name: "AnoLife", managedObjectModel: Self.model)
        guard let description = container.persistentStoreDescriptions.first else {
            throw CocoaError(.persistentStoreOpen)
        }
        switch location {
        case .standard: break
        case .file(let url): description.url = url
        case .inMemory:
            description.url = URL(fileURLWithPath: "/dev/null")
        }
        description.shouldAddStoreAsynchronously = false
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        // History tracking is required later by CloudKit sync.
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(
            FileProtectionType.completeUntilFirstUserAuthentication as NSObject,
            forKey: NSPersistentStoreFileProtectionKey
        )

        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergePolicy(merge: .mergeByPropertyObjectTrumpMergePolicyType)
    }
}
