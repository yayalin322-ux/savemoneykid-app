import WidgetKit
import SwiftUI
import UIKit

struct CarrierEntry: TimelineEntry {
    let date: Date
    let payload: String?
    var photo: Data? = nil
    var style: CarrierWidgetStyle = .photo
}

struct CarrierProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarrierEntry { CarrierEntry(date: .now, payload: nil) }
    func getSnapshot(in context: Context, completion: @escaping (CarrierEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<CarrierEntry>) -> Void) {
        let now = Date()
        completion(Timeline(entries: [entry(at: now)], policy: .after(now.addingTimeInterval(3600))))
    }
    private func entry(at date: Date) -> CarrierEntry {
        let payload = CarrierCode.widgetPayload()
        return CarrierEntry(date: date, payload: payload,
                            photo: payload == nil ? nil : CarrierCode.widgetPhoto(),
                            style: CarrierCode.widgetStyle())
    }
}

struct CarrierWidgetView: View {
    let entry: CarrierEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.redactionReasons) private var redactionReasons
    @Environment(\.colorScheme) private var colorScheme

    private var widgetSize: CarrierWidgetSize {
        switch family {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        default: return .large
        }
    }

    var body: some View {
        Group {
            if let payload = entry.payload, renderingMode == .fullColor, redactionReasons.isEmpty {
                CarrierWidgetContentView(payload: payload, photo: entry.photo,
                                         style: entry.style, size: widgetSize)
            } else {
                // 未開啟或隱私遮蔽時：不顯示文字與私人內容，點一下進 App 設定。
                Image(systemName: "barcode").font(.system(size: 28))
                    .foregroundStyle(entry.style == .dark ? CarrierWidgetColors.yellow : .secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel("未顯示載具，點一下開啟 App")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(CarrierWidgetColors.background(entry.style, dark: colorScheme == .dark), for: .widget)
        .widgetURL(URL(string: "savemoneykid://carrier"))
    }
}

struct SaveMoneyKidWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: CarrierCode.widgetKind, provider: CarrierProvider()) { entry in
            CarrierWidgetView(entry: entry)
        }
        .configurationDisplayName("手機載具")
        .description("手動開啟後，可在主畫面直接出示載具條碼。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct SaveMoneyKidWidgetBundle: WidgetBundle {
    var body: some Widget { SaveMoneyKidWidget() }
}
