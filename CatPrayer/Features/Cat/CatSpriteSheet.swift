import AppKit
import CoreGraphics

final class CatSpriteSheet {
    static let shared = CatSpriteSheet()
    
    private let columns = CatTuningConfig.columns
    private let rows = CatTuningConfig.rows
    
    // Naikkan ke 248–252 kalau warna terang di badan karakter ikut bolong
    private let whiteMinChannelThreshold = CatTuningConfig.whiteMinChannelThreshold
    private let whiteSpreadThreshold = CatTuningConfig.whiteSpreadThreshold
    
    private var characterCache: [PetCharacter: [CatAnimState: [NSImage]]] = [:]
    private var characterFallbackFrames: [PetCharacter: [NSImage]] = [:]
    
    private init() {
        loadFrames(for: .cat)
    }
    
    func frames(for state: CatAnimState, character: PetCharacter = .cat) -> [NSImage] {
        if characterCache[character] == nil {
            loadFrames(for: character)
        }
        
        if let list = characterCache[character]?[state], !list.isEmpty {
            return list
        }
        
        if let fallback = characterFallbackFrames[character], !fallback.isEmpty {
            return [fallback[0]]
        }
        
        return []
    }
    
    func reload() {
        characterCache.removeAll()
        characterFallbackFrames.removeAll()
        loadFrames(for: .cat)
    }
    
    private func loadFrames(for character: PetCharacter) {
        let assetName = character.assetName
        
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
        
        let insetX = max(1.0, cellWidth * Double(CatTuningConfig.gridInsetRatio))
        let insetY = max(1.0, cellHeight * Double(CatTuningConfig.gridInsetRatio))
        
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
        
        characterFallbackFrames[character] = flat
        
        guard !flat.isEmpty else {
            print("[CatSpriteSheet] Tidak ada frame yang berhasil di-crop dari '\(assetName)'")
            return
        }
        
        func pick(_ indices: [Int]) -> [NSImage] {
            indices.compactMap { flat.indices.contains($0) ? flat[$0] : nil }
        }
        
        characterCache[character] = [
            .walk:  pick([0, 1, 2, 1, 5, 6, 7, 6]),
            .run:   pick([3, 4, 5, 6, 7, 8]),
            .jump:  pick([2, 3, 4, 8, 9]),
            .idle:  pick([10, 11, 12, 13, 14, 20, 21, 22, 24]),
            .happy: pick([15, 16, 17, 18, 19, 22])
        ]
        
        print("[CatSpriteSheet] Berhasil memuat \(flat.count) frame untuk '\(character.title)' (\(assetName))")
    }
    
    private func makeNormalizedRGBAImage(from nsImage: NSImage) -> CGImage? {
        let cgSource = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil)

        let width: Int
        let height: Int

        if let cgSource, cgSource.width > 0, cgSource.height > 0 {
            width = cgSource.width
            height = cgSource.height
        } else if let rep = nsImage.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            width = rep.pixelsWide
            height = rep.pixelsHigh
        } else if nsImage.size.width > 0, nsImage.size.height > 0 {
            width = Int(round(nsImage.size.width))
            height = Int(round(nsImage.size.height))
        } else {
            return nil
        }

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

        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        if let cgSource {
            context.draw(cgSource, in: rect)
        } else {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            nsImage.draw(
                in: rect,
                from: .zero,
                operation: .copy,
                fraction: 1.0
            )
            NSGraphicsContext.restoreGraphicsState()
        }

        return context.makeImage()
    }
    
    private func removeWhiteBackground(from image: CGImage) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let totalBytes = height * bytesPerRow

        var pixels = [UInt8](repeating: 0, count: totalBytes)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            print("[CatSpriteSheet] Gagal membuat CGContext untuk removeWhiteBackground")
            return nil
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var index = 0
        while index + 3 < totalBytes {
            let r = Int(pixels[index])
            let g = Int(pixels[index + 1])
            let b = Int(pixels[index + 2])

            let minChannel = min(r, min(g, b))
            let maxChannel = max(r, max(g, b))
            let spread = maxChannel - minChannel

            if minChannel >= whiteMinChannelThreshold && spread <= whiteSpreadThreshold {
                pixels[index] = 0
                pixels[index + 1] = 0
                pixels[index + 2] = 0
                pixels[index + 3] = 0
            }

            index += bytesPerPixel
        }

        guard let result = context.makeImage() else {
            print("[CatSpriteSheet] Gagal membuat CGImage hasil removeWhiteBackground")
            return nil
        }

        return result
    }
}
