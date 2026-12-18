import Foundation
import WidgetKit

private struct UITestFailingContainerFactory: ModelContainerProviding {
    @MainActor
    func makeContainer(mode: StoreMode) throws -> StoreBootstrapResult {
        let url = URL(fileURLWithPath: "/ui-test/recovery-store.sqlite")
        throw StoreInitializationError.openFailed(
            url,
            NSError(domain: "UITestStore", code: 1, userInfo: [
                NSLocalizedDescriptionKey: AppLocalization.string("模拟账本打开失败")
            ])
        )
    }
}

@MainActor
struct AppEnvironment {
    let containerFactory: any ModelContainerProviding
    let storeMode: StoreMode
    // 内存测试和预览不写入共享选择。常规 UI 测试在应用内保留跨启动的偏好。
    let launchDefaults: UserDefaults?
    let cloudKitService: CloudKitService
    let subscriptionManager: SubscriptionManager
    let recoveryPackageService: RecoveryPackageService
    let now: () -> Date
    let reloadWidgets: () -> Void

    static func automatic() -> AppEnvironment {
        let processInfo = ProcessInfo.processInfo
        let arguments = processInfo.arguments
        let isPreview = processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        let isUnitTest = NSClassFromString("XCTestCase") != nil

        if isPreview || isUnitTest {
            return AppEnvironment(
                containerFactory: ModelContainerFactory(),
                storeMode: .inMemory,
                launchDefaults: nil,
                cloudKitService: CloudKitService(container: nil, startMonitoring: false),
                subscriptionManager: SubscriptionManager(startStoreKit: false),
                recoveryPackageService: RecoveryPackageService(),
                now: Date.init,
                reloadWidgets: {}
            )
        }

        #if DEBUG
        if arguments.contains("--upgrade-local-only") {
            guard let containerURL = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: AppConstants.appGroupIdentifier
            ) else {
                return AppEnvironment(
                    containerFactory: ModelContainerFactory(),
                    storeMode: .recovery(URL(fileURLWithPath: "/upgrade-test/unavailable.sqlite")),
                    launchDefaults: nil,
                    cloudKitService: CloudKitService(container: nil, startMonitoring: false),
                    subscriptionManager: SubscriptionManager(startStoreKit: false),
                    recoveryPackageService: RecoveryPackageService(),
                    now: Date.init,
                    reloadWidgets: {}
                )
            }
            let storeURL = containerURL.appendingPathComponent("upgrade-test.sqlite")
            return AppEnvironment(
                containerFactory: ModelContainerFactory(),
                storeMode: .uiTest(storeURL, reset: arguments.contains("--reset")),
                launchDefaults: UserDefaults(suiteName: AppConstants.appGroupIdentifier),
                cloudKitService: CloudKitService(container: nil, startMonitoring: false),
                subscriptionManager: SubscriptionManager(startStoreKit: false),
                recoveryPackageService: RecoveryPackageService(),
                now: Date.init,
                reloadWidgets: {}
            )
        }
        #endif

        if arguments.contains("--uitesting") {
            if arguments.contains("--recovery-test") {
                return AppEnvironment(
                    containerFactory: UITestFailingContainerFactory(),
                    storeMode: .recovery(URL(fileURLWithPath: "/ui-test/recovery-store.sqlite")),
                    launchDefaults: nil,
                    cloudKitService: CloudKitService(container: nil, startMonitoring: false),
                    subscriptionManager: SubscriptionManager(startStoreKit: false),
                    recoveryPackageService: RecoveryPackageService(),
                    now: Date.init,
                    reloadWidgets: {}
                )
            }
            #if DEBUG
            let testStoreKit = arguments.contains("--storekit-testing")
            #else
            let testStoreKit = false
            #endif
            let storeURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("jizhang-uitest.sqlite")
            return AppEnvironment(
                containerFactory: ModelContainerFactory(),
                storeMode: .uiTest(storeURL, reset: arguments.contains("--reset")),
                launchDefaults: .standard,
                cloudKitService: CloudKitService(container: nil, startMonitoring: false),
                subscriptionManager: SubscriptionManager(startStoreKit: testStoreKit),
                recoveryPackageService: RecoveryPackageService(),
                now: Date.init,
                reloadWidgets: {}
            )
        }

        return AppEnvironment(
            containerFactory: ModelContainerFactory(),
            storeMode: .production,
            launchDefaults: UserDefaults(suiteName: AppConstants.appGroupIdentifier),
            cloudKitService: CloudKitService(),
            subscriptionManager: SubscriptionManager(),
            recoveryPackageService: RecoveryPackageService(),
            now: Date.init,
            reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() }
        )
    }
}
