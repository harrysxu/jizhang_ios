# 简记账文档

[项目首页](../README.md) · [技术支持](https://harrysxu.github.io/show-pages/jizhang-ios/support.html) · [购买与退款](https://harrysxu.github.io/show-pages/jizhang-ios/subscriptions.html)

## 2.1.0 开发与维护

| 要做的事 | 从这里开始 |
|---|---|
| 编译 App、Widget 或检查依赖 | [本地开发](../README.md#本地开发) |
| 修改账本、账户、预算、交易、购买或中英文显示 | [源码与数据边界](技术架构设计.md) |
| 检查升级、恢复购买、CSV、界面与辅助功能 | [测试与升级指南](测试指南.md) |
| 准备截图、核对隐私清单、签名、提审及回退 | [发布检查](App发布指南.md) |

工程配置、源码和测试为当前实现依据。版本 2.1.0 的应用界面提供简体中文与英文，繁体中文仅用于商店和官网。公开链接在[项目首页](../README.md)维护。

## 2.0 历史记录

以下文档按原日期保留，便于追查数据兼容和设计决策。旧版价格、测试数和实施状态仅适用于各自记录的版本。

| 日期 | 主题 | 记录 |
|---|---|---|
| 2026-07-18 | 覆盖升级 | [旧库基线与对照](UPGRADE_BASELINE_2026-07-18.md) · [真机前检查](PREFLIGHT_TEST_REPORT_2026-07-18.md) |
| 2026-07-11 | 交付与验收 | [实施状态](APP_2.0_IMPLEMENTATION_STATUS_2026-07-11.md) · [全面测试](APP_2.0_COMPREHENSIVE_TEST_REPORT_2026-07-11.md) |
| 2026-07-11 | 设计与迁移 | [生产兼容方案](APP_PRODUCTION_COMPATIBILITY_TECH_DESIGN_2026-07-11.md) · [界面设计](APP_UI_UX_UPGRADE_SPEC_2026-07-11.md) · [升级评审](APP_UPGRADE_AUDIT_2026-07-11.md) |

## 文件位置

- `docs/images/` 只放文档引用的轻量示例。运行时图标来自[工程资源](../jizhang/jizhang/Assets.xcassets/AppIcon.appiconset/Contents.json)。
- 当前网站由独立的 [show-pages/jizhang-ios](https://github.com/harrysxu/show-pages/tree/main/jizhang-ios) 维护。仓库根目录的 `index.html` 和 `pages/` 保留旧版链接兼容性。
- 本机交接资料入口为 `docs/本地索引.md`。原始建议、各阶段截图、经营数据、私有审核信息和完整送审包仅在对应工作区留存，不随源码分发。
- 构建缓存和测试附件放在 `build/`。清理前分清可重新生成的中间产物、升级备份、签名归档和调试符号。
