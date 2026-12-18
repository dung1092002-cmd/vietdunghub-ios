import Foundation
import UIKit
import Combine

final class MjpegStreamClient: NSObject, ObservableObject, URLSessionDataDelegate {
    @Published var currentFrame: UIImage?
    @Published var isStreaming: Bool = false
    @Published var fpsEstimate: Int = 0

    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var buffer = Data()
    private var frameCount = 0
    private var lastFpsTick = Date()

    func start(baseUrl: String, token: String, monitor: Int, fps: Int, quality: Int, scale: Int) {
        stop()
        let urlStr = "\(ApiClient.cleanBase(baseUrl))/api/v1/remote/stream?monitor=\(monitor)&fps=\(fps)&q=\(quality)&scale=\(scale)&token=\(token)"
        guard let url = URL(string: urlStr) else { return }

        let config = URLSessionConfiguration.default
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        buffer.removeAll(keepingCapacity: true)
        frameCount = 0
        lastFpsTick = Date()

        DispatchQueue.main.async { self.isStreaming = true }
        task = session?.dataTask(with: url)
        task?.resume()
    }

    func stop() {
        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil
        buffer.removeAll(keepingCapacity: false)
        DispatchQueue.main.async {
            self.isStreaming = false
            self.fpsEstimate = 0
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)
        extractFrames()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        DispatchQueue.main.async {
            self.isStreaming = false
        }
    }

    private func extractFrames() {
        let soi = Data([0xFF, 0xD8])
        let eoi = Data([0xFF, 0xD9])

        while true {
            guard let startRange = buffer.range(of: soi) else {
                if buffer.count > 2_000_000 { buffer.removeAll(keepingCapacity: true) }
                return
            }
            guard let endRange = buffer.range(of: eoi, in: startRange.lowerBound..<buffer.endIndex) else {
                if startRange.lowerBound > 0 {
                    buffer.removeSubrange(0..<startRange.lowerBound)
                }
                return
            }

            let jpegData = buffer.subdata(in: startRange.lowerBound..<endRange.upperBound)
            buffer.removeSubrange(0..<endRange.upperBound)

            if let img = UIImage(data: jpegData) {
                frameCount += 1
                let now = Date()
                let elapsed = now.timeIntervalSince(lastFpsTick)
                var measuredFps: Int?
                if elapsed >= 1.0 {
                    measuredFps = Int(round(Double(frameCount) / elapsed))
                    frameCount = 0
                    lastFpsTick = now
                }
                DispatchQueue.main.async {
                    self.currentFrame = img
                    if let f = measuredFps { self.fpsEstimate = f }
                }
            }
        }
    }
}
