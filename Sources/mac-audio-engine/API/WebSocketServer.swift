import Foundation
import Network
import CryptoKit

final class WebSocketServer {
    private var listener: NWListener?
    private var connections: [NWConnection] = []
    private let engine: AudioEngine

    init(engine: AudioEngine) {
        self.engine = engine
    }

    func start() throws {
        let params = NWParameters.tcp
        let port = NWEndpoint.Port(rawValue: Config.websocketPort)!

        let listener = try NWListener(using: params, on: port)
        self.listener = listener

        listener.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }

        listener.start(queue: .global())
        print("[INFO] WebSocket server listening on :\(Config.websocketPort)")
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .global())

        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, _, _ in
            guard let self, let data else {
                connection.cancel()
                return
            }

            // HTTP upgrade → WebSocket handshake
            guard
                let request = String(data: data, encoding: .utf8),
                let key = self.extractWebSocketKey(from: request)
            else {
                connection.cancel()
                return
            }

            let accept = self.generateWebSocketAccept(key: key)
            let response =
            """
            HTTP/1.1 101 Switching Protocols\r
            Upgrade: websocket\r
            Connection: Upgrade\r
            Sec-WebSocket-Accept: \(accept)\r
            \r
            """

            connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in })
            self.connections.append(connection)

            // Start streaming levels
            self.startLevelStream(to: connection)
        }
    }

    private func startLevelStream(to connection: NWConnection) {
        DispatchQueue.global().async {
            while true {
                let level = self.engine.currentLevel()
                let json = #"{"level":\#(level)}"#

                if let frame = self.websocketFrame(json) {
                    connection.send(content: frame, completion: .contentProcessed { _ in })
                }

                usleep(50_000) // ~20 FPS
            }
        }
    }

    // MARK: - WebSocket helpers

    private func extractWebSocketKey(from request: String) -> String? {
        request
            .split(separator: "\r\n")
            .first(where: { $0.contains("Sec-WebSocket-Key") })?
            .split(separator: ":")
            .last?
            .trimmingCharacters(in: .whitespaces)
    }

    private func generateWebSocketAccept(key: String) -> String {
        let magic = key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
        let data = magic.data(using: .utf8)!
        let digest = Insecure.SHA1.hash(data: data)
        return Data(digest).base64EncodedString()
    }

    private func websocketFrame(_ text: String) -> Data? {
        var bytes: [UInt8] = [0x81] // FIN + text frame

        let count = text.utf8.count
        if count < 126 {
            bytes.append(UInt8(count))
        } else {
            // keeping it simple: no extended lengths
            return nil
        }

        bytes.append(contentsOf: text.utf8)
        return Data(bytes)
    }
}
