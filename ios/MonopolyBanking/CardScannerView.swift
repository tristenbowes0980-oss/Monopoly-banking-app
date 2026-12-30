import SwiftUI
import AVFoundation
import UIKit
import Vision

/// Camera scanner for player cards (once each, during setup) and
/// property cards (during the game). When a player is passed in,
/// their balance pill shows under the banner. If the camera is
/// unavailable or permission is denied, the typed card-code field
/// in setup always works as the fallback.
///
/// The real cards do NOT carry a QR code: each has a black square
/// holding a white pixel-grid pattern, inside colored corner
/// brackets, with the name printed below. So the main path here
/// fingerprints that square (see MarkerScanner below) and reports
/// it as "MARKER:<81 bits>". Plain QR/barcode metadata scanning
/// stays on as a bonus path for any card that does have one.
struct CardScannerView: View {
    var player: Player? = nil
    var propertyCount: Int = 0
    /// Manual fallback: pick the property from the list instead.
    /// Declared before onFound so setup's trailing closure still
    /// binds to onFound.
    var onPickProperty: (() -> Void)? = nil
    var onFound: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cameraDenied = false
    @State private var showingHelp = false
    @State private var statusText = "No code found — point at the black square on the card."
    /// Candidate marker box, normalized (top-left origin) in the
    /// camera buffer, drawn green so he can aim.
    @State private var candidateBox: CGRect? = nil

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if cameraDenied {
                PatternBackground()
                deniedCard
            } else {
                ScannerRepresentable(
                    onFound: { code in
                        onFound(code)
                        dismiss()
                    },
                    onDenied: { cameraDenied = true },
                    onFeedback: { text, box in
                        statusText = text
                        candidateBox = box
                    }
                )
                .ignoresSafeArea()

                scanFrame
                candidateOverlay
            }

            VStack(spacing: 14) {
                topBar
                BannerView(text: "SCAN CARD")
                if let player {
                    BalancePill(player: player, propertyCount: propertyCount)
                }
                Spacer()
                Text(statusText)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.55))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                if let onPickProperty {
                    BlueGlossyButton(title: "👆 PICK PROPERTY", fontSize: 22) {
                        onPickProperty()
                        dismiss()
                    }
                    .frame(maxWidth: 300)
                }
                WhiteGlossyButton(title: "HELP",
                                  systemName: "questionmark.circle.fill",
                                  fontSize: 22) {
                    showingHelp = true
                }
                .frame(maxWidth: 220)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .alert("How scanning works", isPresented: $showingHelp) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text("Fill the white frame with the black square on the card, hold steady, and use good light. The first time you scan a property, type its name and price to link it — after that, the app recognizes the same card on its own. During setup, scan each player's card once to link it. No camera? Type the card code in setup instead.")
        }
    }

    // MARK: - Pieces

    private var topBar: some View {
        HStack {
            CircleIconButton(systemName: "chevron.left") { dismiss() }
            Spacer()
            CircleIconButton(systemName: "gearshape.fill") { showingHelp = true }
        }
    }

    /// White rounded-square frame to fill with the card's black square.
    private var scanFrame: some View {
        RoundedRectangle(cornerRadius: 36, style: .continuous)
            .stroke(Color.white, lineWidth: 6)
            .frame(width: 270, height: 270)
            .shadow(color: Color.black.opacity(0.35), radius: 10, y: 4)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.4), radius: 4, y: 2)
                    .padding(16)
            }
            .offset(y: 30)
    }

    /// Green box around the marker the scanner thinks it sees.
    /// Buffer is 720x1280 portrait; preview fills the screen, so
    /// map with the same aspect-fill math.
    private var candidateOverlay: some View {
        GeometryReader { geo in
            if let box = candidateBox {
                let bufferAspect: CGFloat = 720.0 / 1280.0
                let scale = max(geo.size.width / bufferAspect, geo.size.height)
                let drawnW = bufferAspect * scale
                let offX = (geo.size.width - drawnW) / 2
                let offY = (geo.size.height - scale) / 2
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.green, lineWidth: 5)
                    .frame(width: box.width * drawnW, height: box.height * scale)
                    .position(x: offX + box.midX * drawnW,
                              y: offY + box.midY * scale)
                    .shadow(color: Color.green.opacity(0.8), radius: 8)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var deniedCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(Theme.bgGreenDark)
            Text("Camera is off for this app.")
                .font(.roundedBlack(20))
                .foregroundColor(Theme.ink)
            Text("Type the card code instead, or turn the camera on in Settings.")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
        .padding(24)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.22), radius: 8, y: 4)
        .padding(.horizontal, 32)
    }
}

