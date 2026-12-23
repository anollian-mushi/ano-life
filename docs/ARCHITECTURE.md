# Architecture

## Layers

    Views (SwiftUI)          ios/AnoLife/Features, Core/DesignSystem
    Stores (writes)          e.g. TaskStore
    Persistence              Core/Database (Core Data)
    Domain logic             ios/AnoCore (Swift package, Foundation only)

`AnoCore` holds rules that need no Apple UI framework: validation, ordering, summaries,
and later money arithmetic and review scheduling. It is tested on any machine.

Views read with `@FetchRequest`, which keeps them current with the store. All writes go
through a store type that validates, saves and rolls back on failure. A view model is
added only where a screen has state worth testing apart from the view.

## Module boundaries

One folder per feature under `Features/`. A feature may use `Core/` and `AnoCore`, not
another feature's internals. Unbuilt modules show `RoadmapView`, never sample data.

## Data flow

    user action → Store → AnoCore validation → context.save()
                                                  ↓
                          @FetchRequest → View → AnoCore summaries

## Personal use and later commercial use

Personal only: the on-device store and the private CloudKit database. A commercial,
multi-user service would need accounts, server-side records and access control; a
personal CloudKit container is not a substitute. Domain logic in `AnoCore` carries over.
TMDB use would also need a commercial agreement.

## Dependencies

No third-party packages.
