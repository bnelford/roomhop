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
    func makeUIViewController(context: Context) -> ScheduleViewController { ScheduleViewController() }
    func updateUIViewController(_ controller: ScheduleViewController, context: Context) {}
}
