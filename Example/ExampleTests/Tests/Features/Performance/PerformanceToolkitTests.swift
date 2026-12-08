import Testing
@testable import DebugSwift

struct PerformanceToolkitTests {

    @Test("Performance toolkits reuse a single HUD view")
    @MainActor
    func multipleToolkitsReuseWidget() {
        let delegate = WidgetDelegateMock()
        let firstToolkit = PerformanceToolkit(widgetDelegate: delegate)
        let secondToolkit = PerformanceToolkit(widgetDelegate: delegate)

        #expect(firstToolkit.widget === secondToolkit.widget)
    }
}

@MainActor
private final class WidgetDelegateMock: PerformanceWidgetViewDelegate {
    func performanceWidgetView(
        _: PerformanceWidgetView,
        didTapOnSection _: PerformanceSection
    ) {}
}
