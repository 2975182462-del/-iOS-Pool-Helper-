import UIKit
import CoreImage
import Accelerate

enum BallColor: String {
    case cue = "cue"
    case yellow = "yellow"
    case red = "red"
    case blue = "blue"
    case purple = "purple"
    case orange = "orange"
    case green = "green"
    case brown = "brown"
    case black = "black"
}

struct DetectionResult {
    var tableRect: CGRect?
    var pockets: [CGPoint] = []
    var cueBall: CGPoint?
    var targetBalls: [(point: CGPoint, radius: CGFloat, color: BallColor)] = []
}

struct ColorRange {
    var lower: CIVector
    var upper: CIVector
    
    init(hueLower: Float, satLower: Float, briLower: Float,
         hueUpper: Float, satUpper: Float, briUpper: Float) {
        lower = CIVector(x: CGFloat(hueLower), y: CGFloat(satLower), z: CGFloat(briLower), w: 0)
        upper = CIVector(x: CGFloat(hueUpper), y: CGFloat(satUpper), z: CGFloat(briUpper), w: 0)
    }
}

class BallDetectionService {
    
    // MARK: - Color Ranges (HSV)
    
    private let colorRanges: [BallColor: ColorRange] = [
        // Cue ball - bright white
        .cue: ColorRange(hueLower: 0, satLower: 0, briLower: 0.85,
                        hueUpper: 360, satUpper: 0.15, briUpper: 1.0),
        
        // Yellow ball
        .yellow: ColorRange(hueLower: 0.08, satLower: 0.4, briLower: 0.7,
                           hueUpper: 0.15, satUpper: 1.0, briUpper: 1.0),
        
        // Red ball
        .red: ColorRange(hueLower: 0.95, satLower: 0.5, briLower: 0.5,
                        hueUpper: 0.05, satUpper: 1.0, briUpper: 1.0),
        
        // Blue ball
        .blue: ColorRange(hueLower: 0.55, satLower: 0.5, briLower: 0.5,
                         hueUpper: 0.70, satUpper: 1.0, briUpper: 1.0),
        
        // Purple ball
        .purple: ColorRange(hueLower: 0.75, satLower: 0.4, briLower: 0.5,
                           hueUpper: 0.85, satUpper: 1.0, briUpper: 1.0),
        
        // Orange ball
        .orange: ColorRange(hueLower: 0.05, satLower: 0.5, briLower: 0.6,
                            hueUpper: 0.12, satUpper: 1.0, briUpper: 1.0),
        
        // Green ball
        .green: ColorRange(hueLower: 0.25, satLower: 0.4, briLower: 0.4,
                          hueUpper: 0.40, satUpper: 1.0, briUpper: 1.0),
        
        // Brown ball
        .brown: ColorRange(hueLower: 0.03, satLower: 0.3, briLower: 0.3,
                           hueUpper: 0.10, satUpper: 0.8, briUpper: 0.7),
        
        // Black ball
        .black: ColorRange(hueLower: 0, satLower: 0, briLower: 0.05,
                          hueUpper: 360, satUpper: 0.2, briUpper: 0.3)
    ]
    
    // Table green range
    private let tableGreenRange = ColorRange(hueLower: 0.25, satLower: 0.2, briLower: 0.2,
                                             hueUpper: 0.40, satUpper: 0.8, briUpper: 0.6)
    
    private let context: CIContext
    
    init() {
        // Use Metal for faster processing if available
        if let device = MTLCreateSystemDefaultDevice() {
            context = CIContext(mtlDevice: device)
        } else {
            context = CIContext()
        }
    }
    
    // MARK: - Detection
    
    func detect(in image: CGImage) -> DetectionResult {
        var result = DetectionResult()
        
        let ciImage = CIImage(cgImage: image)
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        
        // Detect table first
        result.tableRect = detectTable(in: ciImage, size: CGSize(width: width, height: height))
        
        // Calculate pockets from table rect
        if let tableRect = result.tableRect {
            result.pockets = calculatePockets(for: tableRect)
        }
        
        // Detect balls
        let balls = detectBalls(in: ciImage, tableRect: result.tableRect)
        
        for ball in balls {
            if ball.color == .cue {
                result.cueBall = ball.point
            } else {
                result.targetBalls.append(ball)
            }
        }
        
        return result
    }
    
    // MARK: - Table Detection
    
    private func detectTable(in image: CIImage, size: CGSize) -> CGRect? {
        // Convert to HSV
        guard let hsvFilter = CIFilter(name: "CIColorControls") else { return nil }
        hsvFilter.setValue(image, forKey: kCIInputImageKey)
        hsvFilter.setValue(1.0, forKey: kCIInputSaturationKey)
        
        guard let hsvImage = hsvFilter.outputImage else { return nil }
        
        // Use color threshold to find green table
        // Simplified: Find largest green rectangular region
        // In production, you'd use more sophisticated edge detection
        
        // For now, return a centered rectangle as estimate
        // This would be improved with actual edge detection
        let margin: CGFloat = 0.1
        return CGRect(
            x: size.width * margin,
            y: size.height * margin,
            width: size.width * (1 - 2 * margin),
            height: size.height * (1 - 2 * margin)
        )
    }
    
