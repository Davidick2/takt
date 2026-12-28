import HealthKit
import Foundation

// WCSession is the durable channel. Mirrored events carry the same UUID.
final class Mirror: NSObject, HKWorkoutSessionDelegate {
    private var current: HKWorkoutSession?
    private let store = HKHealthStore()
    var receive: ((Data)->Void)?
    var failure: ((String)->Void)?
    #if os(iOS)
    func listen() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        store.workoutSessionMirroringStartHandler = { [weak self] session in
            DispatchQueue.main.async {
                self?.current = session
                session.delegate = self
            }
        }
    }
    #else
    private var opening = false
    private var wantsSession = false
    func follow(active: Bool, paused: Bool) {
        wantsSession = active
        guard active else { current?.end(); current = nil; return }
        if let current {
            if paused && current.state == .running { current.pause() }
            if !paused && current.state == .paused { current.resume() }
            return
        }
        guard !opening, HKHealthStore.isHealthDataAvailable() else { return }
        opening = true
        Task { @MainActor in
            defer { opening = false }
            do {
                let t = HKObjectType.workoutType()
                try await store.requestAuthorization(toShare:[t],read:[HKQuantityType(.heartRate),HKQuantityType(.activeEnergyBurned)])
                guard wantsSession else { return }
                guard store.authorizationStatus(for:t) == .sharingAuthorized else {
                    failure?("Немає дозволу Здоров’я"); return
                }
                let c = HKWorkoutConfiguration()
                c.activityType = .traditionalStrengthTraining; c.locationType = .indoor
                let session = try HKWorkoutSession(healthStore:store,configuration:c)
                session.delegate = self; current = session
                session.startActivity(with:.now)
                if paused { session.pause() }
                session.startMirroringToCompanionDevice { [weak self] success,_ in
                    if !success { DispatchQueue.main.async { self?.failure?("Очікування iPhone") } }
                }
            } catch { failure?(error.localizedDescription) }
        }
    }
    func send(_ data: Data) {
        current?.sendToRemoteWorkoutSession(data:data) { _,_ in }
    }
    #endif
    func workoutSession(_ workoutSession: HKWorkoutSession,didChangeTo toState: HKWorkoutSessionState,from fromState: HKWorkoutSessionState,date: Date) {
        if toState == .ended { DispatchQueue.main.async { if self.current === workoutSession { self.current = nil } } }
    }
    func workoutSession(_ workoutSession: HKWorkoutSession,didFailWithError error: Error) {
        DispatchQueue.main.async { self.failure?(error.localizedDescription) }
    }
    func workoutSession(_ workoutSession: HKWorkoutSession,didReceiveDataFromRemoteWorkoutSession data: [Data]) {
        DispatchQueue.main.async { data.forEach { self.receive?($0) } }
    }
}
