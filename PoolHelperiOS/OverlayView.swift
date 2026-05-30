import UIKit

class OverlayView: UIView {
    
    // MARK: - State
    
    private var cueBall: CGPoint?
    private var targetBalls: [(point: CGPoint, radius: CGFloat, color: BallColor)] = []
    private var tableRect: CGRect?
    private var pockets: [CGPoint] = []
    private var aimAngle: CGFloat = -CGFloat.pi / 2
    
    private let aimLength: CGFloat = 600
    private let lineWidth: CGFloat = 3
    
    // MARK: - Initialization
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Update State
    
    func updateState(cueBall: CGPoint?, targetBalls: [(point: CGPoint, radius: CGFloat, color: BallColor)],
                    tableRect: CGRect?, pockets: [CGPoint], aimAngle: CGFloat) {
        self.cueBall = cueBall
        self.targetBalls = targetBalls
        self.tableRect = tableRect
        self.pockets = pockets
        self.aimAngle = aimAngle
        setNeedsDisplay()
    }
    
    func updateAimAngle(_ angle: CGFloat) {
        self.aimAngle = angle
        setNeedsDisplay()
    }
    
    // MARK: - Drawing
    
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        // Draw table outline
        if let tableRect = tableRect {
            drawTableOutline(context: context, rect: tableRect)
        }
        
        // Draw pockets
        drawPockets(context: context)
        
        // Draw balls
        drawBalls(context: context)
        
