import Foundation
import Capacitor
import StoreKit

/// v1.3: 料金。ダウンロードは無料 → 14日間は全部の機能を無料で使える → その後は1000円の買い切り。
/// ・無料体験は App Store の「0円のアプリ内購入」(…trial14)で始める(Appleの審査ガイドライン 3.1.1 の決まり)。
///   始めた日は App Store が覚えているので、入れ直しても日数は変わらない
/// ・14日たっても自動で請求されることはない
/// ・有料アプリだったころに買った人(最初に入れたビルドが 100000 より小さい)は、そのままずっと使える
/// 製品IDはバンドルIDのあとに .trial14 / .unlock を付けたもの(日本語版・英語版で別の製品)
@objc(TenxStorePlugin)
public class TenxStorePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "TenxStorePlugin"
    public let jsName = "TenxStore"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "status", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "startTrial", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "buy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "restore", returnType: CAPPluginReturnPromise),
    ]

    static let trialDays = 14
    /// 無料に変えた最初のビルドから、ビルド番号は 100000 + Codemagic の番号になる
    static let freeFromBuild = 100000

    private let defaults = UserDefaults.standard
    private var updates: Task<Void, Never>?
    private var products: [String: Product] = [:]

    private var bundleID: String { Bundle.main.bundleIdentifier ?? "" }
    private var trialID: String { bundleID + ".trial14" }
    private var unlockID: String { bundleID + ".unlock" }
    private var english: Bool { bundleID.lowercased().contains("english") }

    override public func load() {
        updates = Task {
            for await result in StoreKit.Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
            }
        }
    }

    // MARK: - 状態

    private func entitlements() async -> (bought: Bool, trialStart: Date?) {
        var bought = false
        var started: Date?
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.revocationDate == nil else { continue }
            if t.productID == unlockID { bought = true }
            if t.productID == trialID { started = t.originalPurchaseDate }
        }
        return (bought, started)
    }

    /// 有料アプリだったころに買った人か(一度わかったら覚えておく)
    private func paidBefore() async -> Bool {
        if defaults.bool(forKey: "tenx.paidBefore") { return true }
        if defaults.bool(forKey: "tenx.paidBeforeChecked") { return false }
        guard let r = try? await AppTransaction.shared, case .verified(let a) = r else { return false }
        // TestFlight・テスト環境では「1.0」などになるので、本番の App Store だけで判断する
        guard a.environment == .production else { return false }
        defaults.set(true, forKey: "tenx.paidBeforeChecked")
        let v = a.originalAppVersion.trimmingCharacters(in: .whitespaces)
        if let n = Int(v), n < Self.freeFromBuild {
            defaults.set(true, forKey: "tenx.paidBefore")
            return true
        }
        return false
    }

    private func loadProducts() async {
        if products[unlockID] != nil && products[trialID] != nil { return }
        if let list = try? await Product.products(for: [trialID, unlockID]) {
            for p in list { products[p.id] = p }
        }
    }

    private func statusObject() async -> [String: Any] {
        let e = await entitlements()
        let old = e.bought ? false : await paidBefore()
        await loadProducts()
        var plan = "notStarted"
        var daysLeft = 0
        if e.bought || old {
            plan = "unlocked"
        } else if let s = e.trialStart,
                  let end = Calendar.current.date(byAdding: .day, value: Self.trialDays, to: s) {
            let left = end.timeIntervalSinceNow
            if left > 0 {
                plan = "trial"
                daysLeft = Int((left / 86_400).rounded(.up))
            } else {
                plan = "expired"
            }
        }
        return [
            "plan": plan,
            "daysLeft": daysLeft,
            "price": products[unlockID]?.displayPrice ?? "",
            "productsLoaded": products[unlockID] != nil,
            "english": english,
        ]
    }

    @objc func status(_ call: CAPPluginCall) {
        Task { call.resolve(await statusObject()) }
    }

    // MARK: - 購入

    private func purchase(_ id: String, _ call: CAPPluginCall) {
        Task {
            await loadProducts()
            guard let p = products[id] else {
                var o = await statusObject()
                o["message"] = english ? "Could not connect to the App Store. Please try again."
                                       : "App Store に接続できませんでした。もう一度お試しください。"
                call.resolve(o)
                return
            }
            var message = ""
            do {
                switch try await p.purchase() {
                case .success(let result):
                    if case .verified(let t) = result {
                        await t.finish()
                    } else {
                        message = english ? "The purchase could not be verified. Please tap Restore."
                                          : "購入を確認できませんでした。「購入を復元」を押してください。"
                    }
                case .pending:
                    message = english ? "Waiting for approval." : "承認を待っています。承認されると使えるようになります。"
                case .userCancelled:
                    break
                @unknown default:
                    break
                }
            } catch {
                message = english ? "Something went wrong. Please check your connection and try again."
                                  : "手続きができませんでした。通信の状態を確かめて、もう一度お試しください。"
            }
            var o = await statusObject()
            if id == trialID, (o["plan"] as? String) == "expired", message.isEmpty {
                message = english ? "The free trial for this Apple Account has ended."
                                  : "この Apple アカウントの無料体験は終わっています。"
            }
            o["message"] = message
            call.resolve(o)
        }
    }

    @objc func startTrial(_ call: CAPPluginCall) { purchase(trialID, call) }
    @objc func buy(_ call: CAPPluginCall) { purchase(unlockID, call) }

    @objc func restore(_ call: CAPPluginCall) {
        Task {
            var message = ""
            do { try await AppStore.sync() } catch {
                message = english ? "Could not restore. Please check your connection and try again."
                                  : "復元できませんでした。通信の状態を確かめて、もう一度お試しください。"
            }
            defaults.removeObject(forKey: "tenx.paidBeforeChecked")
            var o = await statusObject()
            if message.isEmpty, (o["plan"] as? String) != "unlocked" {
                message = english ? "No purchase was found for this Apple Account."
                                  : "この Apple アカウントでの購入は見つかりませんでした。"
            }
            o["message"] = message
            call.resolve(o)
        }
    }
}
