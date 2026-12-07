import Foundation

// Shared by the logic test binaries that `Tests/run.sh` builds.

nonisolated(unsafe) var failures = 0
nonisolated(unsafe) var checks = 0

func expect<T: Equatable>(_ name: String, _ actual: T, _ expected: T) {
    checks += 1
    guard actual != expected else { return }
    failures += 1
    print("FAIL  \(name)\n      expected: \(expected)\n      actual:   \(actual)")
}

func finish() -> Never {
    print(failures == 0 ? "PASS  \(checks) checks" : "\(failures) of \(checks) checks failed")
    exit(failures == 0 ? 0 : 1)
}
