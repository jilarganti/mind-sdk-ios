import WebRTC

class AccidentRegistry {

    private var mtids: [String: Int64] = [:]
    private var accidents: [String: Accident] = [:]
    private var messages: [String] = []

    init() {}

    func addMtid(_ mtid: String) {
        mtids[mtid] = Int64(Date().timeIntervalSince1970 * 1000)
        messages.append("1:\(mtid):\(Int64(Date().timeIntervalSince1970 * 1000)):started")
    }

    func removeMtid(_ mtid: String) {
        mtids.removeValue(forKey: mtid)
        messages.append("1:\(mtid):\(Int64(Date().timeIntervalSince1970 * 1000)):stopped")
    }

    func registerAccident(_ mtid: String) {
        if (mtids[mtid] != nil && Int64(Date().timeIntervalSince1970 * 1000) - mtids[mtid]! > 3000) {
            let accident: Accident! = accidents[mtid]
            if (accident != nil) {
                if (accident.prolong()) {
                    return
                } else {
                    messages.append(String(describing: accident))
                }
            }
            accidents[mtid] = Accident(mtid)
        }
    }

    func report(_ dataChannel: RTCDataChannel) {
        for (msid, accident) in accidents {
            if (accident.isEnded()) {
                messages.append(String(describing: accident))
                accidents.removeValue(forKey: msid)
            }
        }
        for message in messages {
            dataChannel.sendData(RTCDataBuffer(data: message.data(using: .utf8)!, isBinary: false))
        }
        messages.removeAll()
    }

}
