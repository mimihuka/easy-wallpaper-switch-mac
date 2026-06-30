import SwiftUI

final class DropZoneModel: ObservableObject {
    @Published var palette: Palette = .fallback
    @Published var isHovering: Bool = false
}

struct DropZoneView: View {
    @ObservedObject var model: DropZoneModel

    private let cornerRadius: CGFloat = 18

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(nsColor: fillColor))

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color(nsColor: model.palette.stroke), lineWidth: 1.8)

            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(Color(nsColor: model.palette.stroke))
                .opacity(0.9)
                .scaleEffect(model.isHovering ? 1.08 : 1.0)
        }
        .animation(.easeInOut(duration: 0.18), value: model.isHovering)
        .animation(.easeInOut(duration: 0.2), value: model.palette)
        .padding(2)
    }

    private var fillColor: NSColor {
        model.isHovering ? model.palette.hoverFill : model.palette.tint.withAlphaComponent(0.22)
    }
}
