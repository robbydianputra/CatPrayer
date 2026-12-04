import AppKit
import CoreGraphics

enum CatAnimState: String, CaseIterable {
    case idle
    case walk
    case run
    case happy
    case jump

    var fps: Double {
        switch self {
        case .idle:        return 3.0
        case .happy:       return 4.5
        case .walk:        return 8.0
        case .run, .jump:  return 11.0
        }
    }
}

final class CatSpriteSheet {
    static let shared = CatSpriteSheet()

    // Grid 5 kolom x 5 baris sesuai sprite sheet kucing oren-putih
    private let columns = 5
    private let rows = 5
    private let assetName = "cat_spritesheet_grid"

    // Lebih tinggi (248) agar hanya putih murni latar belakang yang terhapus,
    // sementara putih ber-shading di tubuh kucing tetap aman
    private let whiteMinChannelThreshold = 248
    private let whiteSpreadThreshold = 8

    private var stateFrames: [CatAnimState: [NSImage]] = [:]
    private(set) var allFrames: [NSImage] = []

    private init() {
        loadFrames()
    }

    func frames(for state: CatAnimState) -> [NSImage] {
        if let list = stateFrames[state], !list.isEmpty {
            return list
        }
        return allFrames.isEmpty ? [] : [allFrames[0]]
    }

    func reload() {
        stateFrames.removeAll()
        allFrames.removeAll()
        loadFrames()
    }

    private func loadFrames() {
        guard let nsImage = NSImage(named: assetName) else {
            print("[CatSpriteSheet] Asset '\(assetName)' tidak ditemukan di Assets.xcassets")
            return
        }

        guard let rgbaImage = makeNormalizedRGBAImage(from: nsImage) else {
            print("[CatSpriteSheet] Gagal menormalisasi gambar '\(assetName)'")
            return
        }

        let cleanedImage = removeWhiteBackground(from: rgbaImage) ?? rgbaImage

        let cellWidth = Double(cleanedImage.width) / Double(columns)
        let cellHeight = Double(cleanedImage.height) / Double(rows)

        // Trim tipis di tepi sel agar garis pemisah grid abu-abu terang tidak ikut terbawa
        let insetX = max(1.0, cellWidth * 0.04)
        let insetY = max(1.0, cellHeight * 0.04)

        var flat: [NSImage] = []

        for row in 0..<rows {
            for col in 0..<columns {
                let x = Double(col) * cellWidth + insetX
                let y = Double(row) * cellHeight + insetY
                let w = max(1.0, cellWidth - insetX * 2)
                let h = max(1.0, cellHeight - insetY * 2)

                let cropRect = CGRect(x: x, y: y, width: w, height: h).integral
                guard let cropped = cleanedImage.cropping(to: cropRect) else {
                    continue
                }

                let frame = NSImage(
                    cgImage: cropped,
                    size: NSSize(width: cropRect.width, height: cropRect.height)
                )
                flat.append(frame)
            }
        }

        self.allFrames = flat

        guard !flat.isEmpty else {
            print("[CatSpriteSheet] Tidak ada frame yang berhasil di-crop dari '\(assetName)'")
            return
        }

        func pick(_ indices: [Int]) -> [NSImage] {
            indices.compactMap { flat.indices.contains($0) ? flat[$0] : nil }
        }

        self.stateFrames = [
            .walk:  pick([0, 1, 2, 3, 5, 6, 7, 8]),
            .run:   pick([3, 4, 5, 6, 7, 8]),
            .jump:  pick([2, 3, 4, 8, 9]),
            .idle:  pick([10, 11, 12, 13, 14, 20, 21, 22, 24]),
            .happy: pick([15, 16, 17, 18, 19, 22])
        ]

        print("[CatSpriteSheet] Berhasil memuat \(flat.count) frame (\(cleanedImage.width)x\(cleanedImage.height) px)")
    }

    private func makeNormalizedRGBAImage(from nsImage: NSImage) -> CGImage? {
        let targetSize: NSSize
        if let rep = nsImage.representations.first, rep.pixelsWide > 0 && rep.pixelsHigh > 0 {
            targetSize = NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
        } else if nsImage.size.width > 0 && nsImage.size.height > 0 {
            targetSize = nsImage.size
        } else {
            return nil
        }

        let width = Int(targetSize.width)
        let height = Int(targetSize.height)
        guard width > 0, height > 0 else { return nil }

        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        nsImage.draw(
            in: NSRect(x: 0, y: 0, width: width, height: height),
            from: .zero,
            operation: .copy,
            fraction: 1.0
        )
        NSGraphicsContext.restoreGraphicsState()

        return context.makeImage()
    }

    private func removeWhiteBackground(from image: CGImage) -> CGImage? {
        let width = image.width
        let height = image.height
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let totalBytes = height * bytesPerRow

        var pixels = [UInt8](repeating: 0, count: totalBytes)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        for i in stride(from: 0, to: totalBytes, by: bytesPerPixel) {
            let r = Int(pixels[i])
            let g = Int(pixels[i + 1])
            let b = Int(pixels[i + 2])

            let minChannel = min(r, min(g, b))
            let maxChannel = max(r, max(g, b))
            let spread = maxChannel - minChannel

            if minChannel >= whiteMinChannelThreshold && spread <= whiteSpreadThreshold {
                pixels[i] = 0
                pixels[i + 1] = 0
                pixels[i + 2] = 0
                pixels[i + 3] = 0
            }
        }

        return context.makeImage()
    }
}
