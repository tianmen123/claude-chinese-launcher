# Claude 中文启动器

启动器默认进入简体中文 Claude 聊天首页，左侧保留“项目、作品、计划任务、自定义”等导航。次级按钮可进入 Claude Code 本地编程模式。

启动前，启动器会将 `~/Library/Application Support/Claude/config.json` 和 `~/Library/Application Support/Claude-3p/config.json` 的 `locale` 设置为 `zh-CN`。如果设置需要更改且汉化版正运行，启动器会先询问是否重启。更改前会为对应配置文件保留一次备份。Claude 应用包不由启动器修改。

汉化副本使用本机签名，与 Anthropic 官方签名不同。新版启动器会检测官方版，提示保存工作并退出后再启动汉化版。钥匙串弹窗中的项目是“Claude Safe Storage”。输入登录钥匙串密码后选择“始终允许”，macOS 才会记住该程序的访问授权。选择“拒绝”仍可启动 Claude，但加密保存的密钥无法读取。启动器不会绕过钥匙串授权或关闭其保护。
