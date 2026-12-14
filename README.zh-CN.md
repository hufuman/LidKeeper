<p align="center">
  <img src="icon/AppIcon.png" width="128" height="128" alt="LidKeeper 图标">
</p>

<h1 align="center">LidKeeper</h1>

<p align="center">
  <b>合上盖子，照常运行。</b><br>
  一个 macOS 菜单栏小工具：合盖后 MacBook 不睡眠，不需要外接显示器；<br>
  同时盯着芯片温度，过热前自动让它睡眠。
</p>

<p align="center">
  <a href="https://dotapps.dev/zh-Hans/lidkeeper/"><b>官网</b></a> ·
  <a href="https://dotapps.dev/downloads/LidKeeper-1.0.1.zip"><b>下载 v1.0.1</b></a> ·
  <a href="README.md">English</a>
</p>

<p align="center">
  <a href="https://github.com/hufuman/LidKeeper/releases/latest"><img src="https://img.shields.io/github/v/release/hufuman/LidKeeper?label=release" alt="最新版本"></a>
  <a href="https://github.com/hufuman/LidKeeper/releases"><img src="https://img.shields.io/github/downloads/hufuman/LidKeeper/total?label=downloads" alt="下载量"></a>
  <a href="https://github.com/hufuman/homebrew-tap"><img src="https://img.shields.io/badge/brew-hufuman%2Ftap%2Flidkeeper-fbb040?logo=homebrew&logoColor=white" alt="Homebrew"></a>
  <a href="https://alternativeto.net/software/lidkeeper/"><img src="https://img.shields.io/badge/AlternativeTo-LidKeeper-1e88e5" alt="AlternativeTo"></a>
  <a href="https://github.com/hufuman/LidKeeper/stargazers"><img src="https://img.shields.io/github/stars/hufuman/LidKeeper?style=flat" alt="GitHub stars"></a>
</p>

---

## 为什么需要它

做 LidKeeper 是因为我经常让 Claude Code 等 AI 工具跑长任务，电脑一睡眠，或者我合上盖子离开，AI 就被暂停在半路。

macOS 合盖即睡眠，除非同时接着外接显示器、键盘和电源（“合盖模式”）。`caffeinate`、Amphetamine 这类工具能阻止系统空闲睡眠，但合上盖子照样会睡。

LidKeeper 通过 `disablesleep` 电源设置让 Mac 合盖后真正继续运行——用电池、放包里、不接显示器都行——并持续监测温度，避免在包里过热。

## 功能

- **合盖不睡眠**：下载、编译、SSH、渲染在合盖后继续跑。
- **过热保护**：每 5 秒读取最高温度，超过阈值（默认 85 ℃，可选 60–95 ℃ 或关闭）立即睡眠。
- **菜单栏实时温度**。
- **一键锁屏 / 立即睡眠**。
- **记住你的选择**：过热或手动睡眠后，唤醒时自动恢复“保持唤醒”；退出 App 时恢复正常睡眠。
- **开机自启**（`SMAppService`）。
- **干净卸载**：菜单里一键恢复系统设置、删除权限规则和登录项，并把自己移到废纸篓。
- 界面支持 English、简体中文、繁體中文、日本語（跟随系统，也可手动切换）。

截图以及与 Amphetamine、KeepingYouAwake、`caffeinate` 的对比见[官网](https://dotapps.dev/zh-Hans/lidkeeper/)。

## 安装

用 [Homebrew](https://brew.sh)：

```sh
brew install --cask hufuman/tap/lidkeeper
```

或者手动安装：

1. 下载 [LidKeeper-1.0.1.zip](https://dotapps.dev/downloads/LidKeeper-1.0.1.zip)（或到 [Releases](https://github.com/hufuman/LidKeeper/releases)），解压后把 **LidKeeper.app** 拖进“应用程序”。
2. 打开。App 已用 Developer ID 签名并通过 Apple 公证，双击即可打开。
3. 点菜单栏的月亮图标，打开 **保持唤醒**。首次会要一次管理员密码（原因见下）。

**系统要求**：macOS 13 Ventura 及以上，Apple Silicon（M1 及更新）。

觉得好用？欢迎给仓库点个 star，或者去 [AlternativeTo](https://alternativeto.net/software/lidkeeper/) 点个赞，能让更多人发现它。

## 实现原理

| 功能 | 做法 |
| --- | --- |
| 合盖不睡眠 | `sudo pmset -a disablesleep 1`（恢复用 `0`） |
| 管理员权限 | 首次使用时安装 `/etc/sudoers.d/lidkeeper`，**只**允许免密执行 `pmset -a disablesleep 0` 和 `pmset -a disablesleep 1`，写入前先用 `visudo -c` 校验。没有其他权限，也没有后台守护进程。 |
| 温度 | 通过 IOHID（`IOHIDEventSystemClient`）读取 Apple Silicon 温度传感器，不需要 root，取最高值。 |
| 锁屏 | `login.framework` 的 `SACLockScreenImmediate`（同 ⌃⌘Q），失败时退回 `pmset displaysleepnow`。 |
| 睡眠 | `pmset sleepnow` |

如果 LidKeeper 在保持唤醒时意外退出，重新打开即可；或在终端执行：

```bash
sudo pmset -a disablesleep 0
pmset -g | grep SleepDisabled   # 0 表示正常
```

## 从源码构建

需要 Xcode 命令行工具（`xcode-select --install`）。没有 Xcode 工程、没有依赖，只有一个 Swift 文件。

```bash
git clone https://github.com/hufuman/LidKeeper.git
cd LidKeeper
./build.sh            # 编译并签名 LidKeeper.app（没有 Developer ID 证书时用 ad-hoc 签名）
./build.sh --install  # 同时复制到 /Applications
```

## 同系列

- [Snapshots](https://github.com/hufuman/snapshots)：把网页或 Markdown 变成干净的分享长图，[在线使用](https://dotapps.dev/snapshots/)。
- 全部应用：[dotapps.dev](https://dotapps.dev)

## 许可

[MIT](LICENSE)
