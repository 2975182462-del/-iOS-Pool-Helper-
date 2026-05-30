import Foundation
import CoreGraphics

struct TrajectoryPoint {
    let point: CGPoint
    let isBounce: Bool
}

struct TrajectoryResult {
    let points: [TrajectoryPoint]
    let targetPocket: CGPoint?
    let isPocketed: Bool
}

class TrajectoryCalculator {
    
    let maxBounces = 2
    let maxTrajectoryLength: CGFloat = 800
    
    // MARK: - Calculate Trajectory
    
    func calculateTrajectory(from cueBall: CGPoint, angle: CGFloat, tableRect: CGRect?, pockets: [CGPoint]) -> TrajectoryResult {
        guard let tableRect = tableRect else {
            return TrajectoryResult(points: [], targetPocket: nil, isPocketed: false)
        }
        
        var points: [TrajectoryPoint] = []
        points.append(TrajectoryPoint(point: cueBall, isBounce: false))
        
        var currentPoint = cueBall
        var currentAngle = angle
        var remainingLength = maxTrajectoryLength
        
        // Calculate initial aim line
        let aimEnd = CGPoint(
            x: currentPoint.x + cos(currentAngle) * remainingLength,
            y: currentPoint.y + sin(currentAngle) * remainingLength
        )
        
        // Check for initial ball hit
        // (Simplified - actual collision detection would be in OverlayView)
        
        // Check table edges
        var bounceCount = 0
        while bounceCount < maxBounces {
            let (hitPoint, newAngle) = findEdgeCollision(from: currentPoint, direction: currentAngle, tableRect: tableRect, remainingLength: remainingLength)
            
            if let hit = hitPoint {
                points.append(TrajectoryPoint(point: hit, isBounce: true))
                currentPoint = hit
                currentAngle = newAngle
                remainingLength *= 0.5
                bounceCount += 1
            } else {
                // No more collisions
                let endPoint = CGPoint(
                    x: currentPoint.x + cos(currentAngle) * remainingLength,
                    y: currentPoint.y + sin(currentAngle) * remainingLength
                )
                points.append(TrajectoryPoint(point: endPoint, isBounce: false))
                break
            }
        }
        
        // Check if trajectory leads to a pocket
        let targetPocket = findTargetPocket(from: cueBall, direction: angle, pockets: pockets)
        
        return TrajectoryResult(
            points: points,
            targetPocket: targetPocket,
            isPocketed: targetPocket != nil
        )
    }
    
    // MARK: - Edge Collision
    
    private func findEdgeCollision(from: CGPoint, direction: CGFloat, tableRect: CGRect, remainingLength: CGFloat) -> (CGPoint?, CGFloat?) {
        let endPoint = CGPoint(
            x: from.x + cos(direction) * remainingLength,
            y: from.y + sin(direction) * remainingLength
        )
        
        // Table edges
        let edges: [(start: CGPoint, end: CGPoint, normal: CGPoint)] = [
            // Top edge
            (CGPoint(x: tableRect.minX, y: tableRect.minY),
             CGPoint(x: tableRect.maxX, y: tableRect.minY),
             CGPoint(x: 0, y: 1)),
            // Right edge
            (CGPoint(x: tableRect.maxX, y: tableRect.minY),
             CGPoint(x: tableRect.maxX, y: tableRect.maxY),
             CGPoint(x: -1, y: 0)),
            // Bottom edge
            (CGPoint(x: tableRect.maxX, y: tableRect.maxY),
             CGPoint(x: tableRect.minX, y: tableRect.maxY),
             CGPoint(x: 0, y: -1)),
            // Left edge
            (CGPoint(x: tableRect.minX, y: tableRect.maxY),
             CGPoint(x: tableRect.minX, y: tableRect.minY),
             CGPoint(x: 1, y: 0))
        ]
        
        var closestHit: CGPoint?
        var closestDist: CGFloat = .greatestFiniteMagnitude
        var hitNormal: CGPoint?
        
        for edge in edges {
            if let intersection = lineSegmentIntersection(from, endPoint, edge.start, edge.end) {
                let dist = distance(from, intersection)
                if dist > 5 && dist < closestDist {
                    closestDist = dist
                    closestHit = intersection
                    hitNormal = edge.normal
                }
            }
        }
        
        if let hit = closestHit, let normal = hitNormal {
            // Calculate reflection
            let dirX = cos(direction)
            let dirY = sin(direction)
            let dot = dirX * normal.x + dirY * normal.y
            
            let reflectedX = dirX - 2 * dot * normal.x
            let reflectedY = dirY - 2 * dot * normal.y
            let reflectedAngle = atan2(reflectedY, reflectedX)
            
            return (hit, reflectedAngle)
        }
        
        return (nil, nil)
    }
    
    private func lineSegmentIntersection(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ p4: CGPoint) -> CGPoint? {
        let d = (p1.x - p2.x) * (p3.y - p4.y) - (p1.y - p2.y) * (p3.x - p4.x)
        guard abs(d) > 0.0001 else { return nil }
        
        let t = ((p1.x - p3.x) * (p3.y - p4.y) - (p1.y - p3.y) * (p3.x - p4.x)) / d
        let u = -((p1.x - p2.x) * (p1.y - p3.y) - (p1.y - p2.y) * (p1.x - p3.x)) / d
        
        if t >= 0 && t <= 1 && u >= 0 && u <= 1 {
            return CGPoint(x: p1.x + t * (p2.x - p1.x), y: p1.y + t * (p2.y - p1.y))
        }
        
        return nil
    }
    
    // MARK: - Pocket Prediction
    
    private func findTargetPocket(from: CGPoint, direction: CGFloat, pockets: [CGPoint]) -> CGPoint? {
        let dirX = cos(direction)
        let dirY = sin(direction)
        
        var bestPocket: CGPoint?
        var bestScore: CGFloat = -.greatestFiniteMagnitude
        
        for pocket in pockets {
            let toPocketX = pocket.x - from.x
            let toPocketY = pocket.y - from.y
            let dist = sqrt(toPocketX*toPocketX + toPocketY*toPocketY)
            
            if dist < 1 { continue }
            
            let pocketDirX = toPocketX / dist
            let pocketDirY = toPocketY / dist
            
            // Dot product (alignment)
            let dot = dirX * pocketDirX + dirY * pocketDirY
            
            // Score: higher alignment and closer = better
            let score = dot * 100 - dist * 0.02
            
            if score > bestScore && dot > 0.7 {
                bestScore = score
                bestPocket = pocket
            }
        }
        
        return bestPocket
    }
    
    // MARK: - Helpers
    
    private func distance(_ p1: CGPoint, _ p2: CGPoint) -> CGFloat {
        return hypot(p2.x - p1.x, p2.y - p1.y)
    }
}