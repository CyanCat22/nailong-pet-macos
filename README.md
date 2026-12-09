# 奶龙桌宠 · NailongPet (macOS)

一只住在 Mac 桌面上的奶龙。透明无边框悬浮窗、全桌面 Space 可见、无 Dock 图标，
原生 Swift/AppKit 实现，整个 App 只有 ~2.3MB。

> 灵感与素材帧来自桌宠项目 [mmexile/nailong-pet](https://github.com/mmexile/nailong-pet)（Windows 版）。
> 本项目是它的 macOS 原生重实现。

## 玩法

| 操作 | 效果 |
| --- | --- |
| 放着不管 | 待机呼吸；90 秒不理它会哭哭撒娇 |
| 单击 | 微笑 |
| 1.2 秒内连点 5 次 | 大笑 |
| 拖拽松手 | 受重力落地弹跳，落地大笑 |
| **修饰键 + 滚轮 / 触控板双指** | 无级缩放（60~600px），修饰键可自选 ⌘/⌥/⇧/⌃ |
| 右键 | 菜单：大笑 / 哭哭 / 五档尺寸 / 缩放快捷键 / 退出 |

尺寸与快捷键选择都会记住，重启不丢。

## 运行

1. 下载或自行构建 `NailongPet.app`
2. **首次打开**：本 App 没有付费开发者签名，从网上下载的版本会被 Gatekeeper 隔离。
   - 双击/右键「打开」提示「已损坏」或「无法验证开发者」时，在终端执行一行即可：
   ```bash
   xattr -cr ~/Downloads/NailongPet.app
   ```
   （路径按你实际存放位置调整）之后就能正常双击运行。本地用 `build.sh` 编译的版本无此问题。
3. 开机自启：系统设置 → 通用 → 登录项 → 添加 NailongPet.app
4. 退出：右键奶龙 →「退出桌宠」，或 `pkill -f NailongPet`

要求：macOS 13+（Apple Silicon 构建；Intel 请自行用 `build.sh` 重编，通用）。

## 自行构建

需要 Xcode 或 Command Line Tools（`swiftc` 可用即可）：

```bash
git clone <本仓库地址>
cd nailong-pet
./build.sh          # 产出 NailongPet.app
open NailongPet.app
```

## 素材说明（重要）

`assets/` 下的奶龙动画帧来自上述上游桌宠项目的同人整理，
**奶龙形象版权归其 IP 方所有**。本仓库代码以 MIT 协议发布，
但 **素材不在 MIT 覆盖范围内**：个人自用没问题，
若要商用或大规模分发，请替换为你拥有权利的原创形象。

若仓库中未附带 `assets/`，运行以下脚本自行获取（来自上游仓库）：

```bash
./scripts/fetch-assets.sh
```

## 技术要点

- 单文件源码 `src/main.swift`（约 260 行）：NSPanel 透明悬浮窗 + 帧动画状态机 + 拖拽重力物理 + 右键菜单
- 174 帧透明 PNG（待机 58 / 大笑 68 / 哭哭 39 / 微笑 9），压缩至 259×359 后共 1.9MB
- `LSUIElement` 隐藏 Dock 图标；`canJoinAllSpaces` 全 Space 可见
- 构建产物是纯 App Bundle，`build.sh` 自动完成编译、拷贝素材与 ad-hoc 签名

