import WebRTC

class AccidentRegistry {

    private var accidents: [String: Accident] = [:]
    private var endedAccidents: [Accident] = []

    init() {}

    func registerAccident(_ mtid: String) {
        let accident: Accident! = accidents[mtid]
        if (accident != nil) {
            if (accident.prolong()) {
                return
            } else {
                endedAccidents.append(accident)
            }
        }
        accidents[mtid] = Accident(mtid)
    }

    func report(_ dataChannel: RTCDataChannel) {
        for (msid, accident) in accidents {
            if (accident.isEnded()) {
                endedAccidents.append(accident)
                accidents.removeValue(forKey: msid)
            }
        }
        for accident in endedAccidents {
            dataChannel.sendData(RTCDataBuffer(data: "\(accident)".data(using: .utf8)!, isBinary: false))
        }
        endedAccidents.removeAll()
    }

}
