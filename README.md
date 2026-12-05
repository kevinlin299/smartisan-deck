# SmartisanDeck

iOS 15.5 上的锤子 OS 风格桌面。hook SpringBoard 的图标布局层，不托管窗口、不替换系统桌面。

## 为什么走这条路

同一台设备上试过的两条路：

**SmartDeck 0.8.19** 已经适配到 iOS 15 并成功安装（降 minos、降 control 依赖、带 entitlements 重签），但启动即崩：

```
Symbol not found: _objc_release_x1
Referenced from: SmartDeck.app/SmartDeck
Expected in: libobjc.A.dylib
```

这是 iOS 16 编译器的产物，不是声明问题。改 Mach-O 的 minos、改 Info.plist、改 control 依赖都不影响它——两个架构切片都强引用这批符号。闭源，没有源码就无法重编。

**Solo 1.0.2** 反证了可行的做法：minOS 14.0，只强链接 `UIWindowScene`（iOS 13 起就有），零个 iOS 16 符号。它 hook 的是 SpringBoard 的图标布局类：

```
SBIconController                 SBRootFolderController
SBIconListView                   SBRootFolderView
SBDockView / SBDockIconListView  SBFolderView
SBIconListGridLayoutConfiguration
```

配置项也是布局参数：`hs_columns`、`hs_iconScale`、`dock_spacing_x/y`、`dock_inset_*`、`pageBounceStrength`。

结论：iOS 15 上能做的是**改外观**，不是托管别人的窗口。

## 设计

### 分层

```
SpringBoard
  └─ SmartisanDeck.dylib          hook 布局层
       ├─ IconLayout              九宫格列数/行数/图标尺寸
       ├─ DockLayout              dock 高度、内边距、间距
       ├─ IconStyle               圆角、自定义图标蒙版
       ├─ Theme                   配色、壁纸、字体
       └─ Preferences             设置面板（PreferenceLoader）
```

### 第一阶段：九宫格

锤子 OS 最显著的特征是 4×4（或 4×5）的均分网格、方形圆角图标、无 dock 或极简 dock。要做的是：

1. `SBIconListView.iconColumnsForCurrentOrientation` → 返回 4
2. `SBIconListView.iconRowsForCurrentOrientation` → 返回 5
3. `SBIconListView.iconImageInfo` → 缩小图标、收紧间距
4. `SBIconListGridLayoutConfiguration` 的 spacing / inset
5. `SBDockView` 高度与 `SBDockIconListView` 列数

### 第二阶段：图标风格

锤子 OS 的图标是统一的方形圆角 + 深色底。用 `SBIconImageView` 的 superview 加 mask，或者直接改 `SBIconView` 的 corner radius。

### 第三阶段：主题与字体

壁纸、文字颜色、字体替换。字体是最容易出问题的一块，锤子用的是 Smartisan OS 自带的字体，需要用户自行提供或换用系统字体。

## 兼容性

必须只在 iOS 15 上验证。`SBIconListView` 这一类在 iOS 15 → 16 → 17 之间方法签名有变化，hook 之前必须先用 `NSClassFromString` + `class_getInstanceMethod` 判断存在性，不能直接 hook。

## 构建

Theos。`TARGET := iphone:clang:latest:15.0`，`ARCHS = arm64`。

## 待办

- [ ] 用 `class-dump` 或 `nm` 从设备上的 SpringBoard 取 iOS 15.5 的真实方法签名
- [ ] 最小可用版本：只改九宫格列数
- [ ] 实机验证不崩
- [ ] Dock 适配
- [ ] 图标圆角
- [ ] 设置面板
