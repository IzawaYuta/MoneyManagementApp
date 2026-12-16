
import SwiftUI
import AVFoundation
import Combine

// MARK: - カメラ画面
// ・撮影はシャッターボタンだけ(画面をタップしても撮れない)
// ・設定はフラッシュのオン/オフだけ
// ・1枚撮ったらすぐ onScan を呼ぶ(「Keep」の確認なし)

struct ReceiptCameraView: View {
    let onScan: (UIImage) -> Void
    let onCancel: () -> Void

    @StateObject private var camera = ReceiptCameraModel()
    @State private var flashOn = false
    @Environment(\.openURL) private var openURL
    
    /// ヒント画面を見たかどうか(アプリをインストールして初めて開いたときだけ、自動で出す)
    @AppStorage("hasSeenReceiptHint") private var hasSeenHint = false
    @State private var showHint = false
    @State private var cameraStarted = false
    
    init(
        camera: @autoclosure @escaping () -> ReceiptCameraModel = ReceiptCameraModel(),
        onScan: @escaping (UIImage) -> Void,
        onCancel: @escaping () -> Void
    ) {
        _camera = StateObject(wrappedValue: camera())
        self.onScan = onScan
        self.onCancel = onCancel
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.isAuthorized == true {
                cameraContent
                    .onAppear { camera.run() }   // プレビューが画面に出てから、カメラを動かす
            } else if camera.isAuthorized == false {
                deniedContent
            } else {
                ProgressView().tint(.white)
            }
        }
        .onAppear {
            camera.onCapture = onScan
            if hasSeenHint || camera.isPreviewMode {
                startCameraIfNeeded()
            } else {
                // 初めて開いたときだけ、先にヒントを見せる(カメラの許可の確認は、そのあと)
                showHint = true
            }
        }
        .sheet(isPresented: $showHint, onDismiss: {
            hasSeenHint = true   // 閉じ方に関わらず、見たものとして記録する
            startCameraIfNeeded()
        }) {
            ReceiptHintView()
                .interactiveDismissDisabled(true)
        }
        .onDisappear {
            camera.stop()
        }
    }

    // MARK: 撮影中の画面

    private var cameraContent: some View {
        VStack(spacing: 0) {
            // 上のバー: キャンセル / フラッシュ
            HStack {
                Button("キャンセル") { onCancel() }
                    .foregroundStyle(.white)
                Spacer()
                if camera.hasFlash {
                    Button {
                        flashOn.toggle()
                        camera.setTorch(flashOn)
                    } label: {
                        Image(systemName: flashOn ? "bolt.fill" : "bolt.slash.fill")
                            .font(.title3)
                            .foregroundStyle(flashOn ? Color.yellow : Color.white)
                            .frame(width: 44, height: 44)
                    }
                }
            }
            .padding(.horizontal, 20)
            .frame(height: 56)

            Spacer(minLength: 0)

            // プレビュー(写真と同じ 3:4 で表示する。タップ操作は付けない)
            CameraPreview(session: camera.session)
                .background(Color.white.opacity(0.15))
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay { ReceiptGuideFrame() }
                .allowsHitTesting(false)

            Spacer(minLength: 0)

            // 下のバー: シャッターボタン
            Button {
                camera.capture(flashOn: flashOn)
            } label: {
                ZStack {
                    Circle()
                        .stroke(Color.white, lineWidth: 4)
                        .frame(width: 78, height: 78)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 64, height: 64)
                }
                .opacity(camera.isCapturing ? 0.4 : 1)
            }
            .disabled(camera.isCapturing)
            .padding(.vertical, 24)
        }
    }

    // MARK: カメラが許可されていないとき

    private var deniedContent: some View {
        VStack(spacing: 20) {
            Text("カメラの使用が許可されていません。\n設定アプリでカメラを許可してください。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Button("設定を開く") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .buttonStyle(.borderedProminent)
            Button("キャンセル") { onCancel() }
                .foregroundStyle(.white)
        }
        .padding()
    }
    
    /// カメラを起動する(まだ起動していないときだけ)
    private func startCameraIfNeeded() {
        guard !cameraStarted else { return }
        cameraStarted = true
        camera.start()
    }
}

// MARK: - カメラ本体(AVFoundation)

