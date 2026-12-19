import SwiftUI
import WebKit
import UIKit

struct AccountView: View {
    @State private var email = ""
    @State private var code = ""
    @State private var codeRequested = false
    @State private var message = "Účty používají stejný Supabase projekt jako webová osmisměrka."
    @State private var isWorking = false
    @State private var captchaAction: CaptchaAction?

    private var normalizedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        Form {
            Section("Pokračovat jako host") {
                Text("Hostovský účet se uloží do stejného systému jako na webu. Rozehrané úrovně se pak mohou synchronizovat mezi zařízeními.")
                Button {
                    captchaAction = .guest
                } label: {
                    Label("Vytvořit / obnovit hostovský účet", systemImage: "person.crop.circle.badge.checkmark")
                }
                .disabled(isWorking)
            }

            Section("Stávající účet") {
                EmailAddressField(text: $email, isEnabled: !isWorking && !codeRequested)
                    .frame(height: 38)
                    .accessibilityIdentifier("account.email")

                if codeRequested {
                    TextField("Jednorázový kód", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isWorking)
                    Button("Ověřit kód") {
                        Task { await verifyCode() }
                    }
                    .disabled(isWorking || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    Button("Poslat přihlašovací kód") {
                        captchaAction = .email
                    }
                    .disabled(isWorking || !normalizedEmail.contains("@") || !normalizedEmail.contains("."))
                }
            }

            Section {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if isWorking { ProgressView() }
            }

            Section {
                Button("Odhlásit") {
                    Task {
                        isWorking = true
                        defer { isWorking = false }
                        do {
                            try await SupabaseService.shared.signOut()
                            message = "Odhlášeno."
                            codeRequested = false
                            code = ""
                        } catch {
                            message = error.localizedDescription
                        }
                    }
                }
                .foregroundStyle(.red)
                .disabled(isWorking)
            }
        }
        .navigationTitle("Účet a synchronizace")
        .sheet(item: $captchaAction) { action in
            TurnstileWebView { token in
                Task { await handleCaptcha(token, action: action) }
                captchaAction = nil
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private func handleCaptcha(_ token: String, action: CaptchaAction) async {
        isWorking = true
        defer { isWorking = false }
        do {
            switch action {
            case .guest:
                try await SupabaseService.shared.signInAsGuest(captchaToken: token)
                message = "Hostovský účet je připraven. Postup se může synchronizovat."
            case .email:
                try await SupabaseService.shared.requestEmailCode(normalizedEmail, captchaToken: token)
                codeRequested = true
                message = "Kód jsme poslali na zadanou e-mailovou adresu. Veřejná registrace zůstává vypnutá."
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func verifyCode() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await SupabaseService.shared.verifyEmailCode(
                normalizedEmail,
                code: code.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            message = "Přihlášení proběhlo. Používáš stejný účet jako na webu."
            codeRequested = false
            code = ""
        } catch {
            message = error.localizedDescription
        }
    }
}


/// UIKit-backed email input: reliable software keyboard and hardware-keyboard
/// input in Swift Playgrounds on iPad, while keeping the value SwiftUI-bound.
private struct EmailAddressField: UIViewRepresentable {
    @Binding var text: String
    let isEnabled: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField(frame: .zero)
        field.borderStyle = .roundedRect
        field.placeholder = "E-mail"
        field.keyboardType = .emailAddress
        field.textContentType = .emailAddress
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        field.text = text
        field.isEnabled = isEnabled
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        if field.text != text { field.text = text }
        field.isEnabled = isEnabled
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: EmailAddressField
        init(_ parent: EmailAddressField) { self.parent = parent }

        @objc func changed(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }
    }
}

private enum CaptchaAction: String, Identifiable {
    case guest
    case email
    var id: String { rawValue }
}

private struct TurnstileWebView: UIViewRepresentable {
    let onToken: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onToken: onToken)
    }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "turnstileToken")
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = controller
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.scrollView.isScrollEnabled = false
        webView.loadHTMLString(Self.html, baseURL: URL(string: "https://michapoko.github.io/"))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    private static let html = """
    <!doctype html>
    <html lang="cs">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" async defer></script>
      <style>
        body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #f7f5ef; color: #23364a; font: 16px -apple-system, BlinkMacSystemFont, sans-serif; }
        main { padding: 24px; text-align: center; }
        #widget { display: flex; justify-content: center; margin-top: 18px; }
      </style>
    </head>
    <body>
      <main>
        <h2>Ověření, že nejsi robot</h2>
        <p>Dokonči bezpečnostní kontrolu a vrať se do aplikace.</p>
        <div id="widget"></div>
      </main>
      <script>
        function notify(value) {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.turnstileToken) {
            window.webkit.messageHandlers.turnstileToken.postMessage(value);
          }
        }
        function renderWidget() {
          if (!window.turnstile) { setTimeout(renderWidget, 250); return; }
          window.turnstile.render("#widget", {
            sitekey: "0x4AAAAAAGvt4HN-ZeKyKfeo",
            theme: "light",
            callback: token => notify(token),
            "expired-callback": () => notify("expired"),
            "error-callback": () => notify("expired")
          });
        }
        renderWidget();
      </script>
    </body>
    </html>
    """

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let onToken: (String) -> Void

        init(onToken: @escaping (String) -> Void) {
            self.onToken = onToken
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let token = message.body as? String, !token.isEmpty, token != "expired" else { return }
            DispatchQueue.main.async { self.onToken(token) }
        }
    }
}
