import Foundation

struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

func expect(
    _ condition: @autoclosure () -> Bool,
    _ message: String = "Assertion failed",
    file: StaticString = #file,
    line: UInt = #line
) throws {
    if !condition() {
        throw TestFailure(message: "\(file):\(line): \(message)")
    }
}

func require<T>(
    _ value: T?,
    _ message: String = "Unexpected nil",
    file: StaticString = #file,
    line: UInt = #line
) throws -> T {
    guard let value else {
        throw TestFailure(message: "\(file):\(line): \(message)")
    }
    return value
}

@main
@MainActor
struct TestRunnerMain {
    static func main() {
        let allTests =
            ClipboardStoreTests.allTests +
            PickerCatalogTests.allTests +
            SnipperFeaturesTests.allTests
        var passed = 0

        for testCase in allTests {
            do {
                try testCase.run()
                print("PASS: \(testCase.name)")
                passed += 1
            } catch {
                print("FAIL: \(testCase.name) -> \(error)")
            }
        }

        print("\(passed)/\(allTests.count) tests passed")
        if passed != allTests.count {
            exit(1)
        }
    }
}
