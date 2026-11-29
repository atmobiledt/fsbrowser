import SwiftUI

struct GroupAccessView: View {
    @AppStorage("lastGroupIdentifier") private var groupIdentifier = "group.com.example.atmobile"
    @State private var resolvedURL: URL?
    @State private var status: String = "Nhập App Group Identifier đã được cấp quyền cho ứng dụng."
    @State private var showingBrowser = false

    private var isValidFormat: Bool {
        groupIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("group.")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Color(red: 0.04, green: 0.08, blue: 0.16), Color(red: 0.07, green: 0.15, blue: 0.27)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        VStack(alignment: .leading, spacing: 12) {
                            Text("APP GROUP IDENTIFIER")
                                .font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(.cyan)
                            TextField("group.com.example.shared", text: $groupIdentifier)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(.body, design: .monospaced))
                                .padding(15)
                                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12)))
                            Button(action: resolveGroup) {
                                Label("Kết nối App Group", systemImage: "folder.badge.gearshape")
                                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 15)
                            }
                            .buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
                            Text(status)
                                .font(.footnote).foregroundStyle(resolvedURL == nil ? .orange : .green)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(18)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22))
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Chức năng", systemImage: "square.grid.2x2.fill").font(.headline)
                            feature("Duyệt thư mục và thư mục con", icon: "folder")
                            feature("Tìm kiếm file theo tên", icon: "magnifyingglass")
                            feature("Xem trước TXT, JSON và PLIST", icon: "doc.text.magnifyingglass")
                            feature("Chia sẻ / xuất file qua Share Sheet", icon: "square.and.arrow.up")
                            feature("Chỉ đọc dữ liệu trong container được cấp quyền", icon: "lock.shield")
                        }
                        .padding(18)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 22))
                        Text("Lưu ý: nhập đúng nhóm đã được thêm vào App Groups entitlement và provisioning profile của ứng dụng. Không thể dùng ô này để mở App Group của ứng dụng khác nếu chưa được cấp quyền.")
                            .font(.footnote).foregroundStyle(.white.opacity(0.55))
                    }
                    .padding(20)
                }
            }
            .navigationDestination(isPresented: $showingBrowser) {
                if let resolvedURL { DirectoryView(directory: resolvedURL) }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "folder.badge.gearshape")
                    .font(.system(size: 30, weight: .semibold)).foregroundStyle(.cyan)
                    .frame(width: 62, height: 62).background(.cyan.opacity(0.13), in: RoundedRectangle(cornerRadius: 18))
                Spacer()
                Text("iOS 27 READY").font(.caption2.weight(.bold)).tracking(1).padding(8)
                    .background(.green.opacity(0.15), in: Capsule()).foregroundStyle(.green)
            }
            Text("AT AppGroup Explorer").font(.largeTitle.bold())
            Text("Trình quản lý vùng lưu trữ chia sẻ của ứng dụng").foregroundStyle(.white.opacity(0.65))
        }
        .foregroundStyle(.white)
    }

    private func feature(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon).font(.subheadline).foregroundStyle(.white.opacity(0.85))
    }

    private func resolveGroup() {
        let identifier = groupIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard identifier.hasPrefix("group."), identifier.count > 6 else {
            resolvedURL = nil; status = "Identifier không hợp lệ. App Group phải bắt đầu bằng group."; return
        }
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
            resolvedURL = nil
            status = "Không truy cập được nhóm này. Hãy kiểm tra App Groups capability, entitlement, Team và provisioning profile."
            return
        }
        resolvedURL = url
        status = "Đã kết nối container được cấp quyền: \(url.path)"
        showingBrowser = true
    }
}
