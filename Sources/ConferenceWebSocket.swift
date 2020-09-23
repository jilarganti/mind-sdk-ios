import Foundation
import Starscream

// Thread-Safety: any public method and callbacks can be called on the main thread only
class ConferenceWebSocket {

    // Thread-Safety: all methods of `session` except `executeOnMainThread` are accessed on the main thread only
    private let session: ConferenceSession

    // Thread-Safety: accessed on the main thread only
    private var ws: WebSocket!
    private var pingWorkItem: DispatchWorkItem!
    private var stagnated: Bool

    init(_ session: ConferenceSession) {
        self.session = session
        self.stagnated = false
    }

    var onOpened: (() -> Void) = {}

    var onMessageReceived: ((String) -> Void) = { message in }

    var onStagnated: (() -> Void) = {}

    var onRecovered: (() -> Void) = {}

    var onClosed: ((Int) -> Void) = { code in }

    func open() {
        self.close(false)
        let ws = self.session.newWebSocket()
        ws.onConnect = {
            self.session.executeOnMainThread {
                if (self.ws === ws) {
                    ws.onText!("pong")
                    self.onOpened()
                }
            }
        }
        ws.onText = { text in
            self.session.executeOnMainThread {
                if (self.ws === ws) {
                    if (self.stagnated) {
                        self.stagnated = false
                        self.onRecovered()
                    }
                    if self.pingWorkItem != nil {
                        self.pingWorkItem.cancel()
                    }
                    self.pingWorkItem = self.session.scheduleOnMainThread({
                        ws.write(string: "ping")
                        self.pingWorkItem = self.session.scheduleOnMainThread({
                            self.stagnated = true
                            self.onStagnated()
                        }, 5000)
                    }, 5000)
                    if (text != "pong") {
                        self.onMessageReceived(text)
                    }
                }
            }
        }
        ws.onDisconnect = { error in
            self.session.executeOnMainThread({
                if (self.ws === ws) {
                    self.close(false)
                    self.onClosed((error as? WSError)?.code ?? 1006)
                }
            })
        }
        self.ws = ws
        ws.connect()
    }
    
    func close() {
        close(true)
    }

    private func close(_ close: Bool) {
        if self.ws != nil {
            if self.pingWorkItem != nil {
                self.pingWorkItem.cancel()
                self.pingWorkItem = nil
            }
            if (close) {
                self.ws.disconnect()
            }
            self.ws = nil
        }
    }

}