        // Draw aiming line
        if let cueBall = cueBall {
            drawAimingLine(context: context, from: cueBall)
        }
    }
    
    // MARK: - Draw Functions
    
    private func drawTableOutline(context: CGContext, rect: CGRect) {
        context.setStrokeColor(UIColor.green.withAlphaComponent(0.5).cgColor)
        context.setLineWidth(2)
        context.stroke(rect)
    }
    
    private func drawPockets(context: CGContext) {
        for pocket in pockets {
            // Outer ring
            context.setFillColor(UIColor.red.withAlphaComponent(0.3).cgColor)
            context.fillEllipse(in: CGRect(x: pocket.x - 12, y: pocket.y - 12, width: 24, height: 24))
            
            // Inner circle
            context.setFillColor(UIColor.red.cgColor)
            context.fillEllipse(in: CGRect(x: pocket.x - 6, y: pocket.y - 6, width: 12, height: 12))
        }
    }
    
    private func drawBalls(context: CGContext) {
        // Draw cue ball
        if let cueBall = cueBall {
            context.setFillColor(UIColor.white.cgColor)
            context.fillEllipse(in: CGRect(x: cueBall.x - 15, y: cueBall.y - 15, width: 30, height: 30))
            
            context.setStrokeColor(UIColor.green.cgColor)
            context.setLineWidth(3)
            context.strokeEllipse(in: CGRect(x: cueBall.x - 18, y: cueBall.y - 18, width: 36, height: 36))
        }
        
        // Draw target balls
        for ball in targetBalls {
            let color = colorForBall(ball.color)
            
            // Ball body
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: CGRect(x: ball.point.x - ball.radius,
                                           y: ball.point.y - ball.radius,
                                           width: ball.radius * 2,
                                           height: ball.radius * 2))
            
            // Outline
            context.setStrokeColor(color.withAlphaComponent(0.8).cgColor)
            context.setLineWidth(2)
            context.strokeEllipse(in: CGRect(x: ball.point.x - ball.radius,
                                             y: ball.point.y - ball.radius,
                                             width: ball.radius * 2,
                                             height: ball.radius * 2))
        }
    }
    
    private func drawAimingLine(context: CGContext, from cueBall: CGPoint) {
        // Calculate end point
        let endX = cueBall.x + cos(aimAngle) * aimLength
        let endY = cueBall.y + sin(aimAngle) * aimLength
        
        // Main aiming line (white, thick)
        context.setStrokeColor(UIColor.white.cgColor)
        context.setLineWidth(lineWidth)
        context.move(to: cueBall)
        context.addLine(to: CGPoint(x: endX, y: endY))
        context.strokePath()
        
        // Arrow head
        drawArrowHead(context: context, at: CGPoint(x: endX, y: endY), angle: aimAngle)
        
        // Check for ball collision
        if let hitBall = checkAimCollision(from: cueBall) {
            // Draw hit point
            let hitPoint = calculateHitPoint(from: cueBall, to: hitBall.point)
            
            context.setFillColor(UIColor.yellow.cgColor)
            context.fillEllipse(in: CGRect(x: hitPoint.x - 8, y: hitPoint.y - 8, width: 16, height: 16))
            
            // Draw trajectory after hit
            drawTrajectory(context: context, from: hitBall.point, hitFrom: cueBall)
        }
    }
    
    private func drawArrowHead(context: CGContext, at point: CGPoint, angle: CGFloat) {
        let arrowLength: CGFloat = 20
        let arrowAngle: CGFloat = .pi / 6
        
        let leftX = point.x - cos(angle - arrowAngle) * arrowLength
        let leftY = point.y - sin(angle - arrowAngle) * arrowLength
        let rightX = point.x - cos(angle + arrowAngle) * arrowLength
        let rightY = point.y - sin(angle + arrowAngle) * arrowLength
        
        context.setFillColor(UIColor.white.cgColor)
        context.move(to: point)
        context.addLine(to: CGPoint(x: leftX, y: leftY))
        context.addLine(to: CGPoint(x: rightX, y: rightY))
        context.closePath()
        context.fillPath()
    }
    
    private func drawTrajectory(context: CGContext, from ball: CGPoint, hitFrom: CGPoint) {
        // Direction after collision (same as line from cue ball to this ball)
        let dx = ball.x - hitFrom.x
        let dy = ball.y - hitFrom.y
        let length = sqrt(dx*dx + dy*dy)
        
        guard length > 0 else { return }
        
        let dirX = dx / length
        let dirY = dy / length
        
        // Calculate trajectory with bounces
        var currentPoint = ball
        var currentDirX = dirX
        var currentDirY = dirY
        
        // Draw up to 2 bounces
        for _ in 0..<2 {
            let endX = currentPoint.x + currentDirX * 400
            let endY = currentPoint.y + currentDirY * 400
            
            // Check for edge collision
            if let (bouncePoint, newDir) = checkEdgeCollision(from: currentPoint, to: CGPoint(x: endX, y: endY)) {
                // Draw line to bounce point
                context.setStrokeColor(UIColor.yellow.cgColor)
                context.setLineWidth(lineWidth - 1)
                context.move(to: currentPoint)
                context.addLine(to: bouncePoint)
                context.strokePath()
                
                // Draw bounce indicator
                context.setFillColor(UIColor.red.cgColor)
                context.fillEllipse(in: CGRect(x: bouncePoint.x - 6, y: bouncePoint.y - 6, width: 12, height: 12))
                
                currentPoint = bouncePoint
                currentDirX = newDir.x
                currentDirY = newDir.y
            } else {
                // No more bounces, draw to end
                context.setStrokeColor(UIColor.yellow.cgColor)
                context.setLineWidth(lineWidth - 1)
                context.move(to: currentPoint)
                context.addLine(to: CGPoint(x: endX, y: endY))
                context.strokePath()
                break
            }
        }
        
        // Check for pocket
        if let nearestPocket = findNearestPocket(from: ball, direction: CGPoint(x: dirX, y: dirY)) {
            context.setStrokeColor(UIColor.magenta.cgColor)
            context.setLineDash(phase: 0, lengths: [8, 4])
            context.move(to: ball)
            context.addLine(to: nearestPocket)
            context.strokePath()
            context.setLineDash(phase: 0, lengths: [])
            
            // Pocket highlight
            context.setFillColor(UIColor.magenta.withAlphaComponent(0.5).cgColor)
            context.fillEllipse(in: CGRect(x: nearestPocket.x - 15, y: nearestPocket.y - 15, width: 30, height: 30))
        }
    }
    
    // MARK: - Collision Detection
    
    private func checkAimCollision(from: CGPoint) -> (point: CGPoint, radius: CGFloat, color: BallColor)? {
        guard !targetBalls.isEmpty else { return nil }
        
        let rayDirX = cos(aimAngle)
        let rayDirY = sin(aimAngle)
        
        var closestBall: (point: CGPoint, radius: CGFloat, color: BallColor)?
        var closestDist: CGFloat = .greatestFiniteMagnitude
        
        // Cue ball radius (estimated)
        let cueRadius: CGFloat = 15
        
        for ball in targetBalls {
            // Vector from cue ball to ball center
            let toCenterX = ball.point.x - from.x
            let toCenterY = ball.point.y - from.y
            
            // Project onto ray
            let dot = toCenterX * rayDirX + toCenterY * rayDirY
            
            // Only check balls in front of us
            if dot < 0 { continue }
            
            // Perpendicular distance from ball center to ray
            let perpX = toCenterX - dot * rayDirX
            let perpY = toCenterY - dot * rayDirY
            let perpDist = sqrt(perpX * perpX + perpY * perpY)
            
            // Check if ray passes through ball (considering both radii)
            let collisionDist = cueRadius + ball.radius
            
            if perpDist <= collisionDist && dot < closestDist {
                closestDist = dot
                closestBall = ball
            }
        }
        
        return closestBall
    }
    
    private func calculateHitPoint(from: CGPoint, to: CGPoint) -> CGPoint {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let length = sqrt(dx*dx + dy*dy)
        
        guard length > 0 else { return from }
        
        // Return midpoint between cue ball and target
        return CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
    }
    
    private func checkEdgeCollision(from: CGPoint, to: CGPoint) -> (CGPoint, CGPoint)? {
        guard let tableRect = tableRect else { return nil }
        
        // Check intersection with table edges
        let edges: [(start: CGPoint, end: CGPoint)] = [
            (CGPoint(x: tableRect.minX, y: tableRect.minY), CGPoint(x: tableRect.maxX, y: tableRect.minY)),
            (CGPoint(x: tableRect.maxX, y: tableRect.minY), CGPoint(x: tableRect.maxX, y: tableRect.maxY)),
            (CGPoint(x: tableRect.maxX, y: tableRect.maxY), CGPoint(x: tableRect.minX, y: tableRect.maxY)),
            (CGPoint(x: tableRect.minX, y: tableRect.maxY), CGPoint(x: tableRect.minX, y: tableRect.minY))
        ]
        
        var closestHit: CGPoint?
        var closestDist: CGFloat = .greatestFiniteMagnitude
        var hitEdgeNormal: CGPoint?
        
        for (i, edge) in edges.enumerated() {
            if let intersection = lineIntersection(from, to, edge.start, edge.end) {
                let dist = hypot(intersection.x - from.x, intersection.y - from.y)
                if dist < closestDist && dist > 10 {
                    closestDist = dist
                    closestHit = intersection
                    
                    // Calculate normal for this edge
                    let edgeDirX = edge.end.x - edge.start.x
                    let edgeDirY = edge.end.y - edge.start.y
                    let edgeLen = sqrt(edgeDirX*edgeDirX + edgeDirY*edgeDirY)
                    
                    // Normal perpendicular to edge
                    if i == 0 || i == 2 {
                        hitEdgeNormal = CGPoint(x: 0, y: i == 0 ? 1 : -1)
                    } else {
                        hitEdgeNormal = CGPoint(x: i == 1 ? -1 : 1, y: 0)
                    }
                }
            }
        }
        
        if let hit = closestHit, let normal = hitEdgeNormal {
            // Reflect direction
            let incoming = CGPoint(x: to.x - from.x, y: to.y - from.y)
            let dot = incoming.x * normal.x + incoming.y * normal.y
            let reflected = CGPoint(
                x: incoming.x - 2 * dot * normal.x,
                y: incoming.y - 2 * dot * normal.y
            )
            let reflLen = sqrt(reflected.x*reflected.x + reflected.y*reflected.y)
            
            return (hit, CGPoint(x: reflected.x / reflLen, y: reflected.y / reflLen))
        }
        
        return nil
    }
    
    private func lineIntersection(_ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, _ p4: CGPoint) -> CGPoint? {
        let d = (p1.x - p2.x) * (p3.y - p4.y) - (p1.y - p2.y) * (p3.x - p4.x)
        guard abs(d) > 0.0001 else { return nil }
        
        let t = ((p1.x - p3.x) * (p3.y - p4.y) - (p1.y - p3.y) * (p3.x - p4.x)) / d
        let u = -((p1.x - p2.x) * (p1.y - p3.y) - (p1.y - p2.y) * (p1.x - p3.x)) / d
        
        if t >= 0 && t <= 1 && u >= 0 && u <= 1 {
            return CGPoint(x: p1.x + t * (p2.x - p1.x), y: p1.y + t * (p2.y - p1.y))
        }
        
        return nil
    }
    
    private func findNearestPocket(from ball: CGPoint, direction: CGPoint) -> CGPoint? {
        var bestPocket: CGPoint?
        var bestScore: CGFloat = -.greatestFiniteMagnitude
        
        for pocket in pockets {
            let toPocketX = pocket.x - ball.x
            let toPocketY = pocket.y - ball.y
            let dist = sqrt(toPocketX*toPocketX + toPocketY*toPocketY)
            
            let dot = direction.x * (toPocketX/dist) + direction.y * (toPocketY/dist)
            
            // Higher score for closer pocket aligned with direction
            let score = dot * 100 - dist * 0.05
            
            if score > bestScore && dot > 0.5 {
                bestScore = score
                bestPocket = pocket
            }
        }
        
        return bestPocket
    }
    
    // MARK: - Helper
    
    private func colorForBall(_ color: BallColor) -> UIColor {
        switch color {
        case .cue: return .white
        case .yellow: return .systemYellow
        case .red: return .systemRed
        case .blue: return .systemBlue
        case .purple: return .systemPurple
        case .orange: return .systemOrange
        case .green: return .systemGreen
        case .brown: return .brown
        case .black: return .darkGray
        }
    }
}