import UIKit

/// Detects paired, uniform black letterbox strips on a small sample.
/// Cropping is display-only and leaves the original image intact.
enum CoverBars {
    static func trim(_ image: UIImage) -> UIImage {
        guard let source = image.cgImage, source.width > 72, source.height > 108 else { return image }
        let width = 72, height = 108
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let success = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .none
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard success else { return image }
        func blackRow(_ y: Int) -> Bool {
            (0..<width).allSatisfy { x in
                let i = (y * width + x) * 4
                return pixels[i + 3] >= 250 && pixels[i] <= 8 && pixels[i+1] <= 8 && pixels[i+2] <= 8
            }
        }
        let maximum = height / 7
        var top = 0, bottom = 0
        while top < maximum, blackRow(top) { top += 1 }
        while bottom < maximum, blackRow(height - 1 - bottom) { bottom += 1 }
        // Only remove symmetric bars with a clearly non-black adjacent row.
        guard top >= 3, bottom >= 3, top < maximum, bottom < maximum,
              abs(top - bottom) <= 2 else { return image }
        let strip = min(top, bottom) - 1
        let inset = Int(Double(source.height) * Double(strip) / Double(height))
        let croppedHeight = source.height - 2 * inset
        let target = 2.0 / 3.0
        let before = abs(Double(source.width) / Double(source.height) - target)
        let after = abs(Double(source.width) / Double(croppedHeight) - target)
        guard after < before,
              let crop = source.cropping(to: CGRect(x: 0, y: inset, width: source.width, height: croppedHeight))
        else { return image }
        return UIImage(cgImage: crop, scale: image.scale, orientation: image.imageOrientation)
    }
}
