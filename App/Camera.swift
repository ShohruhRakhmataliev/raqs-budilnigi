import AVFoundation
import SwiftUI
import Vision

/// Front camera and Apple's on-device body pose. Frames are never stored or sent.
final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var counter: Counter
    @Published var body = Body()
    @Published var frame = CGSize(width: 720, height: 1280)
    @Published var failed = false
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera")
    private var front = true

    init(_ mission: Mission) { counter = Counter(mission); super.init() }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { ok in
            guard ok else { DispatchQueue.main.async { self.failed = true }; return }
            self.queue.async { self.setUp() }
        }
    }

    func stop() { queue.async { self.session.stopRunning() } }
    func flip() { queue.async { self.front.toggle(); self.setUp() } }

    private func setUp() {
        session.beginConfiguration()
        session.inputs.forEach(session.removeInput)
        session.outputs.forEach(session.removeOutput)
        session.sessionPreset = .hd1280x720
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: front ? .front : .back),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.failed = true }
            return
        }
        session.addInput(input)
        session.addOutput(output)
        if let c = output.connection(with: .video) {
            if c.isVideoRotationAngleSupported(90) { c.videoRotationAngle = 90 }
            if c.isVideoMirroringSupported { c.automaticallyAdjustsVideoMirroring = false; c.isVideoMirrored = front }
        }
        session.commitConfiguration()
        if !session.isRunning { session.startRunning() }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let px = CMSampleBufferGetImageBuffer(buffer) else { return }
        let size = CGSize(width: CVPixelBufferGetWidth(px), height: CVPixelBufferGetHeight(px))
        let t = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
        let request = VNDetectHumanBodyPoseRequest()
        try? VNImageRequestHandler(cvPixelBuffer: px, orientation: .up).perform([request])
        var b = Body()
        if let points = try? request.results?.first?.recognizedPoints(.all) {
            for (j, name) in Self.names { if let p = points[name], p.confidence > 0.3 { b[j] = CGPoint(x: p.x * size.width, y: (1 - p.y) * size.height) } }
        }
        let found = b
        DispatchQueue.main.async {
            self.frame = size
            self.body = found
            self.counter.feed(found.isEmpty ? nil : found, at: t)
        }
    }

    private static let names: [Joint: VNHumanBodyPoseObservation.JointName] = [
        .lShoulder: .leftShoulder, .rShoulder: .rightShoulder, .lElbow: .leftElbow, .rElbow: .rightElbow,
        .lWrist: .leftWrist, .rWrist: .rightWrist, .lHip: .leftHip, .rHip: .rightHip,
        .lKnee: .leftKnee, .rKnee: .rightKnee, .lAnkle: .leftAnkle, .rAnkle: .rightAnkle]
}

struct Preview: UIViewRepresentable {
    let session: AVCaptureSession
    final class Box: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var video: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
    func makeUIView(context: Context) -> Box {
        let v = Box()
        v.video.session = session
        v.video.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ v: Box, context: Context) {}
}

struct Skeleton: Shape {
    let points: Body, frame: CGSize
    private static let bones: [(Joint, Joint)] = [(.lShoulder, .rShoulder), (.lShoulder, .lElbow), (.lElbow, .lWrist), (.rShoulder, .rElbow), (.rElbow, .rWrist),
        (.lShoulder, .lHip), (.rShoulder, .rHip), (.lHip, .rHip), (.lHip, .lKnee), (.lKnee, .lAnkle), (.rHip, .rKnee), (.rKnee, .rAnkle)]
    func path(in r: CGRect) -> Path {
        let k = max(r.width / frame.width, r.height / frame.height)
        let dx = (r.width - frame.width * k) / 2, dy = (r.height - frame.height * k) / 2
        return Path { p in
            for (a, b) in Self.bones {
                guard let x = points[a], let y = points[b] else { continue }
                p.move(to: CGPoint(x: x.x * k + dx, y: x.y * k + dy))
                p.addLine(to: CGPoint(x: y.x * k + dx, y: y.y * k + dy))
            }
        }
    }
}
