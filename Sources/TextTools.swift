import AppKit
import ImageIO
import Vision

extension Payload {
    // Finder copies file references. Identify candidates from the URL alone;
    // do not even read file metadata before the user approves this item.
    var imageFile: URL? {
        guard case .files(let urls) = self, urls.count == 1, let url = urls.first, url.isFileURL,
              url.host == nil || url.host == "" || url.host == "localhost",
              ["png", "jpg", "jpeg", "heic", "tif", "tiff", "webp"].contains(url.pathExtension.lowercased()) else { return nil }
        return url
    }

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

enum OCRLanguage: String, CaseIterable {
    case automatic, simplified = "zh-Hans", traditional = "zh-Hant", english = "en-US", japanese = "ja-JP"
    var label: String {
        switch self {
        case .automatic: return L("自动检测")
        case .simplified: return "简体中文 + English"
        case .traditional: return "繁體中文 + English"
        case .english: return "English"
        case .japanese: return "日本語 + English"
        }
    }
    func codes(supported: [String]) throws -> [String] {
        guard self != .automatic else { return [] }
        guard supported.contains(rawValue) else { throw LocalOCR.Failure.unsupported }
        return [rawValue] + (self != .english && supported.contains("en-US") ? ["en-US"] : [])
    }
}

// Cancel the in-flight Vision request as well as ignoring stale completions.
final class OCRJob: @unchecked Sendable {
    private let lock = NSLock()
    private var current: VNRecognizeTextRequest?
    private var cancelled = false
    func cancel() {
        let active = lock.withLock { cancelled = true; return current }
        active?.cancel()
    }
    func run(_ request: VNRecognizeTextRequest, image: CGImage) throws {
        try lock.withLock {
            if cancelled { throw CancellationError() }
            current = request
        }
        defer { lock.withLock { current = nil } }
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
    }
}

enum OCRInput {
    case image(Data), approvedFile(URL)
    func bytes() throws -> Data {
        try Task.checkCancellation()
        switch self {
        case .image(let bytes): return bytes
        case .approvedFile(let url):
            let info = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true else { throw LocalOCR.Failure.unreadable }
            guard let size = info.fileSize, size <= History.maxSingle else { throw LocalOCR.Failure.tooLarge }
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            guard let data = try file.read(upToCount: History.maxSingle + 1), data.count == size else {
                throw LocalOCR.Failure.unreadable
            }
            return data
        }
    }
}

actor OCRWorker {
    static let shared = OCRWorker()
    func read(_ input: OCRInput, language: OCRLanguage, job: OCRJob) -> Result<LocalOCR.Output, Error> {
        Result { try autoreleasepool { try LocalOCR.extract(input.bytes(), language: language, job: job) } }
    }
}

enum LocalOCR {
    enum Failure: Error { case unreadable, empty, unsupported, tooLarge }
    struct Output { let text: String; let fast: Bool }

    static func extract(_ bytes: Data, language: OCRLanguage = .automatic, job: OCRJob = OCRJob()) throws -> Output {
        try Task.checkCancellation()
        guard let image = ScaledImage.decode(bytes, limit: 4096) else { throw Failure.unreadable }
        func read(_ level: VNRequestTextRecognitionLevel) throws -> String {
            try Task.checkCancellation()
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.automaticallyDetectsLanguage = language == .automatic
            request.usesLanguageCorrection = language != .english && level == .accurate
            if language != .automatic {
                request.recognitionLanguages = try language.codes(supported: request.supportedRecognitionLanguages())
            }
            try job.run(request, image: image)
            try Task.checkCancellation()
            return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return try retry(language: language, read: read)
    }

    static func retry(language: OCRLanguage, read: (VNRequestTextRecognitionLevel) throws -> String) throws -> Output {
        do {
            let text = try read(.accurate)
            if !text.isEmpty { return Output(text: text, fast: false) }
        } catch is CancellationError { throw CancellationError() }
        catch { if language != .automatic && language != .english { throw error } }
        // Fast Vision does not support CJK on many machines: never report an
        // English-only result as a successful user-requested Chinese scan.
        guard language == .automatic || language == .english else { throw Failure.empty }
        try Task.checkCancellation()
        let text = try read(.fast)
        guard !text.isEmpty else { throw Failure.empty }
        return Output(text: text, fast: true)
    }
}
