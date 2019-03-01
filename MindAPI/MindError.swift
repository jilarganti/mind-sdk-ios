import Foundation

enum MindError: Error {
    case runtimeError(String)
    case illegalAction(String)
}
