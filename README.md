# 奶蛙文件删除器 & 桌面宠物 · Windows & macOS 双端原生版

融合了 [wang125394/naiwa-file-deleter](https://github.com/wang125394/naiwa-file-deleter) 的文件吞咽创意、[jiasjdia/naiwa](https://github.com/jiasjdia/naiwa) 的高清帧与眼神跟随图层、[Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper) 的奔跑/招手/鼓掌/思考/张望动作与爆笑音效、[LIN4RUN/naiwa-desktop-pet](https://github.com/LIN4RUN/naiwa-desktop-pet) 的跳舞/行走/拎起/哭泣音效，以及 [timerring/codex-pet-naiwa](https://github.com/timerring/codex-pet-naiwa) 的正脸回眸盯人素材，打造的 **Windows + macOS 双平台原生奶蛙桌宠 & 文件删除器**。

## 特性

- **转过头来看着你（多角度转头 + 回眸盯人）**：
  - 待机时随鼠标方位自动左右转身并伴随眼珠平滑追踪；鼠标靠近或停在身前时主动转成正脸直勾勾看着你，闲逛停步后也会回眸凝视。
- **视频同款「召唤奶蛙删掉文件」完整演出**：
  - 右键文件触发「召唤奶蛙删掉文件」后，奶蛙伴随脚步声跑来停在光标旁 → 转头坏笑 → 伸手指向文件并弹出「是它吗？」确认卡 → 确认后伴随「吸溜」吞掉文件图标 → 吧唧咀嚼 → 响亮「嗝～」一声 → 开怀大笑；
  - 托盘 / 菜单栏支持切换 **「吃完哒哒跑走（召唤模式）」**，吃完后会哒哒跑出屏幕隐藏，随时可从托盘/菜单栏或再次右键呼出。
- **分区互动 + 丰富动作秀 + 气泡台词**：
  - **摸头**：挥手打招呼并冒出可爱气泡；
  - **戳肚肚**：Q 弹形变并咯咯笑；
  - **点手脚**：鼓掌喝彩；
  - **高抛摔落委屈哭泣**：用力向上或向侧甩飞落地后会哭唧唧（`cry.wav`）；
  - **动作表演菜单**：一键触发招牌魔性舞、**小浣熊摇（我真的特别爱你）**、**鸡你太美（铁山靠）**、比耶吐舌卖萌、挥手、鼓掌、托腮思考、捧腹大笑、委屈哭泣、躺平休息（飘浮 `Zzz`）、右贴边探头。
- **实用桌宠设置 & 双端安全删除**：
  - **全屏应用自动隐藏**、**音效静音开关**、**始终置顶开关**、**气泡台词开关**、**一键归位到右下角**、**开机自启**；
  - **Windows** 采用 COM `IFileOperation`（`FOFX_RECYCLEONDELETE`）+ 文件句柄标识校验，只进回收站；
  - **macOS** 采用异步 `NSWorkspace.shared.recycle` + `lstat` 复核，只移入废纸篓。

## 玩法与操作

| 操作 | 效果 |
| --- | --- |
| 移动鼠标 | 远距左右转身 + 眼珠追踪；靠近身前转过正脸直视你 |
| 单击头部 / 肚子 / 手脚 | 分别触发挥手、戳肚大笑、鼓掌互动 + 气泡台词 |
| 2.5 秒内连点 5 下 | 触发完整捧腹大笑 + 倒地打滚 + 笑声音效 |
| 双击奶蛙 / 拖文件到身上 | 弹出指向文件 + 「是它吗？」确认卡 → 吸溜吞咽 → 咀嚼打嗝 |
| 右键电脑上的任意文件/文件夹 | 选「召唤奶蛙删掉文件」（开启菜单开关后）触发完整跑来删文件演出 |
| 用力向上/高处抛甩拖动 | 拎起惊恐表情，松手落地摔疼委屈哭泣 |
| 右键奶蛙 / 点击托盘或菜单栏图标 | 动作表演（跳舞/挥手/鼓掌/思考/大笑/哭泣/躺平/探头）、召唤模式、气泡/全屏隐藏/静音/置顶/自启/归位 |

## 编译与打包

### Windows 本地编译

```bat
build_win.bat
```

产物位于 `dist\奶娃文件删除器.exe` 与 `dist\naiwa-file-deleter-windows.zip`。

### macOS 本地编译

```bash
chmod +x build_mac.sh
./build_mac.sh
```

如仅需本机单架构快速测试，可运行 `./build_mac.sh --native-only`。产物位于 `dist/奶蛙文件删除器.app` 与 `dist/naiwa-file-deleter-macos.zip`。

### GitHub Actions 云端双端自动打包

推送到 GitHub 后，`.github/workflows/build-macos.yml` 会自动同时在 `macos-latest` 与 `windows-latest` 上编译、签名/SHA-256 校验并上传产物 `naiwa-file-deleter-macos` 与 `naiwa-file-deleter-windows`。

## macOS 首次打开提示「无法验证开发者 / 已损坏」怎么办？

1. **推荐（macOS 15 Sequoia 及以上通用）**：先双击尝试打开一次，然后在 **「系统设置 → 隐私与安全性」** 底部点击 **「仍要打开」**。
2. **终端一键移除隔离属性**：
   ```bash
   xattr -cr "奶蛙文件删除器.app"
   ```

## 致谢与协议

- 文件吞咽删除交互与部分音效源于 [wang125394/naiwa-file-deleter](https://github.com/wang125394/naiwa-file-deleter)（MIT License）。
- 高清透明帧与眼神跟随图层设计借鉴自 [jiasjdia/naiwa](https://github.com/jiasjdia/naiwa)。
- 舞蹈序列帧、行走/拎起/委屈/躺平/哭泣音效与托盘设计借鉴自 [LIN4RUN/naiwa-desktop-pet](https://github.com/LIN4RUN/naiwa-desktop-pet)（MIT License）。
- 奔跑/招手/鼓掌/思考/张望帧与爆笑原声音效来自 [Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper)（MIT License）。
- 正脸回眸盯人素材借鉴自 [timerring/codex-pet-naiwa](https://github.com/timerring/codex-pet-naiwa)（MIT License）。
