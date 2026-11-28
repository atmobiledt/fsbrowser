import SwiftUI
import UIKit

/// System information and a per-folder storage breakdown.
struct DeviceInfoView: View {
    @EnvironmentObject private var appModel: AppModel

    @State private var info: DeviceInfo?
    @State private var folderSizes: [String: Int64] = [:]
    @State private var sizingInProgress = false
    @State private var sizeTask: Task<Void, Never>?
    @State private var wqStatus: String = "Checking…"
    @State private var wqDetail: String = ""
    @State private var mhaStatus: String = "Checking…"
    @State private var mhaDetail: String = ""

    var body: some View {
        List {
            if let info = info {
                Section("This iPhone") {
                    DeviceRow(title: "Name", value: info.deviceName)
                    DeviceRow(title: "Model", value: info.modelName)
                    DeviceRow(title: "Model identifier", value: info.modelIdentifier)
                    DeviceRow(title: "iOS", value: "\(info.systemName) \(info.systemVersion)")
                    DeviceRow(title: "Uptime", value: DeviceInfoService.uptimeText(info.uptime))
                }

                Section("Battery") {
                    DeviceRow(
                        title: "Battery",
                        value: DeviceInfoService.batteryText(level: info.batteryLevel, state: info.batteryState)
                    )
                }

                Section("Hardware") {
                    DeviceRow(title: "Memory", value: ByteFormatting.string(for: Int64(info.physicalMemory)))
                    DeviceRow(title: "Processors", value: "\(info.activeProcessorCount) of \(info.processorCount) active")
                }

                Section("Language & Region") {
                    DeviceRow(title: "Locale", value: info.localeIdentifier)
                    DeviceRow(title: "Time zone", value: info.timeZoneIdentifier)
                }

                Section {
                    DeviceStorageCard(info: appModel.storage)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    ForEach(appModel.sandbox) { location in
                        HStack(spacing: 12) {
                            Image(systemName: location.systemImage)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Text(location.name)
                            Spacer()
                            Text(sizeText(for: location.id))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Storage")
                } footer: {
                    Text("Folder sizes are calculated on this device from the files inside each folder.")
                }

                Section("worse_query") {
                    DeviceRow(title: "Status", value: wqStatus)
                    if !wqDetail.isEmpty {
                        Text(wqDetail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }

                Section("MHA-C2 (3105 algorithm)") {
                    DeviceRow(title: "Status", value: mhaStatus)
                    if !mhaDetail.isEmpty {
                        Text(mhaDetail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Text("Requires Bundle ID com.apple.mobile.MobileHouseArrest + enterprise cert.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Section("App") {
                    DeviceRow(title: "Name", value: info.appDisplayName)
                    DeviceRow(title: "Version", value: "\(info.appVersion) (\(info.appBuild))")
                    DeviceRow(title: "Bundle ID", value: info.bundleIdentifier)
                }
            } else {
                ProgressView("Loading device info")
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Device")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    load()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("Refresh")
            }
        }
        .task {
            load()
        }
        .onDisappear {
            sizeTask?.cancel()
            UIDevice.current.isBatteryMonitoringEnabled = false
        }
    }

    private func load() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        info = DeviceInfoService.current()
        loadFolderSizes()
        refreshWQ()
        refreshMHA()
    }

    private func refreshWQ() {
        let result = WorseQueryService.shared.probe()
        wqStatus = result.hasGroup ? "Ready" : "No App Group"
        wqDetail = result.detail
    }

    private func refreshMHA() {
        let mha = MHAService.shared
        mhaStatus = mha.isAvailable ? "Bridge available" : "Bridge unavailable"
        let (ids, err) = mha.enumerate(class: 2, limit: 5)
        if let err = err {
            mhaDetail = "Enumerate error: \(err)"
        } else {
            mhaDetail = "Sample app containers: \(ids.prefix(5).joined(separator: ", "))"
        }
    }

    private func loadFolderSizes() {
        sizeTask?.cancel()
        sizeTask = Task {
            sizingInProgress = true
            defer { sizingInProgress = false }
            let service = appModel.fileSystem
            let locations = appModel.sandbox
            var sizes: [String: Int64] = [:]
            for location in locations {
                do {
                    let size = try await service.folderSize(at: location.url)
                    sizes[location.id] = size
                } catch is CancellationError {
                    return
                } catch {
                    // Leave this row as "Unavailable".
                }
            }
            guard !Task.isCancelled else { return }
            folderSizes = sizes
        }
    }

    private func sizeText(for locationId: String) -> String {
        if let size = folderSizes[locationId] {
            return ByteFormatting.string(for: size)
        }
        if sizingInProgress {
            return "Calculating…"
        }
        return "Unavailable"
    }
}

private struct DeviceRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .font(.subheadline)
    }
}

private struct DeviceStorageCard: View {
    let info: StorageInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "internaldrive")
                    .foregroundStyle(.secondary)
                Text("Device storage")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            Text(info.summary)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.18))
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: max(0, proxy.size.width * info.usedFraction))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
