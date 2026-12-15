import AppKit
import ImageIO
import Vision

extension Payload {
    var plainText: String? {
        switch self {
        case .text(let text): return text
        case .files(let urls): return urls.map(\.path).joined(separator: "\n")
        case .image: return nil
        }
    }

    static func unformat(_ rtf: Data) -> String? {
        guard rtf.count <= History.maxSingle, let text = NSAttributedString(rtf: rtf, documentAttributes: nil)?.string,
              !text.isEmpty, text.utf8.count <= History.maxSingle else { return nil }
        return text
    }
}

enum LocalOCR {
    enum Failure: Error { case unreadable, empty }
    static func recognize(_ bytes: Data) throws -> String {
        try Task.checkCancellation()
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 4096]
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw Failure.unreadable
        }
        func read(_ level: VNRequestTextRecognitionLevel) throws -> [String] {
            try Task.checkCancellation()
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.automaticallyDetectsLanguage = true
            request.usesLanguageCorrection = false // Avoid dictionary substitutions in codes and URLs.
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            try Task.checkCancellation()
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        }
        // Some Vision environments (including x86_64 under Rosetta) cannot load
        // the accurate recognizer. Use the local fast recognizer only on failure.
        let lines: [String]
        do { lines = try read(.accurate) }
        catch { lines = try read(.fast) }
        let result = lines.joined(separator: "\n")
        guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.empty }
        return result
    }
}