private struct ScannerRepresentable: UIViewControllerRepresentable {
    var onFound: (String) -> Void
    var onDenied: () -> Void
    var onFeedback: (String, CGRect?) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.onFound = onFound
        controller.onDenied = onDenied
        controller.onFeedback = onFeedback
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}
}

private final class ScannerViewController: UIViewController,
    AVCaptureMetadataOutputObjectsDelegate,
    AVCaptureVideoDataOutputSampleBufferDelegate {
    var onFound: ((String) -> Void)?
    var onDenied: (() -> Void)?
    var onFeedback: ((String, CGRect?) -> Void)?

    private func feedback(_ text: String, box: CGRect? = nil) {
        DispatchQueue.main.async { [weak self] in
            self?.onFeedback?(text, box)
        }
    }

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?

    /// Guards didReport: metadata arrives on the main queue, marker
    /// reads on the video queue, and only the first hit may report.
    private let reportLock = NSLock()
    private var didReport = false

    /// Marker stability state, touched only on videoQueue. A read
    /// must repeat (within a few flipped bits) across several
    /// processed frames before it is trusted and reported.
    private let videoQueue = DispatchQueue(label: "monopoly.marker.video")
    private var lastProcessedAt = Date.distantPast
    private var stableBits: [Bool] = []
    private var stableVotes: [Int] = []
    private var stableFrames = 0
    private var missStreak = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        checkPermission()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [session] in
                session.stopRunning()
            }
        }
    }

    private func checkPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureSession()
                    } else {
                        self?.onDenied?()
                    }
                }
            }
        default:
            onDenied?()
        }
    }

    private func configureSession() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            onDenied?()
            return
        }

        session.beginConfiguration()
        if session.canSetSessionPreset(.hd1280x720) {
            session.sessionPreset = .hd1280x720
        }
        session.addInput(input)

        // Bonus path: real QR/barcodes, if a card ever has one.
        let metadataOutput = AVCaptureMetadataOutput()
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr, .ean13, .ean8, .code128,
                                                  .code39, .upce, .pdf417, .aztec]
        }

        // Main path: raw frames for marker fingerprinting. The Y
        // plane of this format is plain luminance, which is all
        // the black/white grid sampling needs.
        let videoOutput = AVCaptureVideoDataOutput()
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String:
                Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        guard session.canAddOutput(videoOutput) else {
            session.commitConfiguration()
            onDenied?()
            return
        }
        session.addOutput(videoOutput)
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        session.commitConfiguration()

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview

        // Portrait buffers, so Vision points and pixel coordinates
        // line up with what the user sees in the frame.
        applyPortraitRotation(to: preview.connection)
        applyPortraitRotation(to: metadataOutput.connection(with: .video))
        applyPortraitRotation(to: videoOutput.connection(with: .video))

        DispatchQueue.global(qos: .userInitiated).async { [session] in
            session.startRunning()
        }
    }

    private func applyPortraitRotation(to connection: AVCaptureConnection?) {
        guard let connection,
              connection.isVideoRotationAngleSupported(90) else { return }
        connection.videoRotationAngle = 90
    }

    /// Reports a code exactly once, on the main queue.
    private func report(code: String) {
        reportLock.lock()
        let alreadyReported = didReport
        didReport = true
        reportLock.unlock()
        guard !alreadyReported else { return }
        DispatchQueue.main.async { [weak self] in
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self?.onFound?(code)
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = object.stringValue, !value.isEmpty else { return }
        report(code: value)
    }

    // MARK: - Marker frames (videoQueue)

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        // Throttle: a handful of reads per second is plenty, and
        // it keeps Vision off the camera's back.
        let now = Date()
        guard now.timeIntervalSince(lastProcessedAt) >= 0.12 else { return }
        lastProcessedAt = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let read = MarkerScanner.readMarker(in: pixelBuffer)
        guard let bits = read.bits else {
            // A missed frame (glare blink, hand shake) must not
            // wipe steady progress — only a long miss streak does.
            missStreak += 1
            if missStreak > 6 {
                stableFrames = 0
                stableBits = []
                stableVotes = []
            }
            feedback(read.hint, box: read.box)
            return
        }
        missStreak = 0

        if stableFrames > 0, stableBits.count == bits.count,
           MarkerScanner.hammingDistance(bits, stableBits) <= 8 {
            stableFrames += 1
            for index in bits.indices where bits[index] {
                stableVotes[index] += 1
            }
            // Majority vote per cell smooths one-frame flicker.
            stableBits = stableVotes.map { $0 * 2 > stableFrames }
        } else {
            stableFrames = 1
            stableBits = bits
            stableVotes = bits.map { $0 ? 1 : 0 }
        }

        feedback("✅ I see it — hold steady… \(min(stableFrames, 4))/4", box: read.box)
        guard stableFrames >= 4 else { return }
        let bitString = stableBits.map { $0 ? "1" : "0" }.joined()
        report(code: MarkerCode.prefix + bitString)
    }
}

