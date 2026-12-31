import XCTest

final class PreferenceTests: XCTestCase {
    func testOriginalIsSavedOnlyOnceAndMissingIsPreserved() throws {
        let mock = MockPreferenceService(values: .init(spacing: .missing, padding: .integer(0)))
        let backup = MemoryBackupStore()
        let engine = PreferenceEngine(service: mock, backup: backup)
        let first = try engine.load()
        XCTAssertEqual(first.original.spacing, .missing)
        XCTAssertTrue(engine.apply(.custom(6, 4)).succeeded)
        XCTAssertEqual(try engine.load().original, first.original)
        XCTAssertTrue(engine.apply(first.original).succeeded)
        XCTAssertEqual(mock.values, first.original)
    }
    func testApplyAndVerify() throws {
        let mock = MockPreferenceService()
        let engine = PreferenceEngine(service: mock, backup: MemoryBackupStore())
        XCTAssertTrue(engine.apply(.custom(6, 4)).succeeded)
        XCTAssertEqual(mock.values, .custom(6, 4))
        XCTAssertTrue(engine.apply(.systemDefaults).succeeded)
        XCTAssertEqual(mock.values, .systemDefaults)
    }
    func testPartialFailureRollsBack() {
        let mock = MockPreferenceService()
        mock.beforeSet = { key, value in
            if key == .padding && value == .integer(4) { throw PreferenceError(message: "Write failure") }
        }
        let engine = PreferenceEngine(service: mock, backup: MemoryBackupStore())
        let result = engine.apply(.custom(6, 4))
        XCTAssertFalse(result.succeeded)
        XCTAssertEqual(result.current, .custom(12, 8))
        XCTAssertTrue(result.message.contains("restored"))
    }
    func testVerificationMismatchRollsBack() {
        let mock = MockPreferenceService()
        var reads = 0
        mock.beforeRead = { key in
            reads += 1
            if reads == 3 && key == .spacing { mock.values.spacing = .integer(7) }
        }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore()).apply(.custom(6, 4))
        XCTAssertFalse(result.succeeded)
        XCTAssertEqual(result.current, .custom(12, 8))
        mock.beforeRead = nil
    }
    func testRollbackFailureReported() {
        let mock = MockPreferenceService()
        mock.beforeSet = { key, value in
            if (key == .padding && value == .integer(4)) || (key == .spacing && value == .integer(12)) {
                throw PreferenceError(message: "Injected failure")
            }
        }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore()).apply(.custom(6, 4))
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(result.message.contains("Rollback incomplete"))
    }
    func testInitialReadFailureDoesNotWrite() {
        let mock = MockPreferenceService()
        var writes = 0
        mock.beforeRead = { _ in throw PreferenceError(message: "Read failure") }
        mock.beforeSet = { _, _ in writes += 1 }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore()).apply(.custom(6, 4))
        XCTAssertFalse(result.succeeded)
        XCTAssertEqual(writes, 0)
    }
    func testFileBackupPersistsAcrossInstances() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("original.json")
        let original = Preferences(spacing: .missing, padding: .integer(0))
        try FileBackupStore(url: url).saveOriginal(original)
        let newStore = FileBackupStore(url: url)
        try newStore.saveOriginal(.custom(6, 4))
        XCTAssertEqual(try newStore.original(), original)
    }
    func testViewModelQuitsOnlyAfterVerification() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let quit = expectation(description: "Quit after success")
        model.quit = {
            XCTAssertEqual(model.current, .custom(6, 4))
            XCTAssertFalse(model.busy)
            quit.fulfill()
        }
        model.load {
            model.usePreset(6, 4)
            model.apply(quitAfter: true)
            XCTAssertTrue(model.busy)
            XCTAssertFalse(model.canApply)
        }
        wait(for: [quit], timeout: 3)
    }

    func testViewModelDoesNotQuitOnFailure() {
        let mock = MockPreferenceService()
        mock.beforeSet = { key, value in
            if key == .padding && value == .integer(4) { throw PreferenceError(message: "Injected failure") }
        }
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Failure completion")
        let quit = expectation(description: "Must not quit")
        quit.isInverted = true
        model.quit = { quit.fulfill() }
        model.load {
            model.usePreset(6, 4)
            model.apply(quitAfter: true) { result in
                XCTAssertFalse(result.succeeded)
                XCTAssertTrue(model.failed)
                XCTAssertFalse(model.busy)
                XCTAssertEqual(model.current, .custom(12, 8))
                completed.fulfill()
            }
        }
        wait(for: [completed, quit], timeout: 1)
    }

    func testDefaultsCommandsAndMissing() throws {
        let runner = FakeRunner([
            .init(status: 1, output: "", error: "The domain/default pair of (kCFPreferencesAnyApplication, NSStatusItemSpacing) does not exist"),
            .init(status: 0, output: "Type is integer\n", error: ""),
            .init(status: 0, output: "0\n", error: ""),
            .init(status: 0, output: "", error: ""),
            .init(status: 1, output: "", error: "The domain/default pair of (kCFPreferencesAnyApplication, NSStatusItemSpacing) does not exist")
        ])
        let service = DefaultsPreferenceService(runner: runner)
        XCTAssertEqual(try service.read(.spacing), .missing)
        XCTAssertEqual(try service.read(.padding), .integer(0))
        try service.set(.integer(4), for: .padding)
        try service.set(.missing, for: .spacing)
        XCTAssertEqual(runner.calls[3], ["-currentHost", "write", "-globalDomain", "NSStatusItemSelectionPadding", "-int", "4"])
        XCTAssertEqual(runner.calls[4], ["-currentHost", "delete", "-globalDomain", "NSStatusItemSpacing"])
    }
    func testUnexpectedTypeAndTimeoutFailSafely() {
        let type = DefaultsPreferenceService(runner: FakeRunner([.init(status: 0, output: "Type is string", error: "")]))
        XCTAssertThrowsError(try type.read(.spacing))
        let timeout = DefaultsPreferenceService(runner: FakeRunner([]))
        XCTAssertThrowsError(try timeout.read(.spacing))
    }
}
private final class FakeRunner: CommandRunning {
    var results: [CommandResult]
    var calls: [[String]] = []
    init(_ results: [CommandResult]) { self.results = results }
    func run(_ arguments: [String]) throws -> CommandResult {
        calls.append(arguments)
        guard !results.isEmpty else { throw PreferenceError(message: "Mock timeout") }
        return results.removeFirst()
    }
}
