import Foundation
import CoreGraphics

struct SVGGenerator {
    static func generate(
        contourPoints: [CGPoint],
        imageSize: CGSize,
        realWorldWidthMM: Double?,
        realWorldHeightMM: Double?
    ) -> String {
        guard !contourPoints.isEmpty else { return "" }

        let widthMM = realWorldWidthMM ?? Double(imageSize.width) / 3.78
        let heightMM = realWorldHeightMM ?? Double(imageSize.height) / 3.78

        let pathData = catmullRomPath(from: contourPoints, widthMM: widthMM, heightMM: heightMM)

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" \
        viewBox="0 0 \(fmt(widthMM)) \(fmt(heightMM))" \
        width="\(fmt(widthMM))mm" height="\(fmt(heightMM))mm">
          <path d="\(pathData)" fill="none" stroke="black" stroke-width="0.5"/>
        </svg>
        """
    }

    // Converts normalized Vision points (0..1, Y up) into a smooth SVG path
    // using Catmull-Rom → Cubic Bézier conversion.
    private static func catmullRomPath(from points: [CGPoint], widthMM: Double, heightMM: Double) -> String {
        guard points.count >= 3 else { return "" }

        // Scale to mm, flip Y (Vision Y=0 is bottom; SVG Y=0 is top)
        let scaled = points.map { pt in
            CGPoint(x: pt.x * widthMM, y: (1.0 - pt.y) * heightMM)
        }

        let n = scaled.count
        // Wrap-around: prepend last point, append first two
        let pts = [scaled[n - 1]] + scaled + [scaled[0], scaled[1]]

        var d = "M \(fmt(pts[1].x)) \(fmt(pts[1].y))"

        for i in 1..<n {
            let p0 = pts[i - 1]
            let p1 = pts[i]
            let p2 = pts[i + 1]
            let p3 = pts[i + 2]

            let cp1 = CGPoint(
                x: p1.x + (p2.x - p0.x) / 6.0,
                y: p1.y + (p2.y - p0.y) / 6.0
            )
            let cp2 = CGPoint(
                x: p2.x - (p3.x - p1.x) / 6.0,
                y: p2.y - (p3.y - p1.y) / 6.0
            )

            d += " C \(fmt(cp1.x)) \(fmt(cp1.y)), \(fmt(cp2.x)) \(fmt(cp2.y)), \(fmt(p2.x)) \(fmt(p2.y))"
        }

        d += " Z"
        return d
    }

    private static func fmt(_ v: Double) -> String { String(format: "%.3f", v) }
    private static func fmt(_ v: CGFloat) -> String { String(format: "%.3f", Double(v)) }
}
