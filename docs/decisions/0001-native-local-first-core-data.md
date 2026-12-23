# 0001: Core Data with a later switch to NSPersistentCloudKitContainer

The store starts as `NSPersistentContainer` with history tracking and a CloudKit-compatible
model. M2 changes the container class and adds the entitlement. Enabling the CloudKit
container now would require a paid developer account to sign. SwiftData was not chosen:
the specification asks for Core Data, which also gives finer control of migrations.
