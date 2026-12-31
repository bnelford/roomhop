@preconcurrency import AVFoundation
import UIKit
import UniformTypeIdentifiers

/// Scans a room sign's QR code, or takes a room or share link from the clipboard.
final class ScannerViewController: UIViewController {
    private let onLink: (SignLink) -> Void
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "scanner")
    private let preview = AVCaptureVideoPreviewLayer()
    private let message = UILabel()
    private let settingsButton = UIButton(configuration: .gray())
    private var finished = false

    init(onLink: @escaping (SignLink) -> Void) {
        self.onLink = onLink
        super.init(nibName: nil, bundle: nil)
        title = "Scan a room sign"
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.url.identifier, UTType.plainText.identifier])
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })

        preview.session = session
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)

        message.textColor = .white
        message.font = .preferredFont(forTextStyle: .body)
        message.adjustsFontForContentSizeCategory = true
        message.numberOfLines = 0
        message.textAlignment = .center

        settingsButton.setTitle("Open Settings", for: .normal)
        settingsButton.isHidden = true
        settingsButton.addAction(UIAction { _ in
            UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
        }, for: .primaryActionTriggered)

        // The system paste button reads the clipboard without a permission prompt.
        let paste = UIPasteControl(configuration: UIPasteControl.Configuration())
        paste.target = self

        let stack = UIStackView(arrangedSubviews: [message, settingsButton, paste])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 20)
        stack.backgroundColor = .black.withAlphaComponent(0.6)
        stack.layer.cornerRadius = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: safe.leadingAnchor, constant: 16),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 480),
            stack.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -16),
        ])
        startCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview.frame = view.bounds
        // The coordinator-free way to keep the picture upright on a rotated iPad or iPhone.
        if let orientation = view.window?.windowScene?.interfaceOrientation,
           let connection = preview.connection, connection.isVideoOrientationSupported {
            connection.videoOrientation = AVCaptureVideoOrientation(rawValue: orientation.rawValue) ?? .portrait
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        sessionQueue.async { [session] in session.stopRunning() }
    }

    private func startCamera() {
        message.text = "Point the camera at the QR code on a room sign, or paste a RoomHop link."
        Task {
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                message.text = "RoomHop can’t use the camera. Allow it in Settings, or paste a RoomHop link."
                settingsButton.isHidden = false
                return
            }
            let output = AVCaptureMetadataOutput()
            guard let camera = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: camera),
                  session.canAddInput(input), session.canAddOutput(output) else {
                message.text = "No camera is available. You can paste a RoomHop link instead."
                return
            }
            session.addInput(input)
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = [.qr]
            view.setNeedsLayout()
            sessionQueue.async { [session] in session.startRunning() }
        }
    }

    private func handle(_ text: String) {
        guard !finished else { return }
        guard let link = SignLink(text) else {
            message.text = "That isn’t a RoomHop room sign or schedule link."
            return
        }
        finished = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss(animated: true) { [onLink] in onLink(link) }
    }

    override func paste(itemProviders: [NSItemProvider]) {
        guard let provider = itemProviders.first else { return }
        if provider.canLoadObject(ofClass: URL.self) {
            _ = provider.loadObject(ofClass: URL.self) { [weak self] url, _ in
                DispatchQueue.main.async { self?.handle(url?.absoluteString ?? "") }
            }
        } else {
            _ = provider.loadObject(ofClass: String.self) { [weak self] text, _ in
                DispatchQueue.main.async { self?.handle(text ?? "") }
            }
        }
    }
}

extension ScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
        if let text = objects.lazy.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first { handle(text) }
    }
}