    private func calculatePockets(for rect: CGRect) -> [CGPoint] {
        let pocketOffset: CGFloat = 0.02
        let offsetX = rect.width * pocketOffset
        let offsetY = rect.height * pocketOffset
        
        return [
            CGPoint(x: rect.minX + offsetX, y: rect.minY + offsetY),           // Top-left
            CGPoint(x: rect.midX, y: rect.minY + offsetY),                   // Top-center
            CGPoint(x: rect.maxX - offsetX, y: rect.minY + offsetY),         // Top-right
            CGPoint(x: rect.minX + offsetX, y: rect.maxY - offsetY),         // Bottom-left
            CGPoint(x: rect.midX, y: rect.maxY - offsetY),                   // Bottom-center
            CGPoint(x: rect.maxX - offsetX, y: rect.maxY - offsetY)          // Bottom-right
        ]
    }
    
    // MARK: - Ball Detection
    
    private func detectBalls(in image: CIImage, tableRect: CGRect?) -> [(point: CGPoint, radius: CGFloat, color: BallColor)] {
        var balls: [(point: CGPoint, radius: CGFloat, color: BallColor)] = []
        
        // Work region (table area if detected)
        let workRect = tableRect ?? image.extent
        
        // Downsample for faster processing
        let scale = min(1.0, 600.0 / max(workRect.width, workRect.height))
        let scaledImage = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        
        for (color, range) in colorRanges {
            let detected = detectColor(
                in: scaledImage,
                lowerBound: range.lower,
                upperBound: range.upper,
                color: color
            )
            
            balls.append(contentsOf: detected.map { ball in
                // Scale coordinates back
                let point = CGPoint(
                    x: ball.point.x / scale,
                    y: ball.point.y / scale
                )
                return (point: point, radius: ball.radius / scale, color: color)
            })
        }
        
        // Remove duplicates (balls that match multiple colors)
        balls = removeDuplicateBalls(balls)
        
        return balls
    }
    
    private func detectColor(in image: CIImage, lowerBound: CIVector, upperBound: CIVector, color: BallColor) -> [(point: CGPoint, radius: CGFloat)] {
        var detectedBalls: [(point: CGPoint, radius: CGFloat)] = []
        
        // Convert to HSV using CIFilter
        guard let hsvImage = image.applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: 1.2,
            kCIInputContrastKey: 1.1
        ]) else { return [] }
        
        // Create mask using color cube
        guard let maskImage = createColorMask(hsvImage, lower: lowerBound, upper: upperBound) else { return [] }
        
        // Find contours (balls)
        guard let contours = findContours(in: maskImage) else { return [] }
        
        for contour in contours {
            let area = contour.boundingBox
            let radius = min(area.width, area.height) / 2
            
            // Filter by reasonable ball size
            if radius > 5 && radius < 100 {
                let center = CGPoint(
                    x: area.midX,
                    y: area.midY
                )
                detectedBalls.append((point: center, radius: radius))
            }
        }
        
        return detectedBalls
    }
    
    private func createColorMask(_ image: CIImage, lower: CIVector, upper: CIVector) -> CIImage? {
        // Simple threshold approach using CIColorMatrix
        // For production, use custom kernel for proper HSV thresholding
        
        guard let mask = image.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 1, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: 0, y: 1, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 1, w: 0),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
            "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0)
        ]) else { return nil }
        
        return mask
    }
    
    private func findContours(in image: CIImage) -> [CGRect]? {
        // Use CIDetector for blob detection
        let options: [String: Any] = [
            CIDetectorImageOrientation: 1,
            CIDetectorAspectRatio: 1.0,
            CIDetectorReturnSubFeatures: true
        ]
        
        let detector = CIDetector(ofType: CIDetectorTypeRectangle, context: context, options: options)
        let features = detector?.features(in: image) as? [CIRectangleFeature]
        
        return features?.map { $0.bounds }
    }
    
    // MARK: - Deduplication
    
    private func removeDuplicateBalls(_ balls: [(point: CGPoint, radius: CGFloat, color: BallColor)]) -> [(point: CGPoint, radius: CGFloat, color: BallColor)] {
        var unique: [(point: CGPoint, radius: CGFloat, color: BallColor)] = []
        
        for ball in balls {
            let isDuplicate = unique.contains { existing in
                let distance = hypot(ball.point.x - existing.point.x, ball.point.y - existing.point.y)
                return distance < max(ball.radius, existing.radius) * 1.5
            }
            
            if !isDuplicate {
                unique.append(ball)
            }
        }
        
        return unique
    }
}