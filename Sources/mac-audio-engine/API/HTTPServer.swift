import Foundation
import Network

final class HTTPServer {
    private let engine: AudioEngine
    private let autoRecorder: AutoRecordController
    private var listener: NWListener?

    init(engine: AudioEngine, autoRecorder: AutoRecordController) {
        self.engine = engine
        self.autoRecorder = autoRecorder
    }

    func start() throws {
        let params = NWParameters.tcp
        let listener = try NWListener(using: params, on: NWEndpoint.Port(rawValue: Config.httpPort)!)
        self.listener = listener

        listener.newConnectionHandler = { [weak self] connection in
            self?.handleConnection(connection)
        }

        listener.start(queue: .global())
        print("[INFO] HTTP server listening on :\(Config.httpPort)")
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .global())

        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, _, _ in
            guard let self,
                  let data,
                  let request = String(data: data, encoding: .utf8)
            else {
                connection.cancel()
                return
            }

            let response = self.route(request: request)
            connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func route(request: String) -> String {
        let lines = request.split(separator: "\r\n")
        guard let first = lines.first else { return httpResponse(status: 400, body: "Bad Request") }

        let parts = first.split(separator: " ")
        guard parts.count >= 2 else { return httpResponse(status: 400, body: "Bad Request") }

        let method = parts[0]
        let path = parts[1]

        switch (method, path) {

        // --- CONSOLE UI ---
        case ("GET", "/"):
            return httpResponse(status: 200, body: ConsolePage.html, contentType: "text/html; charset=utf-8")

        // --- STATUS (for the console UI) ---
        case ("GET", "/status"):
            var status: [String: Any] = [
                "isPlaying": autoRecorder.isPlaying,
                "isRecording": engine.isRecording,
                "recordedCount": autoRecorder.completedFiles.count,
                "recentFiles": autoRecorder.completedFiles.suffix(10).reversed().map { ($0 as NSString).lastPathComponent }
            ]
            status["currentTrack"] = autoRecorder.currentTrack ?? NSNull()
            status["currentFile"] = engine.currentRecordingPath.map { ($0 as NSString).lastPathComponent } ?? NSNull()

            guard
                let data = try? JSONSerialization.data(withJSONObject: status),
                let body = String(data: data, encoding: .utf8)
            else {
                return httpResponse(status: 500, body: #"{"error":"status_encode_failed"}"#)
            }
            return httpResponse(status: 200, body: body)

        // --- LIVE LEVELS ---
        case ("GET", "/levels"):
            let level = engine.currentLevel()
            let body = #"{"level":\#(level)}"#
            return httpResponse(status: 200, body: body)

        // --- START RECORDING ---
        case ("POST", "/start-recording"):
            do {
                try engine.startRecording()
                let body = #"{"status":"recording_started"}"#
                return httpResponse(status: 200, body: body)
            } catch {
                let body = #"{"error":"\#(error)"}"#
                return httpResponse(status: 500, body: body)
            }

        // --- STOP RECORDING ---
        case ("POST", "/stop-recording"):
            let filePath = engine.stopRecording() ?? ""
            let body = #"{"status":"recording_stopped","file":"\#(filePath)"}"#
            return httpResponse(status: 200, body: body)

        // --- CORS PREFLIGHT ---
        case ("OPTIONS", _):
            return httpResponse(status: 200, body: "")

        default:
            return httpResponse(status: 404, body: "Not Found")
        }
    }

    private func httpResponse(status: Int, body: String, contentType: String = "application/json") -> String {
        let headers = [
            "HTTP/1.1 \(status) \(statusText(status))",
            "Access-Control-Allow-Origin: *",
            "Access-Control-Allow-Methods: GET, POST, OPTIONS",
            "Access-Control-Allow-Headers: Content-Type",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.utf8.count)"
        ].joined(separator: "\r\n")

        return "\(headers)\r\n\r\n\(body)"
    }

    private func statusText(_ code: Int) -> String {
        switch code {
        case 200: return "OK"
        case 400: return "Bad Request"
        case 404: return "Not Found"
        case 500: return "Internal Server Error"
        default:  return "OK"
        }
    }
}
