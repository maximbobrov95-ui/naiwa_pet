# 奶蛙文件删除器 & 桌面宠物 · Windows & macOS 双端原生版

融合了 [wang125394/naiwa-file-deleter](https://github.com/wang125394/naiwa-file-deleter) 的创意互动、[jiasjdia/naiwa](https://github.com/jiasjdia/naiwa) 的高清帧与眼神跟随图层，以及 [Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper) 的官方爆笑音效，打造的 **Windows + macOS 双平台原生奶蛙桌宠 & 文件删除器**。

它不仅是一只会**眼神跟随鼠标、自然眨眼、点击 Q 弹、连点 5 下仰天狂笑倒地滚、可选自主散步**的可爱桌面宠物，还能帮你吃掉不要的文件：把文件拖给奶蛙或双击它，它会弹出视频同款「是它吗？」确认卡——点「是的就选它」，真实的文件图标会旋入嘴中，吧唧咀嚼后捧腹大笑。文件不是粉碎，而是调用系统原生 API 送进 **回收站 / 废纸篓**，随时可还原！

## 特性

- **高清无锯齿奶蛙 & 眼神跟随**：采用 `jiasjdia/naiwa` 高清透明精灵帧与独立眼球/瞳孔图层，待机时瞳孔平滑跟随屏幕光标，并支持自然眨眼与 Q 弹阻尼形变。
- **视频同款确认卡片 & 多帧狂笑倒地**：确认界面采用圆角白卡「是它吗？ / 是的就选它 / 不对，搞错了」；吃掉文件时提取真实系统图标旋入嘴中，大笑动画涵盖仰头狂笑到倒地打滚 6 帧序列。
- **完整桌宠交互**：
  - 单击奶蛙：果冻 Q 弹反馈；
  - 2.5 秒内连点 5 下：触发有声捧腹大笑；
  - 双击奶蛙 / 拖文件到奶蛙身上 / 右键选「喂它吃个文件…」：进入文件删除确认；
  - 拖动奶蛙松手：带弹性落地反馈，右键菜单支持开启「自主散步」、切换小/中/大三种体型、切换「吃完后旋转飞走退出」或「现在就旋转飞走！」。
- **逐像素透明穿透 + 真·回收站 / 废纸篓**：
  - Windows：`UpdateLayeredWindow` + `SHFileOperation`（`FOF_ALLOWUNDO`），单文件 `.exe` 零依赖；
  - macOS：无边框透明 `NSWindow` + 异步 `NSWorkspace.shared.recycle` + `lstat` 文件身份复核，编译为 `arm64 + x86_64` Universal `.app`。

## 玩法与操作

| 操作 | 效果 |
| --- | --- |
| 移动鼠标 | 待机时眼神跟随鼠标方向 |
| 单击奶蛙 | 局部果冻 Q 弹形变 |
| 连点奶蛙 5 下 | 触发完整捧腹大笑 + 笑声音效 |
| 双击奶蛙 / 拖文件到奶蛙身上 | 确认卡片「是它吗？」→「是的就选它」→ 吃进回收站/废纸篓 |
| 拖文件到 `.exe` / `.app` 图标或命令行传参 | 启动后直接弹出确认卡片 |
| 按住奶蛙拖动 | 自由挪动位置，松手弹性落地（自动限制在可视屏幕内） |
| 右键点奶蛙 | 打开桌宠菜单（喂文件 / 捧腹大笑 / 自主散步 / 吃完飞走开关 / 调整大小 / 立即飞走 / 退出） |

## 编译与打包

### Windows 本地编译

Windows 10/11 自带 `.NET Framework 4` 的 `csc.exe`，运行：

```bat
build_win.bat
```

产物位于 `dist\奶娃文件删除器.exe` 与 `dist\naiwa-file-deleter-windows.zip`。

### macOS 本地编译

确保 Mac 已安装 Xcode Command Line Tools（`xcode-select --install`），运行：

```bash
chmod +x build_mac.sh
./build_mac.sh
```

如仅需本机单架构快速测试，可运行 `./build_mac.sh --native-only`。产物位于 `dist/奶蛙文件删除器.app` 与 `dist/naiwa-file-deleter-macos.zip`。

### GitHub Actions 云端双端自动打包

推送到 GitHub 后，`.github/workflows/build-macos.yml` 会自动同时在 `macos-latest` 与 `windows-latest` 上编译、签名校验并上传产物：
- `naiwa-file-deleter-macos`（内含 `naiwa-file-deleter-macos.zip` → `奶蛙文件删除器.app`）
- `naiwa-file-deleter-windows`（内含 `naiwa-file-deleter-windows.zip` → `奶娃文件删除器.exe`）

## macOS 首次打开提示「无法验证开发者 / 已损坏」怎么办？

1. **推荐（macOS 15 Sequoia 及以上通用）**：先双击尝试打开一次，然后在 **「系统设置 → 隐私与安全性」** 底部找到拦截提示，点击 **「仍要打开」**。
2. **终端一键移除隔离属性**：
   ```bash
   xattr -cr "奶蛙文件删除器.app"
   ```

## 致谢与协议

- 文件吞咽删除交互与部分音效源于 [wang125394/naiwa-file-deleter](https://github.com/wang125394/naiwa-file-deleter)（MIT License）。
- 高清透明帧、眼神跟随图层与桌宠互动设计借鉴自 [jiasjdia/naiwa](https://github.com/jiasjdia/naiwa)。
- 奶蛙桌宠爆笑原声音效来自 [Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper)（MIT License）。