/// Fingerprints the proprietary card marker: a black square with
/// a white pixel-grid pattern inside it. Checked against a photo
/// of a real card, the pattern is a 9x9 grid whose outer ring is
/// all black and whose inner 7x7 cells carry the identity, with
/// cell luminance split cleanly (dark ~35-65, white ~230-240).
///
/// Pipeline per frame:
/// 1. Vision finds candidate rectangles (the black square, but
///    also the card, its colored border, the corner brackets...).
/// 2. Each candidate quad is perspective-normalized by bilinear
///    interpolation across its corners, and the 9x9 cell centers
///    are sampled from the frame's luminance plane.
/// 3. A candidate only counts if it actually looks like the
///    marker: strong black/white contrast, an (almost) all-dark
///    border ring, a mix of black and white inner cells, and few
///    in-between cells. That rejects the card/border/bracket
///    rectangles Vision also returns.
/// The best-scoring candidate wins. Slightly shrunk/grown copies
/// of each quad are tried too, in case Vision's edges sit a
/// little inside or outside the true square.
private enum MarkerScanner {
    static let grid = 9

    static func hammingDistance(_ a: [Bool], _ b: [Bool]) -> Int {
        var distance = 0
        for index in 0..<min(a.count, b.count) where a[index] != b[index] {
            distance += 1
        }
        return distance + abs(a.count - b.count)
    }

    struct Read {
        var bits: [Bool]? = nil
        var hint: String = "No code found — point at the black square on the card."
        var box: CGRect? = nil
    }

