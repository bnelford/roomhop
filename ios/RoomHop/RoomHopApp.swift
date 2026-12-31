import SwiftUI

@main
struct RoomHopApp: App {
    var body: some Scene {
        WindowGroup {
            ScheduleView().ignoresSafeArea()
        }
    }
}

private struct ScheduleView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ScheduleViewController {
        #if DEBUG
        // RoomHopUITests names an empty folder, so every run is a first launch.
        if let folder = ProcessInfo.processInfo.environment["ROOMHOP_TEST_FOLDER"] {
            return ScheduleViewController(store: PageStore(directory: .temporaryDirectory.appendingPathComponent(folder)))
        }
        #endif
        return ScheduleViewController()
    }

    func updateUIViewController(_ controller: ScheduleViewController, context: Context) {}
}
