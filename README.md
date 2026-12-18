# 简记账 · Simple Ledger

在 iPhone 和 iPad 上记录支出、收入与转账，按账本看预算余量和每月收支。

[官网](https://harrysxu.github.io/show-pages/jizhang-ios/) · [使用帮助](https://harrysxu.github.io/show-pages/jizhang-ios/support.html) · [开发文档](docs/README.md) · [问题反馈](https://github.com/harrysxu/jizhang_ios/issues)

| 预算还剩多少 | 这个月比上月花得多吗 |
|:---:|:---:|
| <img src="docs/images/home.png" width="230" alt="示例账本的预算余量为 528 元，今日支出 34 元"> | <img src="docs/images/comparison.png" width="230" alt="高级版月度对比示例，本月支出 960 元，比上月少 240 元"> |
| 首页同时列出预算内和未纳入预算的支出。 | 高级版可对比自己的账本。免费用户能先看标有示例的预览。 |

两张截图都使用虚构数据。此处介绍仓库中的 2.1.0 版本，商店可下载版本以 [App Store](https://apps.apple.com/app/id6758370188) 为准。

## 账本、预算与购买

- **账本**用于分开记录日常、家庭或旅行的收支。免费版可用 3 个，默认账本和已归档账本都计入。每个账本独立设置币种，金额不会自动换汇。
- **账户**表示现金、银行卡等资金来源。**预算**用于跟踪支出。每个账本可免费设置一个基础预算，自定义账户、更多预算和预算结转另按高级版权益判断。
- **高级版**提供月订阅、年订阅和终身买断。当地价格以 Apple 确认页为准。订阅到期后仍可使用已有账本，已归档的需先取消归档。超过免费额度时仍可逐本导出备份。

## 备份与隐私

账本先保存在设备上。登录 iCloud 且服务可用时，设备间可通过 iCloud 同步。同步可能延迟，删除也可能同步到其他设备。重要记录请单独备份。

高级版支持用 `.jizhang` 文件导入、导出整本账本，也可将流水和报表导出为 CSV，用 Excel 等表格工具打开。导出的文件中可能包含可直接读取的金额和备注，请妥善保管。恢复购买只核验权益，找回账本需要原有数据、备份或同步。

[订阅与恢复](https://harrysxu.github.io/show-pages/jizhang-ios/subscriptions.html) · [隐私政策](https://harrysxu.github.io/show-pages/jizhang-ios/pages/privacy-policy.html) · [服务条款](https://harrysxu.github.io/show-pages/jizhang-ios/pages/terms-of-service.html)

## 本地开发

支持 iOS / iPadOS 17.6 及以上。界面语言为简体中文和英文。主程序采用 SwiftUI、SwiftData 与 StoreKit 2，另含 WidgetKit 和 App Intents。图标依赖通过 Swift Package Manager 解析。

在 macOS 上安装完整的 Xcode，打开 [jizhang.xcodeproj](jizhang/jizhang.xcodeproj)，选择 `jizhang` 方案。也可以在仓库根目录验证无签名构建。

```sh
xcodebuild -project jizhang/jizhang.xcodeproj -scheme jizhang \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$PWD/build/LocalRelease" -jobs 2 \
  CODE_SIGNING_ALLOWED=NO build
python3 scripts/check_localization_catalogs.py
```

首次构建需解析[锁定的依赖](jizhang/jizhang.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved)。真机需匹配主应用、扩展及 App Group 的签名。测试前请看[测试与升级指南](docs/测试指南.md)，仅使用隔离的虚构账本。

[源码导航](docs/技术架构设计.md) · [发布检查](docs/App发布指南.md) · [Phosphor 图标](https://github.com/phosphor-icons/swift)
