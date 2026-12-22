import UIKit
import Capacitor

/// v1.3: アプリ内購入の部品(TenxStorePlugin)を読み込むための画面
class MainViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(TenxStorePlugin())
    }
}
