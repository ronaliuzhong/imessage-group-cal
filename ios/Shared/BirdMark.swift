import SwiftUI

/// The coucal bird from the app icon (design/app-icon.svg), drawn in the
/// accent color. Same shapes as the website's logo (src/components/logo.tsx).
struct BirdMark: View {
    var body: some View {
        Canvas { context, size in
            // The drawing's own coordinates: the bird spans x 244...574, y 124...270.
            let scale = min(size.width / 330, size.height / 146)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -244, y: -124)
            let ink = GraphicsContext.Shading.color(.accentColor)

            context.fill(Path(ellipseIn: CGRect(x: 277, y: 127, width: 46, height: 46)), with: ink)

            var beak = Path()
            beak.move(to: CGPoint(x: 279, y: 153))
            beak.addLine(to: CGPoint(x: 279, y: 142))
            beak.addLine(to: CGPoint(x: 250, y: 148))
            beak.closeSubpath()
            context.fill(beak, with: ink)

            var tail = Path()
            tail.move(to: CGPoint(x: 300, y: 168))
            tail.addCurve(to: CGPoint(x: 400, y: 205), control1: CGPoint(x: 320, y: 200), control2: CGPoint(x: 360, y: 210))
            tail.addCurve(to: CGPoint(x: 560, y: 260), control1: CGPoint(x: 460, y: 198), control2: CGPoint(x: 520, y: 215))
            context.stroke(tail, with: ink, style: StrokeStyle(lineWidth: 13, lineCap: .round))

            var wing = Path()
            wing.move(to: CGPoint(x: 326, y: 196))
            wing.addCurve(to: CGPoint(x: 466, y: 186), control1: CGPoint(x: 352, y: 160), control2: CGPoint(x: 420, y: 152))
            wing.addCurve(to: CGPoint(x: 326, y: 196), control1: CGPoint(x: 424, y: 180), control2: CGPoint(x: 372, y: 186))
            wing.closeSubpath()
            context.fill(wing, with: ink)
        }
        .aspectRatio(330 / 146, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
