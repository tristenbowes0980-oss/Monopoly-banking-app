import SwiftUI
import AVFoundation
import UIKit

/// Camera scanner for player cards (once each, during setup) and
/// property cards (during the game). When a player is passed in,
/// their balance pill shows under the banner. If the camera is
/// unavailable or permission is denied, the typed card-code field
/// in setup always works as the fallback.
struct CardScannerView: View {
    var player: Player? = nil
    var propertyCount: Int = 0
    var onFound: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cameraDenied = false
    @State private var showingHelp = false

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
                    onDenied: { cameraDenied = true }
                )
                .ignoresSafeArea()

                scanFrame
            }

            VStack(spacing: 14) {
                topBar
                BannerView(text: "SCAN CARD")
                if let player {
                    BalancePill(player: player, propertyCount: propertyCount)
                }
                Spacer()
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
            Text("Point the camera at the QR code on a property card to buy it or pay rent. During setup, scan each player's card once to link it. No camera? Type the card code in setup instead.")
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

    /// White rounded-square frame with a QR icon in its corner.
    private var scanFrame: some View {
        RoundedRectangle(cornerRadius: 36, style: .continuous)
            .stroke(Color.white, lineWidth: 6)
            .frame(width: 270, height: 270)
            .shadow(color: Color.black.opacity(0.35), radius: 10, y: 4)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "qrcode")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.4), radius: 4, y: 2)
                    .padding(16)
            }
            .offset(y: 30)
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

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.onFound = onFound
        controller.onDenied = onDenied
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}
}

private final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onFound: ((String) -> Void)?
    var onDenied: (() -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didReport = false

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
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            onDenied?()
            return
        }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        output.metadataObjectTypes = [.qr, .ean13, .ean8, .code128, .code39, .upce, .pdf417, .aztec]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview

        DispatchQueue.global(qos: .userInitiated).async { [session] in
            session.startRunning()
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !didReport,
              let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = object.stringValue, !value.isEmpty else { return }
        didReport = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onFound?(value)
    }
}
