import ColoringCore
import DrawTrace
import UIKit

/// A trace page as a paper worksheet: the dots (or numbered stops) the child
/// follows with a pencil, with the green start dots, on one A4 page.
enum TraceWorksheet {
    /// A4 in points.
    static let pageSize = CGSize(width: 595, height: 842)

    static func pdf(_ page: TracePage, title: String) -> Data {
        let bounds = CGRect(origin: .zero, size: pageSize)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { context in
            context.beginPage()
            let cg = context.cgContext
            let titleFont = UIFont(name: "Nunito-Bold", size: 20) ?? .boldSystemFont(ofSize: 20)
            let attributes: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: UIColor(red: 0.243, green: 0.212, blue: 0.329, alpha: 1)]
            let text = NSAttributedString(string: title, attributes: attributes)
            let size = text.size()
            text.draw(at: CGPoint(x: (pageSize.width - size.width) / 2, y: 28))
            // The page's 1200 x 1600 drawing, fitted under the title.
            let area = CGRect(x: 36, y: 70, width: pageSize.width - 72, height: pageSize.height - 106)
            let scale = min(area.width / 1200, area.height / 1600)
            let origin = CGPoint(x: area.midX - 600 * scale, y: area.minY)
            func at(_ p: Point) -> CGPoint { CGPoint(x: origin.x + CGFloat(p.x) * scale, y: origin.y + CGFloat(p.y) * scale) }
            func dot(_ p: Point, _ r: Double, _ color: UIColor) {
                let c = at(p)
                let rr = CGFloat(r) * scale
                cg.setFillColor(color.cgColor)
                cg.fillEllipse(in: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr))
            }
            let grey = UIColor(red: 0.42, green: 0.39, blue: 0.5, alpha: 1)
            let green = UIColor(red: 0.12, green: 0.62, blue: 0.54, alpha: 1)
            switch page.level {
            case .dots:
                for line in page.lines {
                    for p in line.dots { dot(p, TraceRules.dotRadius * 0.8, grey) }
                    dot(line.point(at: 0), TraceRules.startRadius * 0.8, green)
                }
            case .numbers:
                let positions = TraceRules.numberPositions(page.lines)
                let numberFont = UIFont(name: "Nunito-ExtraBold", size: CGFloat(TraceRules.numberSize) * scale) ?? .boldSystemFont(ofSize: 18)
                var n = 0
                for line in page.lines {
                    for (i, p) in line.points.enumerated() {
                        dot(p, i == 0 ? TraceRules.startRadius : TraceRules.stopRadius, i == 0 ? green : grey)
                        if n < positions.count {
                            let label = NSAttributedString(string: String(n + 1), attributes: [.font: numberFont, .foregroundColor: grey])
                            let s = label.size()
                            let c = at(positions[n])
                            label.draw(at: CGPoint(x: c.x - s.width / 2, y: c.y - s.height / 2))
                        }
                        n += 1
                    }
                }
            }
        }
    }

    /// Writes the worksheet to a temporary file for the share sheet.
    static func file(_ page: TracePage, title: String) -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(title) (dots).pdf".replacingOccurrences(of: "/", with: "-"))
        do {
            try pdf(page, title: title).write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
