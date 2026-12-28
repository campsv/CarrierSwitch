import SwiftUI
import UIKit

/// Shows which carrier bundles are on the phone and their versions. This page
/// has no action that changes a file or a link.
struct InstalledBundlesView: View {
    @EnvironmentObject private var model: CarrierSwitchModel
    @State private var query = ""
    @State private var copied = false

    var body: some View {
        List {
            if let report = model.installedBundles {
                Section {
                    if report.slotBundles.isEmpty {
                        note("没有读到卡1 或卡2 的链接。")
                    }
                    ForEach(report.slotBundles, id: \.usedBySlots) { bundle in
                        slotRow(bundle)
                    }
                } header: {
                    Text("正在使用")
                } footer: {
                    Text("版本号取自配置自带的 Info.plist 或 version.plist。")
                }
                locationSection("后来导入或更新的配置", report.userLocation)
                locationSection("系统自带的配置", report.systemLocation)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在读取…")
                        .foregroundColor(Color.csMuted)
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: "名称、代码或版本号")
        .disableAutocorrection(true)
        .navigationTitle("运营商配置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    copied = false
                    model.readInstalledBundles()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .accessibilityLabel("重新读取")
                .disabled(model.isReadingInstalledBundles)

                Button(copied ? "已复制" : "复制") {
                    guard let report = model.installedBundles else { return }
                    UIPasteboard.general.string = CarrierSwitchModel.installedBundlesText(report, includeSystemList: true)
                    copied = true
                }
                .disabled(model.installedBundles == nil || model.isReadingInstalledBundles)
            }
        }
        .onAppear { model.readInstalledBundles() }
    }

    private func locationSection(_ title: String, _ location: CSBundleLocation) -> some View {
        let shown = location.bundles.filter(matches)
        return Section {
            if !location.exists {
                note("这个目录不存在。")
            } else if let problem = location.problem {
                note(problem)
            } else if location.bundles.isEmpty {
                note("没有找到运营商配置。")
            }
            if !location.bundles.isEmpty && shown.isEmpty {
                note("没有符合搜索的配置。")
            }
            ForEach(shown, id: \.path) { bundle in
                bundleRow(bundle)
            }
        } header: {
            Text("\(title)（\(location.bundles.count)）")
        } footer: {
            Text(location.path)
        }
    }

    private func matches(_ bundle: CSInstalledBundle) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        if text.isEmpty { return true }
        let fields = [bundle.name, bundle.version ?? "", knownName(bundle.name) ?? ""] + bundle.aliases
        return fields.contains { $0.localizedCaseInsensitiveContains(text) }
    }

    /// The carrier's name for the four switch targets, nil for everything else.
    private func knownName(_ name: String) -> String? {
        let known = CarrierDescriptor.describe(name).fullName
        return known == name ? nil : known
    }

    private func slotRow(_ bundle: CSInstalledBundle) -> some View {
        let slot = bundle.usedBySlots.first?.intValue ?? 0
        return row(title: "卡\(slot) · \(knownName(bundle.name) ?? bundle.name)", bundle: bundle, details: [bundle.path])
            .accessibilityIdentifier("installed-slot-\(slot)")
    }

    private func bundleRow(_ bundle: CSInstalledBundle) -> some View {
        var details: [String] = []
        if knownName(bundle.name) != nil { details.append(bundle.name) }
        if !bundle.aliases.isEmpty { details.append("代码 " + bundle.aliases.joined(separator: "、")) }
        if let target = bundle.linkTarget, !target.isEmpty { details.append("链接到 " + target) }
        if !bundle.usedBySlots.isEmpty {
            details.append(bundle.usedBySlots.map { "卡\($0)" }.joined(separator: "、") + "正在使用")
        }
        return row(title: knownName(bundle.name) ?? bundle.name, bundle: bundle, details: details)
    }

    private func row(title: String, bundle: CSInstalledBundle, details: [String]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(title)
                Spacer(minLength: 8)
                Text(bundle.version ?? bundle.problem ?? "—")
                    .foregroundColor(bundle.version == nil ? Color.csOrange : Color.csMuted)
                    .multilineTextAlignment(.trailing)
            }
            .font(.subheadline)
            ForEach(details, id: \.self) { detail in
                Text(detail)
                    .font(.caption)
                    .foregroundColor(Color.csMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(Color.csMuted)
    }
}
