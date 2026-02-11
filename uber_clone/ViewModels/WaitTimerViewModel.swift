//
//  WaitTimerViewModel.swift
//  uber_clone
//
//  Created by Zhibek Yessilzhan on 11.02.2026.
//

import Foundation

@MainActor
final class WaitTimerViewModel: ObservableObject {
    @Published private(set) var isArrived: Bool = false

    /// Free waiting window
    private let freeSecondsTotal = 3 * 60

    @Published private(set) var elapsedSeconds: Int = 0
    private var timer: Timer?

    var remainingFreeSeconds: Int {
        max(0, freeSecondsTotal - elapsedSeconds)
    }

    var paidWaitSeconds: Int {
        max(0, elapsedSeconds - freeSecondsTotal)
    }

    func markArrived() {
        guard isArrived == false else { return }
        isArrived = true
        elapsedSeconds = 0
        start()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.elapsedSeconds += 1
        }
    }
}
