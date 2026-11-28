import UIKit
import Flutter
import AuthenticationServices

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private var appleSignIn: AppleSignInHandler?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "runa/apple_sign_in", binaryMessenger: controller.binaryMessenger)
      let handler = AppleSignInHandler(window: { [weak self] in self?.window })
      appleSignIn = handler
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "available":
          result(true)
        case "signIn":
          handler.signIn(result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

/// «Iniciar sesión con Apple» sin paquetes externos: devuelve a Flutter el identity token, el nombre y el correo
/// (estos dos solo llegan la primera vez que el usuario autoriza la app).
final class AppleSignInHandler: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
  private let window: () -> UIWindow?
  private var pending: FlutterResult?

  init(window: @escaping () -> UIWindow?) {
    self.window = window
  }

  func signIn(result: @escaping FlutterResult) {
    if pending != nil {
      result(FlutterError(code: "busy", message: "Ya hay un inicio de sesión en curso.", details: nil))
      return
    }
    pending = result
    let request = ASAuthorizationAppleIDProvider().createRequest()
    request.requestedScopes = [.fullName, .email]
    let controller = ASAuthorizationController(authorizationRequests: [request])
    controller.delegate = self
    controller.presentationContextProvider = self
    controller.performRequests()
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    return window() ?? ASPresentationAnchor()
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
    guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
          let data = credential.identityToken,
          let token = String(data: data, encoding: .utf8) else {
      finish(FlutterError(code: "failed", message: "Apple no entregó la sesión.", details: nil))
      return
    }
    let name = [credential.fullName?.givenName, credential.fullName?.familyName]
      .compactMap { $0 }
      .joined(separator: " ")
    finish([
      "identityToken": token,
      "name": name,
      "email": credential.email ?? "",
      "user": credential.user,
    ])
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
    if let auth = error as? ASAuthorizationError, auth.code == .canceled {
      finish(nil)
    } else {
      finish(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
    }
  }

  private func finish(_ value: Any?) {
    let result = pending
    pending = nil
    result?(value)
  }
}
