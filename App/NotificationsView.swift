import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject private var api: ManhweliaAPI
    @State private var data: NotificationsPayload?
    @State private var error: String?

    var body: some View {
        List {
            if let data {
                if data.unreadCount > 0 {
                    Button("Tümünü okundu işaretle") {
                        Task { try? await api.markAllNotificationsRead(); await load() }
                    }.foregroundStyle(MWTheme.purple)
                }
                ForEach(data.items) { item in
                    Button {
                        Task { try? await api.markNotificationRead(id: item.id); await load() }
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.title ?? "Bildirim").font(MWType.button).foregroundStyle(.primary)
                                Spacer()
                                if item.isRead == 0 { Circle().fill(MWTheme.purple).frame(width: 8, height: 8) }
                            }
                            Text(item.body ?? "").font(MWType.chapter).foregroundStyle(.secondary).lineLimit(3)
                            if let created = item.createdAt { Text(created).font(MWType.chapter).foregroundStyle(.tertiary) }
                        }.padding(.vertical, 5)
                    }
                }
                if data.items.isEmpty { Text("Yeni bildirimin yok.").foregroundStyle(.secondary) }
            } else if let error { Text(error).foregroundStyle(.orange) }
            else { ProgressView().frame(maxWidth: .infinity).listRowBackground(Color.clear) }
        }
        .scrollContentBackground(.hidden).background(MWTheme.background)
        .navigationTitle("Bildirimler").toolbarBackground(MWTheme.background, for: .navigationBar)
        .refreshable { await load() }.task { await load() }
    }

    private func load() async {
        do { data = try await api.notifications(); error = nil }
        catch { self.error = error.localizedDescription }
    }
}