    /// Reads the marker if present; otherwise says why not, so
    /// the UI can tell him how to aim. Box is normalized,
    /// top-left origin.
    static func readMarker(in pixelBuffer: CVPixelBuffer) -> Read {
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 10
        request.minimumSize = 0.10
        request.minimumAspectRatio = 0.55
        request.maximumAspectRatio = 1.85
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                            orientation: .up,
                                            options: [:])
        guard (try? handler.perform([request])) != nil,
              let observations = request.results as? [VNRectangleObservation],
              !observations.isEmpty else { return Read() }

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard CVPixelBufferGetPlaneCount(pixelBuffer) >= 1,
              let baseAddress = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)
        else { return Read() }
        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        guard width > 0, height > 0, stride >= width else { return Read() }
        let pixels = baseAddress.assumingMemoryBound(to: UInt8.self)

        func luminance(x: Int, y: Int) -> Double? {
            guard x >= 0, x < width, y >= 0, y < height else { return nil }
            return Double(pixels[y * stride + x])
        }

        var best: (bits: [Bool], score: Int, box: CGRect)?
        var sawSmall = false
        var sawCutOff = false
        var sawCandidate: CGRect? = nil
        var sawGlare = false
        for observation in observations {
            // Vision points are normalized with a bottom-left
            // origin; convert to top-left pixel coordinates.
            let corners = [observation.topLeft, observation.topRight,
                           observation.bottomRight, observation.bottomLeft]
                .map { CGPoint(x: $0.x * CGFloat(width),
                               y: (1 - $0.y) * CGFloat(height)) }
            let box = normalizedBox(corners, width: width, height: height)
            let side = min(distance(corners[0], corners[1]),
                           distance(corners[0], corners[3]))
            if side < CGFloat(width) * 0.13 { sawSmall = true; continue }
            if corners.contains(where: {
                $0.x <= 2 || $0.y <= 2
                    || $0.x >= CGFloat(width - 2)
                    || $0.y >= CGFloat(height - 2)
            }) { sawCutOff = true; continue }
            guard isPlausibleSquare(corners, frameWidth: width, frameHeight: height)
            else { continue }
            sawCandidate = box
            for scale in [1.0, 0.96, 1.04] as [CGFloat] {
                let quad = scaled(corners, by: scale)
                guard let read = sampleGrid(quad: quad, luminance: luminance)
                else { continue }
                if read.glare { sawGlare = true; continue }
                if best == nil || read.score > best!.score {
                    best = (bits: read.bits, score: read.score, box: box)
                }
            }
        }
        if let best {
            return Read(bits: best.bits, hint: "", box: best.box)
        }
        if sawGlare {
            return Read(hint: "Too much glare or too dark — tilt the card a little.",
                        box: sawCandidate)
        }
        if sawCandidate != nil {
            return Read(hint: "Almost — hold the card flat and center the code.",
                        box: sawCandidate)
        }
        if sawCutOff {
            return Read(hint: "Too close — move back a little and center the code.")
        }
        if sawSmall {
            return Read(hint: "I see something small — move closer to the code.")
        }
        return Read()
    }

    private static func normalizedBox(_ corners: [CGPoint],
                                      width: Int, height: Int) -> CGRect {
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: (xs.min() ?? 0) / CGFloat(width),
                      y: (ys.min() ?? 0) / CGFloat(height),
                      width: ((xs.max() ?? 0) - (xs.min() ?? 0)) / CGFloat(width),
                      height: ((ys.max() ?? 0) - (ys.min() ?? 0)) / CGFloat(height))
    }

    /// Roughly square, big enough to sample, inside the frame.
    private static func isPlausibleSquare(_ corners: [CGPoint],
                                          frameWidth: Int,
                                          frameHeight: Int) -> Bool {
        let topWidth = distance(corners[0], corners[1])
        let sideHeight = distance(corners[0], corners[3])
        guard topWidth >= CGFloat(frameWidth) * 0.13,
              sideHeight >= CGFloat(frameWidth) * 0.13 else { return false }
        guard topWidth <= CGFloat(frameWidth) * 0.98,
              sideHeight <= CGFloat(frameHeight) * 0.98 else { return false }
        let ratio = topWidth / sideHeight
        return ratio >= 0.55 && ratio <= 1.85
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x
        let dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    /// Grows/shrinks a quad around its center.
    private static func scaled(_ corners: [CGPoint], by scale: CGFloat) -> [CGPoint] {
        let center = CGPoint(
            x: corners.map(\.x).reduce(0, +) / CGFloat(corners.count),
            y: corners.map(\.y).reduce(0, +) / CGFloat(corners.count)
        )
        return corners.map {
            CGPoint(x: center.x + ($0.x - center.x) * scale,
                    y: center.y + ($0.y - center.y) * scale)
        }
    }

    /// Bilinear point inside the quad at (u, v), each 0...1.
    /// This is the perspective normalization: cell centers land
    /// correctly even when the card is tilted toward the camera.
    private static func point(in quad: [CGPoint], u: CGFloat, v: CGFloat) -> CGPoint {
        let top = CGPoint(x: quad[0].x + (quad[1].x - quad[0].x) * u,
                          y: quad[0].y + (quad[1].y - quad[0].y) * u)
        let bottom = CGPoint(x: quad[3].x + (quad[2].x - quad[3].x) * u,
                             y: quad[3].y + (quad[2].y - quad[3].y) * u)
        return CGPoint(x: top.x + (bottom.x - top.x) * v,
                       y: top.y + (bottom.y - top.y) * v)
    }

    /// Samples the 9x9 grid over a quad and validates the read.
    private static func sampleGrid(
        quad: [CGPoint],
        luminance: (Int, Int) -> Double?
    ) -> (bits: [Bool], score: Int, glare: Bool)? {
        let cellSize = distance(quad[0], quad[1]) / CGFloat(grid)
        let patchStep = max(1, Int(cellSize * 0.07))
        var values: [Double] = []
        values.reserveCapacity(grid * grid)

        for row in 0..<grid {
            for col in 0..<grid {
                let center = point(in: quad,
                                   u: (CGFloat(col) + 0.5) / CGFloat(grid),
                                   v: (CGFloat(row) + 0.5) / CGFloat(grid))
                // Average a small patch around the cell center so
                // noise and slight misalignment don't flip cells.
                var sum = 0.0
                var count = 0
                for dy in -2...2 {
                    for dx in -2...2 {
                        if let value = luminance(Int(center.x) + dx * patchStep,
                                                 Int(center.y) + dy * patchStep) {
                            sum += value
                            count += 1
                        }
                    }
                }
                guard count > 0 else { return nil }
                values.append(sum / Double(count))
            }
        }

        // Adaptive threshold halfway between the dark and bright
        // clusters, so overall lighting level doesn't matter.
        let sorted = values.sorted()
        let darkLevel = sorted[sorted.count / 10]
        let brightLevel = sorted[sorted.count * 9 / 10]
        let contrast = brightLevel - darkLevel
        // Percentile levels + a lower bar: glossy-card glare and
        // dim rooms must not reject a real marker outright.
        guard contrast >= 55, darkLevel <= 125, brightLevel >= 115 else {
            return (bits: [], score: -1, glare: true)
        }
        let threshold = (darkLevel + brightLevel) / 2
        let bits = values.map { $0 > threshold }

        var borderDark = 0
        var innerWhite = 0
        var ambiguous = 0
        for row in 0..<grid {
            for col in 0..<grid {
                let index = row * grid + col
                let isBorder = row == 0 || col == 0
                    || row == grid - 1 || col == grid - 1
                if isBorder {
                    if !bits[index] { borderDark += 1 }
                } else if bits[index] {
                    innerWhite += 1
                }
                if abs(values[index] - threshold) < contrast * 0.22 {
                    ambiguous += 1
                }
            }
        }

        // The real marker: black border ring (32 cells; glare may
        // wash out up to 3), a real mix inside, cells that mostly
        // commit to black or white.
        let totalWhite = bits.filter { $0 }.count
        guard borderDark >= 29,
              totalWhite >= 8, totalWhite <= 45,
              ambiguous <= 10 else { return nil }

        let score = borderDark * 10 - ambiguous * 5
            + Int(min(contrast, 200) / 10)
        return (bits: bits, score: score, glare: false)
    }
}
