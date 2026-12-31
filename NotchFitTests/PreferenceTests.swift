import XCTest

final class PreferenceTests: XCTestCase {
    func testPreviewTracksCurrentAndDraftWithoutMutatingPreferences() {
        let current = Preferences.custom(12, 8)
        let proposed = Preferences.custom(6, 4)
        let before = MenuBarPreviewValues(current)
        let after = MenuBarPreviewValues(proposed)
        XCTAssertGreaterThan(before.effectiveGap, after.effectiveGap)
        XCTAssertGreaterThan(before.effectiveGap, MenuBarPreviewValues(.custom(6, 8)).effectiveGap)
        XCTAssertGreaterThan(before.effectiveGap, MenuBarPreviewValues(.custom(12, 4)).effectiveGap)
        XCTAssertEqual(before.selectionPadding, 8)
        XCTAssertEqual(after.selectionPadding, 4)
        XCTAssertEqual(current, .custom(12, 8))
    }

    func testPreviewMarksMissingAndBoundsExtremeValuesWithoutChangingStoredValue() {
        let missing = MenuBarPreviewValues(.systemDefaults)
        XCTAssertTrue(missing.usesEstimatedDefault)
        XCTAssertEqual(missing.spacing, 12)
        let unusual = Preferences.custom(99, -1)
        let preview = MenuBarPreviewValues(unusual)
        XCTAssertTrue(preview.cappedForPreview)
        XCTAssertEqual(preview.spacing, 48)
        XCTAssertEqual(preview.selectionPadding, 0)
        XCTAssertEqual(unusual, .custom(99, -1))
    }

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
    func testOnlySelectedKeyChangesAndUnsetOtherKeyRemainsAbsent() {
        let mock = MockPreferenceService(values: .init(spacing: .integer(12), padding: .missing))
        var writes: [PreferenceKey] = []
        mock.beforeSet = { key, _ in writes.append(key) }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore())
            .apply(.custom(6, 4), keys: [.spacing])
        XCTAssertTrue(result.succeeded)
        XCTAssertEqual(result.current, .init(spacing: .integer(6), padding: .missing))
        XCTAssertEqual(writes, [.spacing])
        XCTAssertTrue(result.didChange)
    }

    func testNoSelectedKeysReadsWithoutWrites() {
        let mock = MockPreferenceService(values: .custom(9, 17))
        var writes = 0
        mock.beforeSet = { _, _ in writes += 1 }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore())
            .apply(.custom(6, 4), keys: [])
        XCTAssertTrue(result.succeeded)
        XCTAssertEqual(writes, 0)
        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.current, .custom(9, 17))
    }

    func testUnselectedExternalChangeDuringApplyIsPreserved() {
        let mock = MockPreferenceService()
        mock.beforeSet = { [weak mock] key, _ in
            if key == .spacing { mock?.values.padding = .integer(19) }
        }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore())
            .apply(.custom(6, 4), keys: [.spacing])
        XCTAssertTrue(result.succeeded)
        XCTAssertEqual(result.current, .custom(6, 19))
    }

    func testRollbackDoesNotWriteUnselectedExternalValue() {
        let mock = MockPreferenceService()
        var writes: [PreferenceKey] = []
        mock.beforeSet = { [weak mock] key, value in
            writes.append(key)
            if key == .spacing && value == .integer(6) {
                mock?.values.spacing = .integer(7)
                mock?.values.padding = .integer(19)
                throw PreferenceError(message: "Injected partial write")
            }
        }
        let result = PreferenceEngine(service: mock, backup: MemoryBackupStore())
            .apply(.custom(6, 4), keys: [.spacing])
        XCTAssertFalse(result.succeeded)
        XCTAssertEqual(result.current, .custom(12, 19))
        XCTAssertEqual(writes, [.spacing, .spacing])
        XCTAssertTrue(result.message.contains("restored"))
    }

    func testViewModelKeepsCurrentAndAppliesSingleDefault() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Single default applied")
        model.load {
            XCTAssertTrue(model.editedKeys.isEmpty)
            XCTAssertTrue(model.commands.contains("No changes"))
            model.usePreset(6, 4)
            XCTAssertEqual(model.editedKeys, Set(PreferenceKey.allCases))
            model.keepCurrent(.padding)
            model.stageSystemDefault(.spacing)
            XCTAssertEqual(model.editedKeys, [.spacing])
            XCTAssertTrue(model.commands.contains("delete -globalDomain NSStatusItemSpacing"))
            XCTAssertFalse(model.commands.contains("NSStatusItemSelectionPadding"))
            mock.values.padding = .integer(20) // another app changed the untouched value
            model.apply { result in
                XCTAssertTrue(result.succeeded)
                XCTAssertEqual(model.current, .init(spacing: .missing, padding: .integer(20)))
                XCTAssertEqual(model.draft, model.current)
                XCTAssertTrue(model.editedKeys.isEmpty)
                completed.fulfill()
            }
        }
        wait(for: [completed], timeout: 3)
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
        var quitCalled = false
        model.presentLogoutConfirmation = {
            XCTAssertFalse(quitCalled)
            XCTAssertEqual(model.pendingLogoutQuit, true)
            XCTAssertFalse(model.canApply)
            XCTAssertEqual(model.current, .custom(6, 4))
            model.resolveLogout(now: false)
        }
        model.quit = {
            quitCalled = true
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
        model.presentLogoutConfirmation = { XCTFail("Failed operations must not prompt for logout") }
        model.requestLogout = { XCTFail("Failed operations must not request logout") }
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

    func testApplySettingsLaterKeepsAppOpen() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Later")
        model.quit = { XCTFail("Apply Settings must stay open") }
        model.requestLogout = { XCTFail("Later must not request logout") }
        model.presentLogoutConfirmation = {
            XCTAssertEqual(model.pendingLogoutQuit, false)
            XCTAssertEqual(model.current, .custom(6, 4))
            model.resolveLogout(now: false)
            XCTAssertNil(model.pendingLogoutQuit)
            XCTAssertTrue(model.canApply)
            completed.fulfill()
        }
        model.load {
            model.usePreset(6, 4)
            model.apply()
        }
        wait(for: [completed], timeout: 3)
    }

    func testLogOutNowOnlyAfterVerifiedChangesAndExplicitChoice() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Request logout")
        var requests = 0
        model.quit = { XCTFail("Let macOS terminate during logout") }
        model.requestLogout = {
            XCTAssertEqual(model.current, .custom(6, 4))
            XCTAssertFalse(model.busy)
            requests += 1
        }
        model.presentLogoutConfirmation = {
            XCTAssertEqual(requests, 0)
            XCTAssertEqual(model.pendingLogoutQuit, true)
            model.resolveLogout(now: true)
            model.resolveLogout(now: true)
            XCTAssertEqual(requests, 1)
            XCTAssertNil(model.pendingLogoutQuit)
            completed.fulfill()
        }
        model.resolveLogout(now: true)
        XCTAssertEqual(requests, 0)
        model.load {
            model.usePreset(6, 4)
            model.apply(quitAfter: true)
        }
        wait(for: [completed], timeout: 3)
    }

    func testLogoutRequestFailureRetainsVerifiedSettingsAndKeepsAppOpen() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Logout failure")
        model.quit = { XCTFail("Must keep app open on logout request failure") }
        model.requestLogout = { throw PreferenceError(message: "Permission denied") }
        model.presentLogoutConfirmation = {
            model.resolveLogout(now: true)
            XCTAssertTrue(model.failed)
            XCTAssertTrue(model.message.contains("Settings saved"))
            XCTAssertTrue(model.message.contains("Permission denied"))
            XCTAssertEqual(model.current, .custom(6, 4))
            XCTAssertEqual(mock.values, .custom(6, 4))
            XCTAssertTrue(model.canApply)
            completed.fulfill()
        }
        model.load {
            model.usePreset(6, 4)
            model.apply(quitAfter: true)
        }
        wait(for: [completed], timeout: 3)
    }

    func testUnchangedApplyAndQuitDoesNotPrompt() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Quiet quit")
        model.presentLogoutConfirmation = { XCTFail("No actual write; no prompt") }
        model.requestLogout = { XCTFail("No actual write; no logout") }
        model.quit = { completed.fulfill() }
        model.load {
            model.usePreset(6, 4)
            mock.values = .custom(6, 4) // External change before apply means no write required.
            model.apply(quitAfter: true) { result in
                XCTAssertTrue(result.succeeded)
                XCTAssertFalse(result.didChange)
                XCTAssertNil(model.pendingLogoutQuit)
            }
        }
        wait(for: [completed], timeout: 3)
    }

    func testRestorePromptsOnlyWhenValuesActuallyChange() {
        let mock = MockPreferenceService()
        let model = SettingsViewModel(engine: PreferenceEngine(service: mock, backup: MemoryBackupStore()), mock: true)
        let completed = expectation(description: "Restore default prompt")
        model.presentLogoutConfirmation = {
            XCTAssertEqual(model.current, .systemDefaults)
            model.resolveLogout(now: false)
            model.presentLogoutConfirmation = { XCTFail("Already default; no prompt") }
            model.apply(target: .systemDefaults) { result in
                XCTAssertTrue(result.succeeded)
                XCTAssertFalse(result.didChange)
                completed.fulfill()
            }
        }
        model.load { model.apply(target: .systemDefaults) }
        wait(for: [completed], timeout: 3)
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
