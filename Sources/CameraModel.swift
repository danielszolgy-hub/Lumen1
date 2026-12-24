import AVFoundation
import UIKit

enum CameraAuthState {
    case unknown, granted, denied
}

final class CameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()

    @Published var authState: CameraAuthState = .unknown
    @Published var lastPhoto: UIImage?
    @Published var statusMessage: String?
    @Published var filter: PhotoFilter = .none

    private let output = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "lumen.camera.session")
    private var position: AVCaptureDevice.Position = .back
    private var isConfigured = false

    // MARK: Lifecycle

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async { self.authState = .granted }
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { self.authState = granted ? .granted : .denied }
                if granted { self.run() }
            }
        default:
            DispatchQueue.main.async { self.authState = .denied }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func run() {
        sessionQueue.async {
            if !self.isConfigured {
                self.configureSession()
            }
            if self.isConfigured && !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = camera(for: position),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            show("Could not open the camera")
            return
        }
        session.addInput(input)

        if session.canAddOutput(output) {
            session.addOutput(output)
        }
        session.commitConfiguration()
        isConfigured = true
    }

    private func camera(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }

    // MARK: Actions

    func switchCamera() {
        sessionQueue.async {
            guard self.isConfigured else { return }
            let newPosition: AVCaptureDevice.Position = (self.position == .back) ? .front : .back
            guard let device = self.camera(for: newPosition),
                  let newInput = try? AVCaptureDeviceInput(device: device) else { return }

            self.session.beginConfiguration()
            for input in self.session.inputs {
                self.session.removeInput(input)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.position = newPosition
            }
            self.session.commitConfiguration()
        }
    }

    func capturePhoto() {
        sessionQueue.async {
            guard self.isConfigured else { return }
            if let connection = self.output.connection(with: .video),
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            let settings = AVCapturePhotoSettings()
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: AVCapturePhotoCaptureDelegate

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            show("Capture failed")
            return
        }

        let selected = filter
        DispatchQueue.global(qos: .userInitiated).async {
            let processed = PhotoProcessor.apply(selected, to: image)
            UIImageWriteToSavedPhotosAlbum(processed, nil, nil, nil)
            DispatchQueue.main.async {
                self.lastPhoto = processed
            }
            self.show("Saved to Photos")
        }
    }

    // MARK: Status toast

    private func show(_ message: String) {
        DispatchQueue.main.async {
            self.statusMessage = message
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                if self.statusMessage == message { self.statusMessage = nil }
            }
        }
    }
}
