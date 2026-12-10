# MacTidy

macOS 存储空间分析工具。原生 SwiftUI 应用，只读扫描优先，删除动作逐项确认。

面向小容量 Mac（尤其是 256GB 机型）：把「空间去哪了」拆成可判断的条目，而不是丢一个笼统的进度条。

## 功能

| 模块 | 说明 |
|---|---|
| 总览 | 磁盘总量/已用/可用，安全可清理项与需确认项分别汇总 |
| 可清理项 | 缓存、日志、废纸篓、Xcode 产物、包管理器缓存、照片图库缓存等，按风险分级 |
| 大文件 | 递归列出超过 500MB 的文件，按体积降序，可在访达中定位 |
| 重复文件 | 同大小 + 首尾各 64KB MD5 比对，按可回收体积排序 |
| 照片图库 | 读取 `Photos.sqlite` 统计资产数、视频/实况占比、按年份分布、可重建缓存 |
| 启动项残留 | 检查 LaunchAgents/LaunchDaemons 的 plist 所指向的可执行文件是否仍存在 |

## 构建

需要 macOS 14+ 与 Xcode 命令行工具。

```bash
swift build -c release
.build/release/MacTidy
```

生成可双击的 .app：

```bash
./scripts/bundle.sh
open dist/MacTidy.app
```

## 命令行扫描

无界面输出纯文本报告，适合放进脚本或 cron：

```bash
swift run MacTidy --scan          # 磁盘 + 可清理项 + 照片图库 + 启动项残留
swift run MacTidy --scan --large  # 额外列出 >1GB 的大文件
```

输出示例：

```
=== 可清理项 ===
[安全] 照片图库渲染缓存                   5.86 GB
[安全] 用户缓存 (Caches)              3.39 GB
[安全] iPod Photo Cache           682.2 MB
小计：安全 10.07 GB，需确认 458.3 MB
```

## 设计取舍

- **只读扫描优先。** 打开应用不会改动任何文件，所有清理都需要点击并二次确认。
- **不删原始媒体。** 照片图库只处理 `resources/renders` 这类可重建缓存；`originals/` 永不触碰。
- **实况照片不拆分。** `.HEIC` 与配套 `.MOV` 视为一个整体。
- **使用 `st_blocks` 统计。** 反映实际磁盘占用，而非逻辑文件大小。
- **风险三级。** 绿色=删了会自动重建；橙色=删了有代价（如 Xcode 归档失去 dSYM）；红色=可能影响功能。
- **不申请 root。** 系统级目录只做展示，不代你执行 `sudo`。

## 隐私权限

macOS 对 `~/Pictures`、`~/Desktop`、`~/Documents`、`~/Downloads` 有 TCC 保护。首次运行如果看到「需要授权访问」：

1. 点「打开隐私设置」，在「文件与文件夹」里勾选 MacTidy；
2. 或直接点「选择图库…」，手动选中 `.photoslibrary`——这条路径经 NSOpenPanel 授权，一定可用，且会被记住。

由于本项目用 ad-hoc 签名分发，TCC 授权在重新构建后可能失效，重新授权一次即可。

## 为什么删了照片空间没涨

常见误解。`df` 的可用空间由多个因素同时决定，删图库里的照片通常不会立刻体现在数字上：

1. **同步还在导入。** 若 Finder/iTunes 正在向图库同步，新导入的数据量可能超过你删除的量。用 `find <library> -newermt '-15 minutes'` 可确认是否仍在写入。
2. **渲染与派生缓存会重建。** `resources/renders`、`derivatives` 在浏览时会重新生成，释放的体积被迅速吃回去。
3. **删除只是标记。** 照片先进「最近删除」，30 天内仍占空间；清空后才真正释放。
4. **APFS 快照。** Time Machine 本地快照会持有已删文件。`tmutil listlocalsnapshots /` 检查，`tmutil deletelocalsnapshots <date>` 释放。
5. **进程仍持有句柄。** 文件已删除但进程未退出，空间不回收。`lsof +L1` 可查。

## 目录结构

```
Sources/MacTidy/
├── main.swift              应用入口 + CLI 分流
├── AppModel.swift          @MainActor 状态机
├── Models.swift            Finding / Risk / DiskStats
├── DiskStats.swift         卷容量读取
├── JunkRules.swift         清理规则表
├── Scanner.swift           体积统计、清理、查重
├── PhotosAnalyzer.swift    照片图库解析
├── ShutdownItems.swift     启动项残留检测
├── MD5.swift               摘要
├── CLI.swift               无界面报告
└── Views/                  SwiftUI 界面
```

## 许可

MIT
