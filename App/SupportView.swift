import SwiftUI

struct SupportView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var email = ""
    @State private var category = "other"
    @State private var subject = ""
    @State private var message = ""
    @State private var token: String?
    @State private var challengeVersion = 0
    @State private var busy = false
    @State private var result: String?
    @State private var error: String?
    private let categories = [("other", "Genel"), ("account", "Hesap"), ("technical", "Teknik sorun"), ("chapter", "Bölüm"), ("copyright", "Telif"), ("feedback", "Öneri")]

    var body: some View {
        Form {
            Section("Talep bilgileri") {
                if api.user == nil { Text("Talep göndermek için hesabına giriş yap.").foregroundStyle(MWTheme.muted) }
                Picker("Kategori", selection: $category) { ForEach(categories, id: \.0) { Text($0.1).tag($0.0) } }
                TextField("Konu", text: $subject)
                TextField("Mesaj (en az 10 karakter)", text: $message, axis: .vertical).lineLimit(4...8)
            }
            if api.authCapabilities?.turnstileEnabled == true, let siteKey = api.authCapabilities?.turnstileSiteKey {
                Section("Güvenlik doğrulaması") { TurnstileView(siteKey: siteKey, token: $token).id(challengeVersion).frame(height: 70) }
            }
            if let result { Text(result).foregroundStyle(.green) }
            if let error { Text(error).foregroundStyle(.orange) }
            Button {
                Task {
                    busy = true; error = nil; result = nil
                    do {
                        try await api.submitSupport(email: email, category: category, subject: subject, message: message, turnstileToken: token)
                        result = "Talebin alındı. Destek ekibine iletildi."
                        subject = ""; message = ""; token = nil; challengeVersion += 1
                    } catch { self.error = error.localizedDescription }
                    busy = false
                }
            } label: { if busy { ProgressView() } else { Text("Destek talebi gönder") } }
                .disabled(busy || api.user == nil || subject.count < 3 || subject.count > 160 || message.count < 10 || message.count > 3000 ||
                          (api.authCapabilities?.turnstileEnabled == true && token == nil))
        }
        .scrollContentBackground(.hidden).background(MWTheme.background)
        .navigationTitle("Destek").toolbarBackground(MWTheme.background, for: .navigationBar)
        .task {
            if !api.authChecked { await api.loadSession() }
            if email.isEmpty { email = api.user?.email ?? "" }
        }
    }
}
