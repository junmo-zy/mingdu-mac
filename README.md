# 明度

明度是一款 macOS 菜单栏工具，可以分别调暗每台显示器，也可以只调暗某个应用的窗口。调光设置会随窗口跨屏移动，退出明度即可恢复原有亮度。

[下载安装包](https://github.com/junmo-zy/mingdu-mac/releases/latest) · [使用说明](Docs/使用说明.txt)

适用于搭载 Apple 芯片、运行 macOS 14 或更高版本的 Mac。打开 DMG，将「明度」拖到「应用程序」，然后从菜单栏的太阳图标开始调节。明度采用软件调光，不会改写显示器的硬件背光。

- 按显示器或应用调整亮度，点百分比还原单项，右键点菜单栏图标暂停或恢复全部调光。
- 点显示器或应用旁的眼睛切换隐私屏。蓝色表示开启，灰色表示关闭。暂停调光不影响遮挡。
- 双击整屏遮罩可单独恢复该显示器，也可以在面板底部解除所有遮挡。
- 在设置中选择当前应用优先、按名称排序或拖动自定义顺序，也可以开启登录自启。
- 窗口识别和亮度设置都在本机处理。

整屏遮罩会挡住鼠标点击，应用遮罩允许点击穿透。两种模式下，当前窗口仍可接收键盘输入。快速移动、桌面切换、透明窗口和部分全屏内容可能露出画面。单独共享或录制窗口时可能绕过遮罩。需要防止他人操作时请锁定 Mac。

## 开发与验证

需要 Apple 芯片 Mac、macOS 14 或更高版本，以及 Xcode 命令行工具。项目使用系统自带的 Swift、AppKit 和 SwiftUI，无需下载第三方依赖。

在项目根目录执行以下命令。

| 命令 | 用途 |
| --- | --- |
| `./build.command --check` | 编译临时应用、验证签名并运行自检，结束后清理临时应用。根目录的应用保持不变。 |
| `./build.command` | 编译并本地签名，生成或更新根目录的 `明度.app`。也可以在访达中双击脚本。 |
| `./build.command --dmg` | 从源码构建独立副本，打包并校验拖拽安装镜像。文件保存在 `dist/`，同版本再次打包会更新该文件。 |
| `open ./明度.app` | 启动应用。若旧版本仍在运行，先从面板右下角退出，再打开新版。 |

自检需要已登录的图形桌面。测试会短暂轻微调暗屏幕，使用独立的偏好设置，只读取登录项状态。原有的 `./明度.app/Contents/MacOS/MingDu --check` 命令仍可用于检查已构建的应用。

## 目录

| 路径 | 内容 |
| --- | --- |
| `Sources/MingDu/App/` | 应用入口、菜单栏控制器、亮度与排序状态 |
| `Sources/MingDu/Models/` | 显示器、应用标识及排序规则 |
| `Sources/MingDu/Services/` | 窗口识别、调光管理和系统登录项 |
| `Sources/MingDu/Views/` | 亮度面板、设置页、调光图层、滚动视图和主题 |
| `Resources/` | 应用信息、版本号、图标和访达安装窗口布局 |
| `Tests/MingDuTests/` | 内置自检与深浅色预览代码 |
| `Scripts/` | 图标生成脚本 |
| `Docs/` | 使用说明 |
| `dist/` | 可分发的 DMG 安装镜像 |
| `.build/` | 可再生成的临时文件和开发预览 |

构建脚本会递归收集 `Sources/MingDu/` 下的 Swift 文件，并显式包含 Tests 目录中的自检入口。版本号在 `Resources/Info.plist` 中维护。请保留应用标识符 `local.fanxiang.MingDu` 和根目录的应用路径，方便沿用偏好设置和登录项。

## DMG 安装

双击 `dist/` 下的 DMG，把「明度」拖到右侧的「应用程序」，推出磁盘映像，再从「应用程序」启动。若已经在使用项目目录的副本，请先退出它。需要切换登录自启路径时，在旧版关闭自启，在安装版重新开启。

镜像适用于 Apple 芯片 Mac，使用系统工具打包。应用为本机临时签名，未做 Apple 公证。通过互联网传给其他 Mac 后，系统可能会拦截首次打开。

## 可选操作

生成主面板与设置页的深浅色预览。预览会显示当前运行的应用名称和图标。

```sh
mkdir -p .build/Previews
./明度.app/Contents/MacOS/MingDu --check --preview "$PWD/.build/Previews"
```

需要修改图标时，编辑 `Scripts/GenerateIcon.swift` 后运行以下命令，并重新构建。

```sh
swift Scripts/GenerateIcon.swift .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o Resources/AppIcon.icns
```
