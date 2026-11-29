# 奶蛙文件删除器 & 桌面宠物 · Windows & macOS 双端原生版

融合了 [wang125394/naiwa-file-deleter](https://github.com/wang125394/naiwa-file-deleter) 的创意互动、[jiasjdia/naiwa](https://github.com/jiasjdia/naiwa) 的高清帧与眼神跟随图层、[LIN4RUN/naiwa-desktop-pet](https://github.com/LIN4RUN/naiwa-desktop-pet) 的 8 帧走路/拎起/委屈/躺平/贴边探头动作，以及 [Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper) 的官方爆笑音效，打造的 **Windows + macOS 双平台原生奶蛙桌宠 & 文件删除器**。

## 特性

- **系统托盘 / macOS 菜单栏状态图标**：运行期间常驻右下角托盘（Windows）或顶部菜单栏（macOS），可随时查看进程、隐藏/呼出奶蛙、切换动作或退出。
- **右键任意文件直接「喂给奶娃吃」**：
  - **Windows**：在托盘或奶蛙右键菜单中开启「右键文件菜单『喂给奶娃吃』」，即可右键任意文件或文件夹直接投喂；通过单实例命名管道唤醒运行中的奶蛙，不重复多开窗口。
  - **macOS**：在菜单栏或奶蛙右键菜单中一键安装「访达右键『喂给奶娃吃』」快速操作，在访达右键文件选「快速操作 → 喂给奶娃吃」即可直接投喂。
- **8 帧真实迈步走动 & 丰富动作神态**：
  - **8 帧走路动画**（左右转向镜像迈步，鼠标移到奶蛙身上自动停下看你）；
  - **拎起惊恐表情**：按住拖动时变成惊恐 `"O"` 脸晃动，松手弹性落地；
  - **委屈巴巴表情**：拒绝或取消选择时蹲坐委屈流泪；
  - **躺平休息 & 右贴边探头**：菜单随时切换躺平休息、右贴边只探出小脑袋偷看；
  - **待机眼神跟随鼠标 + 自然眨眼 + 单击 Q 弹 + 连点 5 下仰天狂笑倒地滚**。
- **视频同款确认卡片 & 真·回收站 / 废纸篓**：
  - 确认卡片采用「是它吗？ / 是的就选它 / 不对，搞错了」；确认后提取真实系统文件图标旋转飞入嘴中；
  - Windows 采用 COM `IFileOperation`（`FOFX_RECYCLEONDELETE`）+ 文件句柄标识校验，确保只进回收站绝不静默永久删除；
  - macOS 采用异步 `NSWorkspace.shared.recycle` + `lstat` 复核。

## 玩法与操作

| 操作 | 效果 |
| --- | --- |
| 移动鼠标 | 待机时眼神跟随鼠标；走路时鼠标移到身上会停下来 |
| 单击奶蛙 | 果冻 Q 弹形变 |
| 2.5 秒内连点 5 下 | 触发完整捧腹大笑 + 倒地打滚 + 笑声音效 |
| 双击奶蛙 / 拖文件到奶蛙身上 | 弹出「是它吗？」确认卡 →「是的就选它」→ 吃进回收站/废纸篓 |
| 右键电脑上的任意文件/文件夹 | 选「喂给奶娃吃」（开启菜单开关后）直接唤醒奶蛙确认吞咽 |
| 按住奶蛙拖动 | 拎起惊恐表情拖动，松手弹性落地 |
| 右键奶蛙 / 点击托盘或状态栏图标 | 显示隐藏 / 喂文件 / 动作表演（大笑、躺平、贴边探头）/ 自主散步 / 右键菜单开关 / 大小切换 / 飞走 / 退出 |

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
- 高清透明帧、眼神跟随图层与桌宠互动设计借鉴自 [jiasjdia/naiwa](https://github.com/jiasjdia/naiwa)。
- 8 帧行走、拎起惊恐、委屈、躺平、贴边探头及托盘设计借鉴自 [LIN4RUN/naiwa-desktop-pet](https://github.com/LIN4RUN/naiwa-desktop-pet)（MIT License）。
- 奶蛙桌宠爆笑原声音效来自 [Nailong-Studio/NaiWa-Wallpaper](https://github.com/Nailong-Studio/NaiWa-Wallpaper)（MIT License）。
