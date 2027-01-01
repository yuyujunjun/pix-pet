# 皮克斯

一只住在 iPhone 和 Mac 上的黑白猫，原生 Swift。

| 目录 | 内容 |
|---|---|
| `PixSwift/` | 猫本身：世界、大脑、动画、房间、声音，还有 Mac 桌宠 |
| `MochiSwift/` | iPhone 工程：App、小组件、灵动岛 |
| `Cat/voice/sfx/` | 音效，来源见里面的 `来源.md` |

## Mac 桌宠

需要 macOS 14 以上和 Xcode。在根目录生成 `皮克斯桌宠.app`：

```sh
./PixSwift/desk.sh
```

## iPhone

```sh
./MochiSwift/lib.sh
open MochiSwift/Mochi.xcodeproj
```

在 Xcode 里选自己的签名团队，并把 bundle ID 和 App Group 换成自己的（App Group 在 `Pix.entitlements` 和 `Save.swift` 里要一致）。改了 `PixSwift/` 就重跑 `lib.sh`。

仓库里不含猫的真实叫声录音，所以讨吃时没有那几段叫声。要加就把 `1.wav` 到 `6.wav` 放进 `Cat/voice/`。
