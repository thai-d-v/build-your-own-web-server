import Darwin // Gives us access to the POSIX C APIs
import Foundation

// --- 1. Create a TCP Socket ---
let serverSocket = socket(AF_INET, SOCK_STREAM, 0)
if serverSocket == -1 {
    print("Error: Failed to create socket.")
    exit(1)
}

// --- 2. Bind to local:1234 ---
var serverAddress = sockaddr_in()
serverAddress.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
serverAddress.sin_family = sa_family_t(AF_INET)
serverAddress.sin_port = in_port_t(1234).bigEndian
serverAddress.sin_addr.s_addr = inet_addr("127.0.0.1")

// Read the length BEFORE we borrow the pointer
let addressLength = socklen_t(serverAddress.sin_len)

let bindResult = withUnsafePointer(to: &serverAddress) { pointer in
    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { genericPointer in
        // Use the safely extracted length here
        bind(serverSocket, genericPointer, addressLength)
    }
}

if bindResult == -1 {
    print("Error: Failed to bind to port 1234.")
    exit(1)
}

// --- 3. Turn into listening ---
// The '5' is the backlog: the number of pending connections the OS will queue up
if listen(serverSocket, 5) == -1 {
    print("Error: Failed to listen on socket.")
    exit(1)
}

print("Server is listening on 127.0.0.1:1234...")

// --- 4. The Server Loop (Accepting connections) ---
while true {
    // We use sockaddr_storage because it's large enough to hold any address type
    var clientAddress = sockaddr_storage()
    var clientAddressLength = socklen_t(MemoryLayout<sockaddr_storage>.size)

    // Accept blocks the thread until a client connects
    let clientSocket = withUnsafeMutablePointer(to: &clientAddress) { pointer in
        pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { genericPointer in
            accept(serverSocket, genericPointer, &clientAddressLength)
        }
    }

    if clientSocket == -1 {
        print("Error: Failed to accept connection.")
        continue // Try to accept the next one
    }

    print("--- New Client Connected! ---")

    // --- 5. The Read/Echo Loop ---
    let bufferSize = 1024
    var buffer = [UInt8](repeating: 0, count: bufferSize)

    while true {
        // Read incoming bytes (this blocks until the client sends something)
        let bytesRead = read(clientSocket, &buffer, bufferSize)

        if bytesRead < 0 {
            print("Error: Read failed.")
            break
        } else if bytesRead == 0 {
            // 0 bytes read means the client gracefully disconnected
            print("Client disconnected.")
            break
        }

        // Print what we received to the server console
        if let receivedString = String(bytes: buffer[0 ..< bytesRead], encoding: .utf8) {
            print("Received: \(receivedString)", terminator: "") // terminator empty because string usually has \n
        } else {
            print("Received \(bytesRead) bytes of binary data.")
        }

        // --- 6. Echo the data back ---
        let bytesWritten = write(clientSocket, buffer, bytesRead)

        if bytesWritten < 0 {
            print("Error: Write failed.")
            break
        }
    }

    // --- 7. Close the connection ---
    close(clientSocket)
    print("--- Connection Closed ---\n")
}
