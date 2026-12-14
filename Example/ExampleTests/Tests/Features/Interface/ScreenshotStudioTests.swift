@testable import DebugSwift
import UIKit
import XCTest

@MainActor
final class ScreenshotStudioTests: XCTestCase {
    func testCanvasPresetsUsePortraitExportDimensions() {
        for canvas in ScreenshotCanvasPreset.allCases {
            XCTAssertGreaterThan(canvas.pixelSize.width, 0)
            XCTAssertGreaterThan(canvas.pixelSize.height, canvas.pixelSize.width)
        }

        XCTAssertEqual(ScreenshotCanvasPreset.iphone69.pixelSize, CGSize(width: 1320, height: 2868))
        XCTAssertEqual(ScreenshotCanvasPreset.iphone67.pixelSize, CGSize(width: 1290, height: 2796))
        XCTAssertEqual(ScreenshotCanvasPreset.iphone65.pixelSize, CGSize(width: 1242, height: 2688))
    }

    func testRendererExportsPNGAtSelectedCanvasSize() throws {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 180, height: 360)).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 180, height: 360))
        }

        let result = ScreenshotStudioRenderer.render(
            image: source,
            configuration: ScreenshotStudioRenderConfiguration(
                headline: "Your app, in its best light.",
                caption: "Show the moments that matter.",
                background: .aurora,
                canvas: .iphone67,
                showsDeviceFrame: true
            )
        )

        XCTAssertEqual(result.size, ScreenshotCanvasPreset.iphone67.pixelSize)
        XCTAssertNotNil(try XCTUnwrap(result.pngData()))
    }

    func testRendererChangesOutputWhenBackgroundChanges() throws {
        let source = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 200)).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 200))
        }
        let common: (ScreenshotStudioBackground) -> Data = { background in
            ScreenshotStudioRenderer.render(
                image: source,
                configuration: ScreenshotStudioRenderConfiguration(
                    headline: "A headline",
                    caption: "A caption",
                    background: background,
                    canvas: .iphone65,
                    showsDeviceFrame: false
                )
            ).pngData() ?? Data()
        }

        XCTAssertNotEqual(try XCTUnwrap(common(.aurora)), try XCTUnwrap(common(.sunset)))
    }

    func testVisualSnapshotForReview() {
        let source = makeSampleCapture()
        let controller = ScreenshotStudioController(initialImage: source)
        let navigationController = UINavigationController(rootViewController: controller)
        navigationController.overrideUserInterfaceStyle = .dark
        navigationController.navigationBar.overrideUserInterfaceStyle = .dark
        DebugSwiftTheme.apply(to: navigationController.navigationBar)
        let screenBounds = CGRect(x: 0, y: 0, width: 402, height: 874)
        navigationController.view.frame = screenBounds
        navigationController.view.setNeedsLayout()
        navigationController.view.layoutIfNeeded()
        controller.view.layoutIfNeeded()

        let editorImage = UIGraphicsImageRenderer(size: screenBounds.size).image { context in
            navigationController.view.layer.render(in: context.cgContext)
        }
        let editorAttachment = XCTAttachment(image: editorImage)
        editorAttachment.name = "Screenshot Studio editor"
        editorAttachment.lifetime = .keepAlways
        add(editorAttachment)

        let exportImage = ScreenshotStudioRenderer.render(
            image: source,
            configuration: ScreenshotStudioRenderConfiguration(
                headline: "Your app, in its best light.",
                caption: "Show the moments that matter.",
                background: .aurora,
                canvas: .iphone69,
                showsDeviceFrame: true
            )
        )
        let exportAttachment = XCTAttachment(image: exportImage)
        exportAttachment.name = "Screenshot Studio export"
        exportAttachment.lifetime = .keepAlways
        add(exportAttachment)

        XCTAssertTrue(controller.navigationItem.rightBarButtonItem?.isEnabled == true)
        XCTAssertEqual(controller.title, "Screenshot Studio")
    }

    private func makeSampleCapture() -> UIImage {
        let size = CGSize(width: 390, height: 844)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            UIColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))

            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: size.width, height: 180))
            draw("9:41", at: CGPoint(x: 26, y: 35), fontSize: 16, color: .white)
            draw("DebugSwift", at: CGPoint(x: 26, y: 94), fontSize: 29, color: .white, bold: true)
            draw("App diagnostics", at: CGPoint(x: 28, y: 205), fontSize: 16, color: .darkGray)

            let rows = ["Network activity", "Performance", "Interface tools", "Device info"]
            for (index, title) in rows.enumerated() {
                let y = CGFloat(258 + index * 112)
                UIColor.white.setFill()
                UIBezierPath(roundedRect: CGRect(x: 20, y: y, width: 350, height: 88), cornerRadius: 16).fill()
                draw(title, at: CGPoint(x: 38, y: y + 32), fontSize: 18, color: .black, bold: true)
                UIColor.systemGray4.setStroke()
                let divider = UIBezierPath()
                divider.move(to: CGPoint(x: 38, y: y + 65))
                divider.addLine(to: CGPoint(x: 352, y: y + 65))
                divider.stroke()
            }
        }
    }

    private func draw(
        _ text: String,
        at point: CGPoint,
        fontSize: CGFloat,
        color: UIColor,
        bold: Bool = false
    ) {
        (text as NSString).draw(
            at: point,
            withAttributes: [
                .font: UIFont.systemFont(ofSize: fontSize, weight: bold ? .bold : .regular),
                .foregroundColor: color
            ]
        )
    }
}