final class ReceiptCameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {

    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "receipt.camera.session")
    private var device: AVCaptureDevice?
    private var isConfigured = false
    /// Preview 用。true のときはカメラを起動せず、撮影もしない
    var isPreviewMode = false

    /// nil: 確認中 / true: 許可 / false: 未許可
    @Published var isAuthorized: Bool?
    @Published var isCapturing = false
    @Published var hasFlash = false

    var onCapture: ((UIImage) -> Void)?

    func start() {
        guard !isPreviewMode else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        self.configure()
                    } else {
                        self.isAuthorized = false
                    }
                }
            }
        default:
            isAuthorized = false
        }
    }

    func stop() {
        queue.async {
            // ライトが点いたままにならないように消す
            if let dev = self.device, dev.hasTorch, dev.torchMode == .on,
               (try? dev.lockForConfiguration()) != nil {
                dev.torchMode = .off
                dev.unlockForConfiguration()
            }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }
    
    /// カメラの設定だけを行う(まだ動かさない)
    private func configure() {
        queue.async {
            if !self.isConfigured {
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo

                if let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                   let input = try? AVCaptureDeviceInput(device: dev),
                   self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.device = dev

                    // ピントは自動(連続オートフォーカス)
                    if (try? dev.lockForConfiguration()) != nil {
                        if dev.isFocusModeSupported(.continuousAutoFocus) {
                            dev.focusMode = .continuousAutoFocus
                        }
                        dev.unlockForConfiguration()
                    }
                }
                if self.session.canAddOutput(self.output) {
                    self.session.addOutput(self.output)
                }
                self.session.commitConfiguration()
                self.isConfigured = true

                let flash = self.device?.hasFlash ?? false
                Task { @MainActor in self.hasFlash = flash }
            }
            // 設定が終わってから、許可済みにする(これで、画面にプレビューが出る)
            Task { @MainActor in self.isAuthorized = true }
        }
    }
    
    /// プレビューが画面に出たあとで、カメラを動かし始める
    func run() {
        guard !isPreviewMode else { return }
        queue.async {
            if !self.session.isRunning { self.session.startRunning() }
        }
    }
    /// ライトの点灯/消灯(ボタンで切り替え。撮影中は点けたままにする)
    func setTorch(_ on: Bool) {
        guard !isPreviewMode else { return }
        queue.async {
            guard let dev = self.device, dev.hasTorch else { return }
            do {
                try dev.lockForConfiguration()
                dev.torchMode = on ? .on : .off
                dev.unlockForConfiguration()
            } catch {
                print("ライトの切り替えに失敗しました: \(error)")
            }
        }
    }

    func capture(flashOn: Bool) {
        guard !isPreviewMode, !isCapturing else { return }
        isCapturing = true
        queue.async {
            // 縦向きで撮る
            if let connection = self.output.connection(with: .video),
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            let settings = AVCapturePhotoSettings()
            // ライトはボタンで点けたままにしているので、撮影時には発光させない
            if self.output.supportedFlashModes.contains(.off) {
                settings.flashMode = .off
            }
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput,
                                 didFinishProcessingPhoto photo: AVCapturePhoto,
                                 error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            Task { @MainActor in self.isCapturing = false }
            return
        }
        let upright = image.normalizedUp()
        Task { @MainActor in
            self.isCapturing = false
            self.onCapture?(upright)
        }
    }
}

// MARK: - ガイド枠

/// レシートを合わせる枠。枠の外は少し暗くする
struct ReceiptGuideFrame: View {
    
    /// 枠の大きさ(プレビューに対する割合)。レシートは縦長なので、縦を大きくしている
    private let widthRatio: CGFloat = 0.72
    private let heightRatio: CGFloat = 0.88
    private let cornerRadius: CGFloat = 16
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width * widthRatio
            let height = geo.size.height * heightRatio
            let rect = CGRect(
                x: (geo.size.width - width) / 2,
                y: (geo.size.height - height) / 2,
                width: width,
                height: height
            )
            
            ZStack {
                // 枠の外を暗くする(枠の中をくり抜く)
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geo.size))
                    path.addRoundedRect(
                        in: rect,
                        cornerSize: CGSize(width: cornerRadius, height: cornerRadius)
                    )
                }
                .fill(Color.black.opacity(0.45), style: FillStyle(eoFill: true))
                
                // 枠線
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.white.opacity(0.9), lineWidth: 3)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - プレビュー表示

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

// MARK: - 画像の向きをそろえる(文字認識は向きのメタ情報を見ないため)

extension UIImage {
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

extension ReceiptCameraModel {
    /// Preview 用のカメラ(起動しない)
    static func preview(authorized: Bool) -> ReceiptCameraModel {
        let model = ReceiptCameraModel()
        model.isPreviewMode = true
        model.isAuthorized = authorized
        model.hasFlash = true
        return model
    }
}

#Preview("撮影画面") {
    ReceiptCameraView(camera: .preview(authorized: true), onScan: { _ in }, onCancel: {})
}

#Preview("カメラ未許可") {
    ReceiptCameraView(camera: .preview(authorized: false), onScan: { _ in }, onCancel: {})
}
