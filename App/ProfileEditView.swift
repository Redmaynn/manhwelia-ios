import SwiftUI

struct ProfileEditView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var displayName = ""
    @State private var bio = ""
    @State private var color = "#8B5CF6"
    @State private var busy = false
    @State private var message: String?
    private let colors = ["#8B5CF6", "#EC4899", "#38BDF8", "#34D399", "#F59E0B", "#F4F4F5"]

    var body: some View {
        Form {
            Section("Profil") {
                TextField("Görünen ad", text: $displayName).textInputAutocapitalization(.words)
                TextField("Biyografi", text: $bio, axis: .vertical).lineLimit(3...7)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tema rengi")
                    HStack(spacing: 12) {
                        ForEach(colors, id: \.self) { value in
                            Circle().fill(Color(hex: value)).frame(width: 32, height: 32)
                                .overlay(Circle().stroke(color == value ? .white : .clear, lineWidth: 2))
                                .onTapGesture { color = value }
                        }
                    }
                }.padding(.vertical, 5)
            }
            if let message { Text(message).foregroundStyle(.green) }
            Button { Task { await save() } } label: { if busy { ProgressView() } else { Text("Profili kaydet") } }
                .disabled(busy || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .scrollContentBackground(.hidden).background(MWTheme.background)
        .navigationTitle("Profili düzenle").toolbarBackground(MWTheme.background, for: .navigationBar)
        .task {
            if !api.authChecked { await api.loadSession() }
            displayName = api.user?.displayName ?? ""
            color = api.user?.themeColor ?? color
            if let username = api.user?.username {
                do {
                    let profile = try await api.editableProfile(username: username)
                    displayName = profile.displayName ?? displayName
                    bio = profile.bio ?? ""
                    color = profile.themeColor ?? color
                } catch { message = error.localizedDescription }
            }
        }
    }

    private func save() async {
        busy = true; message = nil
        do { try await api.updateProfile(displayName: displayName, bio: bio, themeColor: color); message = "Profil kaydedildi." }
        catch { message = error.localizedDescription }
        busy = false
    }
}

private extension Color {
    init(hex: String) {
        let raw = Int(hex.dropFirst(), radix: 16) ?? 0x8B5CF6
        self.init(red: Double((raw >> 16) & 0xff) / 255, green: Double((raw >> 8) & 0xff) / 255, blue: Double(raw & 0xff) / 255)
    }
}
