import Foundation
import SystemConfiguration

private final class Watch: @unchecked Sendable {
    let continuation: AsyncStream<Void>.Continuation
    var store: SCDynamicStore?

    init(_ continuation: AsyncStream<Void>.Continuation) {
        self.continuation = continuation
    }
}

func networkChanges() -> AsyncStream<Void> {
    AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let watch = Watch(continuation)
        var context = SCDynamicStoreContext(version: 0, info: Unmanaged.passUnretained(watch).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        watch.store = SCDynamicStoreCreate(nil, "Tailcontrol" as CFString, { _, _, info in
            guard let info else { return }
            Unmanaged<Watch>.fromOpaque(info).takeUnretainedValue().continuation.yield()
        }, &context)
        guard let store = watch.store else { return continuation.finish() }

        let patterns = ["State:/Network/Service/[^/]+/IPv4", "State:/Network/Interface"] as CFArray
        SCDynamicStoreSetNotificationKeys(store, nil, patterns)
        SCDynamicStoreSetDispatchQueue(store, .global(qos: .utility))
        continuation.onTermination = { _ in
            if let store = watch.store { SCDynamicStoreSetDispatchQueue(store, nil) }
            watch.store = nil
        }
    }
}
