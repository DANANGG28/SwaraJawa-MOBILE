import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate, UIDocumentInteractionControllerDelegate {
  private var docController: UIDocumentInteractionController?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "com.example.sjmobile/sertifikat_pdf",
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(false)
          return
        }
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "savePdf":
          guard let typed = args?["bytes"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "INVALID_ARGS", message: "Data PDF kosong.", details: nil))
            return
          }
          let filename = (args?["filename"] as? String) ?? "sertifikat.pdf"
          let safeName = filename.replacingOccurrences(
            of: "[^A-Za-z0-9._-]",
            with: "-",
            options: .regularExpression
          )
          guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            result(FlutterError(code: "SAVE_FAILED", message: "Folder dokumen tidak tersedia.", details: nil))
            return
          }
          let targetUrl = docs.appendingPathComponent(safeName)
          do {
            try typed.data.write(to: targetUrl, options: .atomic)
            result([
              "uri": targetUrl.path,
              "location": "Files/SINAU APP/\(safeName)"
            ])
          } catch {
            result(FlutterError(code: "SAVE_FAILED", message: error.localizedDescription, details: nil))
          }

        case "openPdf":
          guard let path = args?["uri"] as? String, !path.isEmpty else {
            result(false)
            return
          }
          let url = URL(fileURLWithPath: path)
          DispatchQueue.main.async {
            let doc = UIDocumentInteractionController(url: url)
            doc.delegate = self
            self.docController = doc
            if doc.presentPreview(animated: true) {
              result(true)
            } else {
              result(self.presentShareSheet(for: url))
            }
          }

        case "sharePdf":
          guard let path = args?["uri"] as? String, !path.isEmpty else {
            result(false)
            return
          }
          let url = URL(fileURLWithPath: path)
          DispatchQueue.main.async {
            result(self.presentShareSheet(for: url))
          }

        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return ok
  }

  private func topViewController() -> UIViewController? {
    var vc = window?.rootViewController
    while let presented = vc?.presentedViewController {
      vc = presented
    }
    return vc
  }

  private func presentShareSheet(for url: URL) -> Bool {
    guard let top = topViewController() else { return false }
    let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = top.view
      popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
      popover.permittedArrowDirections = []
    }
    top.present(sheet, animated: true)
    return true
  }

  func documentInteractionControllerViewControllerForPreview(_ controller: UIDocumentInteractionController) -> UIViewController {
    return topViewController() ?? window!.rootViewController!
  }
}
