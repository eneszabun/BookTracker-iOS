import SwiftUI
import VisionKit

/// Kitabın arkasındaki barkodu okur. Görüntü cihazda işlenir, kaydedilmez.
struct ISBNScannerSheet: View {
    let onFound: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    static var isSupported: Bool { DataScannerViewController.isSupported }

    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isAvailable {
                    Scanner { isbn in
                        onFound(isbn)
                        dismiss()
                    }
                    .ignoresSafeArea(edges: .bottom)
                    .overlay(alignment: .bottom) {
                        Text("Kitabın arkasındaki barkodu göster")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(.black.opacity(0.7), in: Capsule())
                            .padding(.bottom, 40)
                    }
                } else {
                    MessageState(
                        title: "Kamera kullanılamıyor",
                        message: "Barkod okutmak için Ayarlar'dan kamera izni ver ya da ISBN'i arama alanına yaz.",
                        systemImage: "camera",
                        actionTitle: "Ayarları aç"
                    ) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
            .navigationTitle("Barkod okut")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } } }
        }
    }
}

private struct Scanner: UIViewControllerRepresentable {
    let onFound: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13])], isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let onFound: (String) -> Void
        private var isDone = false

        init(onFound: @escaping (String) -> Void) { self.onFound = onFound }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in addedItems {
                guard !isDone, let text = barcode.payloadStringValue, ISBN.isValid(text) else { continue }
                isDone = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onFound(text)
            }
        }
    }
}
