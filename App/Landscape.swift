import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(hex: 0x192C38)
    static let paper = Color(hex: 0xF6F5EF)
}

// Illustrative local clock hours, independent of location permissions.
struct Landscape: View {
    let hour: Int
    var night: Bool { !(6..<19).contains(hour) }
    var twilight: Bool { hour < 9 || hour >= 16 }

    var body: some View {
        let colors = night ? [0x162345,0x405799,0x9192CF,0x5969AA,0x384E88,0x233969,0x142849]
            : twilight ? [0xFFDAAD,0xFFB38A,0xFFF0BD,0xEC9974,0xCD7061,0x994955,0x633748]
            : [0xC0E8EF,0xE0F4ED,0xFFF1C1,0x86C5C2,0x589F9F,0x317880,0x18505D]
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: colors.prefix(3).map(Color.init(hex:))),
                startPoint: .zero, endPoint: CGPoint(x: w * 0.36, y: h)))
            let center = CGPoint(x: w * 0.8, y: h * 0.35)
            func disc(_ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x-r, y: center.y-r, width: 2*r, height: 2*r))
            }
            for radius in [39, 53, 69] {
                context.fill(disc(CGFloat(radius)), with: .color(.white.opacity(0.095)))
            }
            if night {
                for i in 0..<36 {
                    let x = w * (0.48 + 0.52 * CGFloat(i * 31 % 43) / 43)
                    let y = h * CGFloat(i * 17 % 37) / 60
                    let r: CGFloat = i % 5 == 0 ? 2.5 : 1.3
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.8)))
                }
                var moon = context.resolve(Image(systemName: "moon.fill"))
                moon.shading = .color(Color(hex: 0xFFF1C8))
                context.draw(moon, in: CGRect(x: center.x-21,y: center.y-24,width: 46,height: 46))
            } else {
                context.fill(disc(26), with: .color(Color(hex: twilight ? 0xFFF6D2 : 0xFFBD45)))
            }
            let ridges: [[CGFloat]] = [
                [1,1,1,0.96,0.98,0.94,0.8,0.65,0.46,0.62,0.4],
                [1,1,1,1,1,0.97,0.85,0.69,0.7,0.55,0.65],
                [1,1,1,1,1,0.95,0.79,0.72,0.78,0.68,0.56],
                [1,1,1,1,1,1,0.96,0.93,0.84,0.8,0.72]
            ]
            for (layer, heights) in ridges.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for i in 1...100 {
                    let j = (i-1)/10
                    let t = CGFloat(i-j*10)/10
                    let y = heights[j]*(1-t) + heights[j+1]*t
                    let noise = y < 1 ? sin(CGFloat(i*13+layer))*2 + sin(CGFloat(i*5)) : 0
                    path.addLine(to: CGPoint(x: w*CGFloat(i)/100, y: h*y + noise))
                }
                path.addLine(to: CGPoint(x: w, y: h))
                context.fill(path, with: .color(Color(hex: colors[layer+3])))
            }
            for i in 0..<24 {
                let x = w * (0.7 + CGFloat(i)*0.013)
                let y = h * (0.96 - CGFloat(i)*0.009)
                let height = CGFloat(12 + i*11%23) * (0.5 + CGFloat(i)/24)
                var pine = Path()
                for level in 0...2 {
                    let top = y-height + CGFloat(level)*height*0.22
                    let width = height * (0.11 + CGFloat(level)*0.035)
                    pine.move(to: CGPoint(x: x, y: top))
                    pine.addLine(to: CGPoint(x: x-width, y: top+height*0.56))
                    pine.addLine(to: CGPoint(x: x+width, y: top+height*0.56))
                }
                context.fill(pine, with: .color(Color(hex: colors[6])))
            }
        }.accessibilityHidden(true)
    }
}
