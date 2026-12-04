import CoreGraphics
import Foundation

struct CatTuningConfig {
    // MARK: - Sprite Sheet & Transparansi Putih
    static var assetName: String = "cat_spritesheet_grid"
    static var columns: Int = 5
    static var rows: Int = 5

    /// Trim tipis di pinggir tiap sel agar garis grid tidak ikut masuk
    static var gridInsetRatio: CGFloat = 0.04

    /// Ambang batas hapus warna putih latar:
    /// Naikkan (misal 248–252) kalau putih di tubuh kucing ikut bolong
    static var whiteMinChannelThreshold: Int = 248
    static var whiteSpreadThreshold: Int = 8

    // MARK: - Kecepatan Frame Animasi (FPS)
    static var idleFPS: Double = 3.0
    static var happyFPS: Double = 4.5
    static var walkFPS: Double = 7.0
    static var runFPS: Double = 6.5
    static var jumpFPS: Double = 9.0

    // MARK: - Ukuran & Posisi Layar
    static var panelSize: CGSize = CGSize(width: 64, height: 52)
    static var horizontalMargin: CGFloat = 16
    static var minRunDistance: CGFloat = 150
    static var fallbackRunStep: CGFloat = 260
    static var locationTransitionDuration: TimeInterval = 0.7

    // MARK: - Kecepatan & Durasi Gerak
    static var moveTickFPS: Double = 30.0
    static var runSpeedPointsPerSecond: CGFloat = 140
    static var walkSpeedPointsPerSecond: CGFloat = 70
    static var maxRunFallbackSeconds: TimeInterval = 4.0
    static var autonomousBehaviorInterval: TimeInterval = 5.0
}
