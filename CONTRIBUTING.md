# 参与贡献

欢迎提交问题报告和改进建议。请先说明 macOS 版本、Claude 版本及复现步骤，并避免附上 API 密钥、账号令牌或钥匙串数据。

涉及启动器行为的改动，请在 Apple Silicon macOS 上运行 `./scripts/build-app.sh` 并确认签名验证通过。跨架构改动还应验证生成的应用包含 `arm64` 与 `x86_64` 两种架构。
