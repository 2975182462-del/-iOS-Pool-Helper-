import UIKit
import ReplayKit
import AVFoundation

class GameOverlayViewController: UIViewController {
    
    // MARK: - Properties
    
    private var replayKitController: RPScreenRecorder?
    private var displayLink: CADisplayLink?
    
    // Views
    private let previewView = UIView()
    private let overlayView = OverlayView()
    private let controlsView = UIView()
    
    // Services
    private let ballDetector = BallDetectionService()
    private let trajectoryCalc = TrajectoryCalculator()
    
    // State
    private var isCapturing = false
    private var lastFrameTime: TimeInterval = 0
    private var frameSkipCounter = 0
    
    // Detection results
    private var cueBall: CGPoint?
    private var targetBalls: [(point: CGPoint, radius: CGFloat, color: BallColor)] = []
    private var tableRect: CGRect?
    private var pockets: [CGPoint] = []
    
    // Aim state
    private var aimAngle: CGFloat = -CGFloat.pi / 2
    private var aimDragStart: CGPoint?
    
    // UI Elements
    private lazy var statusLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        label.textAlignment = .center
        label.layer.cornerRadius = 8
        label.clipsToBounds = true
        return label
    }()
    
    private lazy var toggleButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("🎯 开始", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.8)
        btn.layer.cornerRadius = 25
        btn.titleLabel?.font = .boldSystemFont(ofSize: 16)
        btn.addTarget(self, action: #selector(toggleCapture), for: .touchUpInside)
        return btn
    }()
    
    private lazy var instructionLabel: UILabel = {
        let label = UILabel()
        label.text = "长按屏幕拖动瞄准\n点击按钮开始录屏分析"
        label.font = .systemFont(ofSize: 16)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        label.layer.cornerRadius = 12
        label.clipsToBounds = true
        return label
    }()
    
    private lazy var permissionLabel: UILabel = {
        let label = UILabel()
        label.text = "⚠️ 需要屏幕录制权限\n请在设置中允许录屏"
        label.font = .systemFont(ofSize: 14)
        label.textColor = .systemYellow
        label.textAlignment = .center
        label.numberOfLines = 0
        label.isHidden = true
        return label
    }()
    
    // MARK: - Lifecycle
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupGestures()
        checkPermissions()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Auto-start capture when view appears
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.startCapture()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopCapture()
    }
    
    // MARK: - Setup
    
    private func setupUI() {
        view.backgroundColor = .black
        
        // Preview view (displays captured screen)
        previewView.frame = view.bounds
        previewView.contentMode = .scaleAspectFit
        previewView.backgroundColor = .black
        view.addSubview(previewView)
        
        // Overlay view (draws aiming lines)
        overlayView.frame = view.bounds
        overlayView.backgroundColor = .clear
        overlayView.isUserInteractionEnabled = true
        view.addSubview(overlayView)
        
        // Controls container
        controlsView.frame = CGRect(x: 0, y: view.bounds.height - 160, width: view.bounds.width, height: 160)
        controlsView.backgroundColor = UIColor.black.withAlphaComponent(0.3)
        view.addSubview(controlsView)
        
        // Status label
        statusLabel.frame = CGRect(x: 20, y: 60, width: view.bounds.width - 40, height: 40)
        statusLabel.text = "🟡 等待开始..."
        controlsView.addSubview(statusLabel)
        
        // Toggle button
        toggleButton.frame = CGRect(x: view.bounds.width/2 - 50, y: 20, width: 100, height: 50)
        controlsView.addSubview(toggleButton)
        
        // Instruction label
        instructionLabel.frame = CGRect(x: 40, y: view.bounds.height/2 - 60, width: view.bounds.width - 80, height: 80)
        view.addSubview(instructionLabel)
        
        // Permission label
        permissionLabel.frame = CGRect(x: 40, y: 100, width: view.bounds.width - 80, height: 60)
        view.addSubview(permissionLabel)
    }
    
    private func setupGestures() {
        // Pan gesture for aiming
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGesture.maximumNumberOfTouches = 1
        view.addGestureRecognizer(panGesture)
        
        // Long press for fine aiming
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.2
        view.addGestureRecognizer(longPress)
    }
    
    // MARK: - Permissions
    
    private func checkPermissions() {
        if #available(iOS 15.0, *) {
            RPScreenRecorder.shared().isSampleBufferBeingMonitored { [weak self] isMonitoring in
                DispatchQueue.main.async {
                    self?.permissionLabel.isHidden = isMonitoring
                }
            }
        }
    }
    
    // MARK: - Capture Control
    
    @objc private func toggleCapture() {
        if isCapturing {
            stopCapture()
        } else {
            startCapture()
        }
    }
    
    func startCapture() {
        guard !isCapturing else { return }
        
        let recorder = RPScreenRecorder.shared()
        
        guard recorder.isAvailable else {
            showAlert(title: "不支持", message: "您的设备不支持屏幕录制")
            return
        }
        
        recorder.startCapture { [weak self] sampleBuffer, bufferType, error in
            guard let self = self, error == nil else { return }
            
            self.frameSkipCounter += 1
            if self.frameSkipCounter % 3 != 0 { return } // Process every 3rd frame
            
            self.processFrame(sampleBuffer, bufferType: bufferType)
        } completionHandler: { [weak self] error in
            DispatchQueue.main.async {
                if let error = error {
                    self?.showAlert(title: "录屏失败", message: error.localizedDescription)
                    self?.updateUIState(capturing: false)
                } else {
                    self?.updateUIState(capturing: true)
                    self?.instructionLabel.isHidden = true
                }
            }
        }
    }
    
    func stopCapture() {
        guard isCapturing else { return }
        
        RPScreenRecorder.shared().stopCapture { [weak self] error in
            DispatchQueue.main.async {
                self?.updateUIState(capturing: false)
                self?.permissionLabel.isHidden = true
            }
        }
    }
    
    func pauseCapture() {
        // Pause frame processing but keep capture running
    }
    
    func resumeCapture() {
        // Resume frame processing
    }
    
    private func updateUIState(capturing: Bool) {
        isCapturing = capturing
        toggleButton.setTitle(capturing ? "⏹️ 停止" : "🎯 开始", for: .normal)
        toggleButton.backgroundColor = capturing ? UIColor.systemRed.withAlphaComponent(0.8) : UIColor.systemGreen.withAlphaComponent(0.8)
        statusLabel.text = capturing ? "🟢 分析中..." : "🟡 已停止"
    }
    
    // MARK: - Frame Processing
    
    private func processFrame(_ sampleBuffer: CMSampleBuffer, bufferType: RPSampleBufferType) {
        guard bufferType == .videoApp, let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        let context = CIContext()
        
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        
        DispatchQueue.main.async { [weak self] in
            self?.detectObjects(in: cgImage)
        }
    }
    
    private func detectObjects(in image: CGImage) {
        // Update preview with current frame
        let uiImage = UIImage(cgImage: image)
        previewView.layer.contents = image
        
        // Detect table, balls, etc.
        let results = ballDetector.detect(in: image)
        
        tableRect = results.tableRect
        pockets = results.pockets
        cueBall = results.cueBall
        targetBalls = results.targetBalls
        
        // Update overlay
        overlayView.updateState(
            cueBall: cueBall,
            targetBalls: targetBalls,
            tableRect: tableRect,
            pockets: pockets,
            aimAngle: aimAngle
        )
        
        // Update status
        let ballCount = targetBalls.count
        statusLabel.text = "🟢 检测到 \(ballCount + (cueBall != nil ? 1 : 0)) 个球"
    }
    
    // MARK: - Gesture Handlers
    
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let cueBall = cueBall else { return }
        
        let location = gesture.location(in: view)
        
        switch gesture.state {
        case .began, .changed:
            // Calculate angle from cue ball to touch point
            let dx = location.x - cueBall.x
            let dy = location.y - cueBall.y
            aimAngle = atan2(dy, dx)
            overlayView.updateAimAngle(aimAngle)
            
        default:
            break
        }
    }
    
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        handlePan(UIPanGestureRecognizer())
    }
    
    // MARK: - Helpers
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default))
        present(alert, animated: true)
    }
}