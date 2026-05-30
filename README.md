# 🎱 天天台球 iOS 辅助工具

iOS 版实时台球辅助程序，使用 ReplayKit 录屏分析。

## 📱 功能特性

- ✅ **实时录屏分析** - 使用 ReplayKit 捕获游戏画面
- ✅ **球体识别** - 颜色识别母球和目标球
- ✅ **白色瞄准线** - 从母球出发的瞄准辅助
- ✅ **轨迹预测** - 击球后的球运动轨迹
- ✅ **反弹计算** - 边界反弹角度计算
- ✅ **进袋预测** - 显示可能的进袋路线
- ✅ **触摸瞄准** - 长按屏幕拖动调整瞄准方向

## 🔧 安装步骤

### 方法 1：Xcode 编译安装（推荐）

#### 1. 将项目复制到 Mac

将 `iOS-Pool-Helper` 文件夹复制到你的 Mac 上。

#### 2. 生成 Xcode 项目

打开 Mac 上的终端，进入项目目录：

```bash
cd ~/Desktop/iOS-Pool-Helper

# 如果没有安装 XcodeGen，先安装
brew install xcodegen

# 生成 Xcode 项目
xcodegen generate
```

#### 3. 用 Xcode 打开项目

```bash
open PoolHelperiOS.xcodeproj
```

#### 4. 配置签名

在 Xcode 中：
1. 选择项目 `PoolHelperiOS`
2. 切换到 **Signing & Capabilities** 标签
3. 选择你的 **Team**（苹果开发者账号）
4. Bundle Identifier 可以改为你的：`com.你的名字.tiantianpool`
5. 勾选 **Automatically manage signing**

#### 5. 编译运行

1. 连接你的 iPhone
2. 选择目标设备为你的 iPhone
3. 点击 ▶️ 运行按钮

#### 6. 首次运行授权

第一次运行会请求屏幕录制权限：
1. 进入 **设置 > 控制中心**
2. 添加 **屏幕录制**
3. 运行时点击录制按钮，选择 **台球辅助**

### 方法 2：AltStore 侧载（需要 Mac）

1. 在 Mac 上安装 [AltServer](https://altstore.io/)
2. 使用 AltStore 安装 IPA 文件

## 📸 使用方法

1. 运行应用后，会自动开始屏幕录制分析
2. **长按屏幕**并拖动，调整瞄准方向
3. 白色线 = 瞄准方向
4. 黄色线 = 目标球轨迹
5. 点击 **停止** 按钮结束
6. 按 Q 键退出

## ⚠️ 注意事项

- 需要 **iOS 15.0** 或更高版本
- 需要 **屏幕录制权限**
- 部分游戏可能检测效果不佳
- 建议在光线充足的环境下使用

## 🔧 调试

如果检测效果不好，可以调整 `BallDetectionService.swift` 中的 HSV 颜色阈值参数。

```swift
private let colorRanges: [BallColor: ColorRange] = [
    // 根据实际游戏调整这些值
    .cue: ColorRange(hueLower: 0, satLower: 0, briLower: 0.85, ...),
    // ...
]
```

## 📁 项目结构

```
iOS-Pool-Helper/
├── project.yml              # XcodeGen 配置
├── PoolHelperiOS/
│   ├── AppDelegate.swift    # 应用入口
│   ├── GameOverlayViewController.swift  # 主界面 + 录屏
│   ├── BallDetectionService.swift       # 球体识别
│   ├── OverlayView.swift     # 辅助线绘制
│   ├── TrajectoryCalculator.swift       # 轨迹计算
│   ├── Info.plist           # 应用配置
│   ├── PoolHelperiOS.entitlements      # 权限配置
│   └── Resources/
│       ├── Assets.xcassets/ # 图片资源
│       └── LaunchScreen.storyboard     # 启动画面
└── README.md
```

## ❓ 常见问题

**Q: 录屏失败？**
A: 确保在 设置 > 控制中心 添加了屏幕录制

**Q: 检测不到球？**
A: 游戏画面可能与预设颜色差异较大，需要调整 BallDetectionService 中的 HSV 阈值

**Q: 画面卡顿？**
A: 程序会每3帧处理一次，如果还是卡，可以降低处理频率

## 📄 许可证

仅供个人学习使用，请勿用于商业用途。
