import Foundation
import UIKit
import BackgroundTasks

/// Schedules periodic repository pulls:
///  - Foreground: Timer while app is active (configurable interval)
///  - Background: BGAppRefreshTask (iOS decides exact timing)
@MainActor
final class AutoUpdater: ObservableObject {
    static let shared = AutoUpdater()
    static let taskID = "com.mangaapp.refresh"
    static let intervalKey = "syncIntervalMinutes"

    @Published var intervalMinutes: Int {
        didSet { UserDefaults.standard.set(intervalMinutes, forKey: Self.intervalKey); rescheduleForeground() }
    }

    private var timer: Timer?

    init() {
        intervalMinutes = UserDefaults.standard.object(forKey: Self.intervalKey) as? Int ?? 60
        registerBackgroundTask()
    }

    var intervalText: String {
        intervalMinutes < 60 ? "\(intervalMinutes)m" : "\(intervalMinutes / 60)h"
    }

    // MARK: Foreground timer
    func start() { rescheduleForeground() }

    func stop() { timer?.invalidate(); timer = nil }

    private func rescheduleForeground() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(intervalMinutes * 60), repeats: true) { _ in
            Task { @MainActor in await RepoStore.shared.scheduledSync() }
        }
    }

    // MARK: Background refresh
    func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            Task { @MainActor in
                await RepoStore.shared.scheduledSync()
                task.setTaskCompleted(success: true)
                self.scheduleBackground()
            }
        }
    }

    func scheduleBackground() {
        let req = BGAppRefreshTaskRequest(identifier: Self.taskID)
        req.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(intervalMinutes * 60))
        try? BGTaskScheduler.shared.submit(req)
    }

    func appDidEnterBackground() { scheduleBackground() }
}
