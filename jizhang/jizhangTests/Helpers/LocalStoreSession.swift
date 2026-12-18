import StoreKitTest
import XCTest

extension XCTestCase {
    func makeLocalStoreSession() throws -> SKTestSession {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        // 非数字内部编号在模拟器上会触发沙盒登录。只调整测试副本，
        // 保留仓库中的商品 ID、价格、周期和本地化配置。
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("storekit")
        var json = try String(contentsOf: url, encoding: .utf8)
        for (index, name) in ["JIZHANG_LIFETIME", "JIZHANG_MONTHLY", "JIZHANG_YEARLY", "jizhang_premium", "JIZHANG"].enumerated() {
            json = json.replacingOccurrences(of: name, with: String(1000000000 + index))
        }
        try json.write(to: file, atomically: true, encoding: .utf8)
        addTeardownBlock { try? FileManager.default.removeItem(at: file) }
        let session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }
}
