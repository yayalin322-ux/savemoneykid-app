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

    private static let ink = Color(red: 0.27, green: 0.23, blue: 0.20)
    private static let yellow = Color(red: 0.96, green: 0.80, blue: 0.32)
    private static let peach = Color(red: 0.93, green: 0.60, blue: 0.55)
    private static let cream = Color(red: 0.97, green: 0.86, blue: 0.65)

    var body: some View {
        content
            .padding(11)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(for: .widget) { background }
            .widgetURL(URL(string: "savemoneykid://carrier"))
    }

    @ViewBuilder private var background: some View {
        switch entry.style {
        case .photo: Color.white
        case .brand: Self.yellow
        case .dark: Self.ink
        }
    }

    @ViewBuilder private var content: some View {
        if let payload = entry.payload, renderingMode == .fullColor, redactionReasons.isEmpty {
            switch entry.style {
            case .photo: photoStyle(payload)
            case .brand: brandStyle(payload)
            case .dark: darkStyle(payload)
            }
        } else {
            // No text or private contents in the widget itself. Tap through for setup.
            Image(systemName: "barcode").font(.system(size: 28))
                .foregroundStyle(entry.style == .dark ? Self.yellow : .secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("未顯示載具，點一下開啟 App")
        }
    }

    private func photoStyle(_ payload: String) -> some View {
        VStack(spacing: 6) {
            photoBox(height: family == .systemSmall ? 40 : 54)
            barcodeCard(payload)
            codeText(payload, color: Self.ink)
        }
    }

    private func brandStyle(_ payload: String) -> some View {
        VStack(spacing: 5) {
            HStack {
                if let data = entry.photo, let img = UIImage(data: data) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: 24, height: 24).clipShape(Circle())
                        .overlay(Circle().stroke(Self.ink, lineWidth: 1.5))
                        .privacySensitive().accessibilityHidden(true)
                } else {
                    Circle().fill(Color(red: 0.98, green: 0.89, blue: 0.86))
                        .overlay(Circle().stroke(Self.ink, lineWidth: 1.5))
                        .frame(width: 20, height: 20)
                }
                Spacer(minLength: 0)
            }
            barcodeCard(payload, bordered: true)
            codeText(payload, color: Self.ink)
        }
    }

    private func darkStyle(_ payload: String) -> some View {
        VStack(spacing: 5) {
            if let data = entry.photo, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: family == .systemSmall ? 18 : 26)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .privacySensitive().accessibilityHidden(true)
            } else {
                RoundedRectangle(cornerRadius: 7)
                    .fill(LinearGradient(colors: [Self.yellow, Self.peach],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(height: family == .systemSmall ? 18 : 26)
            }
            barcodeCard(payload)
            codeText(payload, color: Self.yellow)
        }
    }

    private func photoBox(height: CGFloat) -> some View {
        GeometryReader { geo in
            if let data = entry.photo, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped().privacySensitive().accessibilityHidden(true)
            }
        }
        .background(
            LinearGradient(colors: [Self.cream, Self.peach], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 9)
        )
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .frame(height: height)
    }

    private func barcodeCard(_ payload: String, bordered: Bool = false) -> some View {
        CarrierBarcode(payload: payload)
            .frame(height: family == .systemSmall ? 42 : 48)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                if bordered { RoundedRectangle(cornerRadius: 8).stroke(Self.ink, lineWidth: 1.5) }
            }
            .privacySensitive()
    }

    private func codeText(_ payload: String, color: Color) -> some View {
        Text(payload)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(color)
            .privacySensitive()
    }
}

struct SaveMoneyKidWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: CarrierCode.widgetKind, provider: CarrierProvider()) { entry in
            CarrierWidgetView(entry: entry)
        }
        .configurationDisplayName("手機載具")
        .description("手動開啟後，可在主畫面直接出示載具條碼。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct SaveMoneyKidWidgetBundle: WidgetBundle {
    var body: some Widget { SaveMoneyKidWidget() }
}
