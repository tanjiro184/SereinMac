import Foundation
import LocalAuthentication

struct DeviceOwnerAuthenticator {
    func authenticate(reason: String) async throws -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "Cancel critical action"
        var evaluationError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) else {
            throw evaluationError ?? SereinError.commandFailed("Device-owner authentication is unavailable.")
        }
        return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
    }
}
