@MainActor
final class CameraUpdateSpy {
    private let calls = AsyncStream.makeStream(of: Int.self)
    private(set) var callCount = 0

    var currentCount: Int? {
        get async {
            var iterator = calls.stream.makeAsyncIterator()
            return await iterator.next()
        }
    }

    func run() {
        callCount += 1
        calls.continuation.yield(callCount)
    }
}
