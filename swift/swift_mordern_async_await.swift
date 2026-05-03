import Foundation
import Network

// MARK: - async wrappers

extension NWConnection {
    func receive(minimumIncompleteLength: Int, maximumLength: Int) async throws -> Data? {
        try await withCheckedThrowingContinuation { continuation in
            self.receive(minimumIncompleteLength: minimumIncompleteLength, maximumLength: maximumLength) {
                content, _, isComplete, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                if isComplete, content?.isEmpty ?? true {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: content)
            }
        }
    }

    func send(content data: Data) async throws {
        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            self.send(
                content: data,
                completion: .contentProcessed { error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume()
                    }
                }
            )
        }
    }
}

extension NWListener {
    var connections: AsyncStream<NWConnection> {
        AsyncStream { continuation in
            self.newConnectionHandler = { continuation.yield($0) }
            continuation.onTermination = { _ in self.cancel() }
        }
    }
}

// MARK: - run the server

Task {
    let listener = try NWListener(using: .tcp, on: 1234)

    // Diagnostic — see actual state transitions
    listener.stateUpdateHandler = { print("listener state:", $0) }

    // IMPORTANT: access .connections (which sets newConnectionHandler) BEFORE start()
    let stream = listener.connections

    listener.start(queue: .global())
    print("listening on 127.0.0.1:1234")

    for await connection in stream {
        Task {
            connection.start(queue: .global())
            print("new connection", connection.endpoint)

            do {
                while let data = try await connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) {
                    if let s = String(data: data, encoding: .utf8) {
                        print("data:", s)
                    } else {
                        print("data:", data)
                    }
                    try await connection.send(content: data)
                    if data.contains(UInt8(ascii: "q")) {
                        print("closing.")
                        break
                    }
                }
                print("EOF.") // moved out of the while body
            } catch {
                print("error:", error)
            }
            connection.cancel()
        }
    }
}

RunLoop.main.run()
