import UIKit

enum ScreenshotCanvasPreset: Int, CaseIterable {
    case iphone69
    case iphone67
    case iphone65

    var title: String {
        switch self {
        case .iphone69: return "6.9″"
        case .iphone67: return "6.7″"
        case .iphone65: return "6.5″"
        }
    }

    var pixelSize: CGSize {
        switch self {
        case .iphone69: return CGSize(width: 1320, height: 2868)
        case .iphone67: return CGSize(width: 1290, height: 2796)
        case .iphone65: return CGSize(width: 1242, height: 2688)
        }
    }
}

@MainActor
enum ScreenshotStudioBackground: Int, CaseIterable {
    case aurora
    case sunset
    case lavender
    case graphite

    var title: String {
        switch self {
        case .aurora: return "Aurora"
        case .sunset: return "Sunset"
        case .lavender: return "Lavender"
        case .graphite: return "Graphite"
        }
    }

    var colors: [UIColor] {
        switch self {
        case .aurora:
            return [
                UIColor(red: 0.04, green: 0.35, blue: 0.52, alpha: 1),
                UIColor(red: 0.16, green: 0.12, blue: 0.43, alpha: 1)
            ]
        case .sunset:
            return [
                UIColor(red: 0.72, green: 0.22, blue: 0.29, alpha: 1),
                UIColor(red: 0.30, green: 0.12, blue: 0.34, alpha: 1)
            ]
        case .lavender:
            return [
                UIColor(red: 0.39, green: 0.25, blue: 0.68, alpha: 1),
                UIColor(red: 0.17, green: 0.15, blue: 0.40, alpha: 1)
            ]
        case .graphite:
            return [UIColor(white: 0.24, alpha: 1), UIColor(white: 0.06, alpha: 1)]
        }
    }
}

@MainActor
struct ScreenshotStudioRenderConfiguration {
    let headline: String
    let caption: String
    let background: ScreenshotStudioBackground
    let canvas: ScreenshotCanvasPreset
    let showsDeviceFrame: Bool
}

@MainActor
enum ScreenshotStudioRenderer {
    static func render(image: UIImage, configuration: ScreenshotStudioRenderConfiguration) -> UIImage {
        let size = configuration.canvas.pixelSize
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        return UIGraphicsImageRenderer(size: size, format: format).image { rendererContext in
            let context = rendererContext.cgContext
            let bounds = CGRect(origin: .zero, size: size)
            drawBackground(configuration.background, in: bounds, context: context)

            let headlineRect = CGRect(
                x: size.width * 0.075,
                y: size.height * 0.075,
                width: size.width * 0.85,
                height: size.height * 0.19
            )
            draw(
                configuration.headline,
                in: headlineRect,
                font: .systemFont(ofSize: size.width * 0.073, weight: .bold),
                color: .white
            )

            let captionRect = CGRect(
                x: size.width * 0.11,
                y: size.height * 0.275,
                width: size.width * 0.78,
                height: size.height * 0.075
            )
            draw(
                configuration.caption,
                in: captionRect,
                font: .systemFont(ofSize: size.width * 0.038, weight: .medium),
                color: UIColor.white.withAlphaComponent(0.82)
            )

            drawDevice(
                image: image,
                in: bounds,
                showsFrame: configuration.showsDeviceFrame,
                context: context
            )
        }
    }

    private static func drawBackground(
        _ background: ScreenshotStudioBackground,
        in bounds: CGRect,
        context: CGContext
    ) {
        let colors = background.colors.map(\.cgColor) as CFArray
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors,
            locations: [0, 1]
        ) else { return }

        context.drawLinearGradient(
            gradient,
            start: .zero,
            end: CGPoint(x: bounds.maxX, y: bounds.maxY),
            options: []
        )

        context.saveGState()
        context.setFillColor(UIColor.white.withAlphaComponent(0.07).cgColor)
        context.fillEllipse(in: CGRect(
            x: bounds.width * 0.68,
            y: bounds.height * 0.24,
            width: bounds.width * 0.58,
            height: bounds.width * 0.58
        ))
        context.restoreGState()
    }

    private static func drawDevice(
        image: UIImage,
        in canvas: CGRect,
        showsFrame: Bool,
        context: CGContext
    ) {
        let deviceWidth = canvas.width * 0.58
        let deviceHeight = deviceWidth * 2.16
        let deviceRect = CGRect(
            x: (canvas.width - deviceWidth) / 2,
            y: canvas.height * 0.385,
            width: deviceWidth,
            height: deviceHeight
        )
        let frameRadius = deviceWidth * 0.14

        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: deviceWidth * 0.025),
            blur: deviceWidth * 0.08,
            color: UIColor.black.withAlphaComponent(0.32).cgColor
        )
        let framePath = UIBezierPath(roundedRect: deviceRect, cornerRadius: frameRadius)
        UIColor(white: 0.025, alpha: 1).setFill()
        framePath.fill()
        context.restoreGState()

        if showsFrame {
            UIColor.white.withAlphaComponent(0.34).setStroke()
            framePath.lineWidth = deviceWidth * 0.012
            framePath.stroke()
        }

        let inset = showsFrame ? deviceWidth * 0.027 : 0
        let screenRect = deviceRect.insetBy(dx: inset, dy: inset)
        let screenRadius = showsFrame ? frameRadius - inset : deviceWidth * 0.1
        let screenPath = UIBezierPath(roundedRect: screenRect, cornerRadius: screenRadius)
        screenPath.addClip()
        image.draw(in: aspectFillRect(for: image.size, inside: screenRect))

        if showsFrame {
            let island = CGRect(
                x: deviceRect.midX - deviceWidth * 0.09,
                y: screenRect.minY + deviceWidth * 0.045,
                width: deviceWidth * 0.18,
                height: deviceWidth * 0.045
            )
            UIColor.black.setFill()
            UIBezierPath(roundedRect: island, cornerRadius: island.height / 2).fill()
        }
    }

    private static func aspectFillRect(for imageSize: CGSize, inside bounds: CGRect) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return bounds }
        let scale = max(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let scaledSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: bounds.midX - scaledSize.width / 2,
            y: bounds.midY - scaledSize.height / 2,
            width: scaledSize.width,
            height: scaledSize.height
        )
    }

    private static func draw(_ text: String, in rect: CGRect, font: UIFont, color: UIColor) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        text.draw(
            in: rect,
            withAttributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: paragraph
            ]
        )
    }
}
