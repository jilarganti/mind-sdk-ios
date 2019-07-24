import Foundation

class Recording: Hashable {
    public let layout: ConferenceLayout;
    public let started: Bool;

    init(layout: ConferenceLayout, started: Bool) {
        self.layout = layout
        self.started = started
    }

    var hashValue: Int {
        var result = layout.hashValue
        result = result * 31 + started.hashValue
        return result
    }

    static func ==(lhs: Recording, rhs: Recording) -> Bool {
        if lhs === rhs {
            return true
        }
        if type(of: lhs) != type(of: rhs) {
            return false
        }
        if lhs.layout != rhs.layout {
            return false
        }
        if lhs.started != rhs.started {
            return false
        }
        return true
    }
}
