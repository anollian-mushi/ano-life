import SwiftUI

struct StoreUnavailableView: View {
    let error: Error

    var body: some View {
        ContentUnavailableView {
            Label("Your data could not be opened", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Nothing has been deleted. Close AnoLife and open it again. If this keeps happening, do not delete the app, because that would remove your data.")
            Text(error.localizedDescription).font(.footnote)
        }
    }
}
