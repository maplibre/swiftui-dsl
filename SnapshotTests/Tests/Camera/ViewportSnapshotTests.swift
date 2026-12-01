import MapLibreSwiftUI
import Testing

@MainActor
struct ViewportSnapshotTests {
    @Test("Camera and inset changes preserve the expected visible region")
    func insets() async throws {
        // Prepare the map content and completion state.
        var action: (@MainActor () async -> Void)?
        var completed = false
        var actual: String?
        var isExpected = false

        // Compare the rendered map with its reference image.
        try await assertView(waitUntil: { action != nil }, afterSnapshot: {
            let performAction = try #require(action)
            await performAction()
        }, waitUntilAfterAction: { completed }, content: {
            CameraVsInsetPreview(styleURL: demoTilesURL, onReady: { action = $0 }) { result, passed in
                actual = result
                isExpected = passed
                completed = true
            }
            .ignoresSafeArea(.all)
        }, testName: "cameraAndInsetChange()")

        // Verify the resulting map state.
        #expect(isExpected, "Camera and inset result: \(actual ?? "No result")")
    }

    @Test("Resizing the map preserves its bounding box fit")
    func resize() async throws {
        // Prepare the map content and completion state.
        var action: (@MainActor () async -> Void)?
        var completed = false
        var actual: String?
        var isExpected = false

        // Compare the rendered map with its reference image.
        try await assertView(waitUntil: { action != nil }, afterSnapshot: {
            let performAction = try #require(action)
            await performAction()
        }, waitUntilAfterAction: { completed }, content: {
            ResizeVsFitPreview(styleURL: demoTilesURL, onReady: { action = $0 }) { result, passed in
                actual = result
                isExpected = passed
                completed = true
            }
        }, testName: "resizePreservesBoundingBoxFit()")

        // Verify the resulting map state.
        #expect(isExpected, "Bounding box fit result: \(actual ?? "No result")")
    }
}
