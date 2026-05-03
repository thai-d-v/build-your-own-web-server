import Foundation
import Network

extension NWConnection {
    func echoData() {
        let endpoint = self.endpoint
        receive(
            minimumIncompleteLength: 1,
            maximumLength: 4096,
            completion: { content, _, isComplete, error in
                if let error {
                    print(endpoint, error)
                    return
                }
                if isComplete {
                    print(endpoint, "completed.")
                    return
                }
                if let content {
                    if let string = String(data: content, encoding: .utf8) {
                        print(endpoint, "received:", string)
                    } else {
                        print(endpoint, "received:", content)
                    }
                    if content.contains(UInt8(ascii: "q")) {
                        print(endpoint, "cancel.")
                        self.cancel()
                    }
                    self.send(
                        content: content,
                        completion: .contentProcessed { error in
                            if let error {
                                print(endpoint, error)
                                return
                            } else {
                                self.echoData() // after echo back the data, continue to read the next one
                            }
                        }
                    )
                }
            }
        )
    }
}

do {
    let listener = try NWListener(using: .tcp, on: 1234)
    print("listening at: 127.0.0.1:1234")

    listener.newConnectionHandler = { connection in
        let endpoint = connection.endpoint
        print("new connection:", endpoint)

        connection.stateUpdateHandler = { state in print(endpoint, "state:", state) }
        connection.echoData()
        connection.start(queue: .global())
    }

    listener.start(queue: .global())
    RunLoop.main.run()
} catch {
    print("error:", error)
}
