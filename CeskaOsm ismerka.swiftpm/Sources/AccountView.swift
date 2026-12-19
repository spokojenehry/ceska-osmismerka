import SwiftUI
import UIKit
import WebKit

struct AccountView: View {
    @State private var email = ""
    @State private var showInputDiagnostic = false
    @FocusState private var emailFieldIsFocused: Bool
    @State private var code = ""
    @State private var codeRequested = false
    @State private var message = "Účty používají stejný Supabase projekt jako webová osmisměrka."
    @State private var isWorking = false
    @State private var captchaAction: CaptchaAction?

    private var normalizedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Button {
                    showInputDiagnostic = true
                } label: {
                    Label("Diagnostika zadávání textu", systemImage: "keyboard")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Pokračovat jako host")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Hostovský účet se uloží do stejného systému jako na webu. Rozehrané úrovně se pak mohou synchronizovat mezi zařízeními.")
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            emailFieldIsFocused = false
                            captchaAction = .guest
                        } label: {
                            Label("Vytvořit / obnovit hostovský účet", systemImage: "person.crop.circle.badge.checkmark")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .disabled(isWorking)
                    }
                    .padding(16)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Stávající účet")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        TextField("E-mail", text: $email)
                            .keyboardType(.emailAddress)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .submitLabel(.done)
                            .focused($emailFieldIsFocused)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 52)
                            .disabled(isWorking || codeRequested)
                            .accessibilityLabel("E-mail")
                            .accessibilityIdentifier("account.email")
                            .onSubmit { emailFieldIsFocused = false }

                        Divider()

                        if codeRequested {
                            TextField("Jednorázový kód", text: $code)
                                .keyboardType(.numberPad)
                                .textContentType(.oneTimeCode)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 52)
                                .disabled(isWorking)
                            Divider()
                            Button("Ověřit kód") {
                                emailFieldIsFocused = false
                                Task { await verifyCode() }
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .disabled(isWorking || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        } else {
                            Button("Poslat přihlašovací kód") {
                                emailFieldIsFocused = false
                                captchaAction = .email
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .disabled(isWorking || !normalizedEmail.contains("@") || !normalizedEmail.contains("."))
                        }
                    }
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }

                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))

                if isWorking {
                    ProgressView().frame(maxWidth: .infinity)
                }

                Button("Odhlásit", role: .destructive) {
                    emailFieldIsFocused = false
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
                .disabled(isWorking)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .padding(.horizontal, 16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
            }
            .padding(20)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Účet a synchronizace")
        .sheet(item: $captchaAction) { action in
            TurnstileWebView { token in
                Task { await handleCaptcha(token, action: action) }
                captchaAction = nil
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .sheet(isPresented: $showInputDiagnostic) {
            InputDiagnosticView()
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

/// Temporary isolated test: no ScrollView, Form, NavigationLink or FocusState.
private struct InputDiagnosticView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var value = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Test zadávání textu").font(.title2.bold())
            Text("Klepni do pole a zkus napsat několik znaků. Ověř také hardwarovou klávesnici.")
                .fixedSize(horizontal: false, vertical: true)
            TextField("Sem napiš třeba ABC123", text: $value)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .padding(.vertical, 12)
            Text("Zachycený text: \(value.isEmpty ? "— zatím nic —" : value)")
                .font(.headline)
                .textSelection(.enabled)
            Spacer()
            Button("Zavřít") { dismiss() }.frame(maxWidth: .infinity)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}
