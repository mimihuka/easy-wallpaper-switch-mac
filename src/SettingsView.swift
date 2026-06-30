import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Form {
            Section("通用") {
                Toggle("开机自启", isOn: $settings.launchAtLogin)
            }
            Section("Drop Zone 位置") {
                Picker("角落", selection: $settings.corner) {
                    ForEach(Corner.allCases) { corner in
                        Text(corner.displayName).tag(corner)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section {
                HStack {
                    Spacer()
                    Button("退出 Easy Wallpaper Switch") {
                        NSApp.terminate(nil)
                    }
                    Spacer()
                }
            } footer: {
                Text("拖动一张图片到屏幕角落弹出的圆角矩形上，即可将其设为当前屏幕的桌面壁纸。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 320)
    }
}
