import Foundation
import ImageIO

// Decode a scaled representation, not a full-resolution image for a 36pt row.
enum ScaledImage {
    static func decode(_ data: Data, limit: Int) -> CGImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        let resize: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                      kCGImageSourceCreateThumbnailWithTransform: true,
                                      kCGImageSourceShouldCacheImmediately: true,
                                      kCGImageSourceThumbnailMaxPixelSize: limit]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, resize as CFDictionary)
    }
}

// One decoder at a time; large previews and OCR results are never cached.
actor Thumbnails {
    static let shared = Thumbnails()
    static let limit = 2 * 1024 * 1024
    private var images: [UUID: CGImage] = [:]
    private var order: [UUID] = []
    private(set) var bytes = 0

    func image(id: UUID, data: Data, small: Bool) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        if small, let cached = images[id] {
            order.removeAll { $0 == id }; order.append(id)
            return cached
        }
        guard let image = autoreleasepool(invoking: { ScaledImage.decode(data, limit: small ? 80 : 1120) }),
              !Task.isCancelled else { return nil }
        let cost = image.bytesPerRow * image.height
        if small && cost <= Self.limit {
            while bytes + cost > Self.limit || order.count >= 48 { remove(order[0]) }
            images[id] = image; order.append(id); bytes += cost
        }
        return image
    }
    func remove(_ id: UUID) {
        if let old = images.removeValue(forKey: id) {
            bytes -= old.bytesPerRow * old.height
            order.removeAll { $0 == id }
        }
    }
    func clear() {
        images.removeAll(); order.removeAll(); bytes = 0
    }
}
