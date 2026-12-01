import SwiftUI

@MainActor
final class BindingSpy<Value> {
    var value: Value
    private(set) var writes: [Value] = []

    init(_ value: Value) {
        self.value = value
    }

    var binding: Binding<Value> {
        Binding(
            get: { self.value },
            set: {
                self.value = $0
                self.writes.append($0)
            }
        )
    }
}
