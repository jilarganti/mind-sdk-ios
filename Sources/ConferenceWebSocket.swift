import Foundation
import Starscream

class ConferenceWebSocket {

    private let context: ConferenceContext

    private var ws: WebSocket!
    private var pingWorkItem: DispatchWorkItem!
    private var stagnated: Bool

    init(_ context: ConferenceContext) {
        self.context = context
        self.stagnated = false
    }

    var onOpened: (() -> Void) = {}

    var onMessageReceived: ((String) -> Void) = { message in }

    var onStagnated: (() -> Void) = {}

    var onRecovered: (() -> Void) = {}

    var onClosed: ((Int) -> Void) = { code in }

    func open() {
        context.execute({
            self.close(false)
            let ws = self.context.newWebSocket()
            ws.onConnect = {
                self.context.execute {
                    if (self.ws === ws) {
                        ws.onText!("pong")
                        self.onOpened()
                    }
                }
            }
            ws.onText = { text in
                if (self.ws === ws) {
                    if (self.stagnated) {
                        self.stagnated = false
                        self.onRecovered()
                    }
                    if self.pingWorkItem != nil {
                        self.pingWorkItem.cancel()
                    }
                    self.pingWorkItem = self.context.schedule({
                        ws.write(string: "ping")
                        self.pingWorkItem = self.context.schedule({
                            self.stagnated = true
                            self.onStagnated()
                        }, 5000)
                    }, 5000)
                    if (text != "pong") {
                        self.onMessageReceived(text)
                    }
                }
            }
            ws.onDisconnect = { error in
                self.context.execute({
                    if (self.ws === ws) {
                        self.close(false)
                        self.onClosed(3333) // TODO...
//                        self.onClosed(code)
                    }
                })
            }
            self.ws = ws
            ws.connect()
        })
    }
    
    func close() {
        close(true)
    }

    private func close(_ close: Bool) {
        context.execute {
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

}
