# dictum 发布流程

一条命令从 `main` 打出签名好的 `dictum.app` 和 dmg 安装包：

```sh
scripts/dictum-release.sh 0.1.1
```

安装包写到 `build-release/dictum-<版本号>.dmg`。脚本不安装、不打开应用，也不碰 `/Applications` 和正在运行的 dictum。

## 前提条件

- 已安装 Xcode，`scripts/dictum-verify.sh build` 能正常构建。
- 登录钥匙串里有签名身份「dictum Local Signing」。检查命令：

  ```sh
  security find-identity -p codesigning ~/Library/Keychains/login.keychain-db | grep "dictum Local Signing"
  ```

  能找到一行就可以。加上 `-v` 时显示「0 valid identities」是正常的，因为这是本机自签名证书。找不到时运行 `scripts/dictum-signing-identity.sh` 创建（钥匙串弹窗要求授权时，由本人在这台 Mac 上点允许）。
- 当前分支是 `main`，已拉取最新代码，没有未提交的修改。

## 修改版本号

版本号写在 `dictum.xcodeproj/project.pbxproj`。dictum 应用和随应用发布的四个目标必须使用同一个版本，每个目标有 Debug 和 Release 两份设置，一共 10 处：

| 目标 | 内容 |
| --- | --- |
| `TypeWhisper` | dictum 应用本身 |
| `TypeWhisperICloudBridge` | iCloud 同步辅助服务 |
| `TypeWhisperTranscribeAction` | 快速操作「Transcribe with dictum」 |
| `TypeWhisperWidgetExtension` | 小组件 |
| `typewhisper-cli` | 命令行工具 |

在这 10 处同时修改：

- `MARKETING_VERSION`：新版本号，例如 `0.1.1`。
- `CURRENT_PROJECT_VERSION`：构建号加 1，例如 `1` 改成 `2`。

插件（`com.typewhisper.*` 的各个 `Plugin` 目标）有自己的版本号，不跟着改。

`dictumTests/PluginManifestValidationTests.swift` 的 `testBundledPluginsLoadWithIndependentHostVersion` 固定检查了应用版本和构建号，一起改成新值。

改完后用下面的命令确认 10 处都是新版本号（以 0.1.1 为例，应输出 10）：

```sh
grep -c "MARKETING_VERSION = 0.1.1;" dictum.xcodeproj/project.pbxproj
```

版本号修改照常走 PR，合并到 `main` 后再打包。

## 打包

```sh
git switch main
git pull
scripts/dictum-release.sh 0.1.1
```

成功时最后两行是安装包路径和 SHA-256 校验和，记下校验和。

脚本依次完成并检查：

1. 当前分支是 `main`、工作区干净，否则停止。只在试打包时使用 `--allow-branch`（允许其他分支）和 `--allow-dirty`（允许未提交的修改）。
2. 同版本的 dmg 已存在时停止，不覆盖旧安装包。
3. 用 `DICTUM_VERIFY_CONFIGURATION=Release scripts/dictum-verify.sh build` 构建 Release 版并签名。
4. 检查构建出的应用：签名者必须是「dictum Local Signing」（临时签名直接失败），`codesign --verify --deep --strict` 通过，bundle id 是 `com.schneidervvv.dictum`，版本号等于命令里给的版本，扩展和辅助服务的版本与应用一致。
5. 用 `diskutil image create` 生成 UDZO 压缩的只读 dmg，里面是 `dictum.app` 和指向 `/Applications` 的快捷方式，卷名为「dictum <版本号>」。
6. 只读挂载刚生成的 dmg，对里面的 `dictum.app` 再做一遍第 4 步的检查，然后推出。
7. 输出安装包路径和 SHA-256。

签名者必须固定是「dictum Local Signing」：macOS 按签名识别应用，签名变了，辅助功能、麦克风等授权要重新给。

## 自己复查（可选）

```sh
mkdir -p /tmp/dictum-dmg-check
diskutil image attach --readOnly --nobrowse --mountPoint /tmp/dictum-dmg-check build-release/dictum-0.1.1.dmg
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" /tmp/dictum-dmg-check/dictum.app/Contents/Info.plist
codesign --verify --deep --strict /tmp/dictum-dmg-check/dictum.app && echo 签名检查通过
codesign -dvv /tmp/dictum-dmg-check/dictum.app 2>&1 | grep -E "^(Identifier|Authority)="
diskutil eject /tmp/dictum-dmg-check
shasum -a 256 build-release/dictum-0.1.1.dmg
```

## 安装

1. 点菜单栏的 dictum 图标，选择「退出 dictum」。
2. 双击 `build-release/dictum-0.1.1.dmg`。
3. 把窗口里的 dictum 拖到旁边的「Applications」，选择替换。
4. 推出 dmg，从「应用程序」打开 dictum。确认装好的版本：

   ```sh
   /usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" /Applications/dictum.app/Contents/Info.plist
   ```

设置、历史和词典保存在用户资料目录，替换应用不会删除它们。

## 回退

`build-release/` 里的旧安装包不要删除，例如 `dictum-0.1.0.dmg`。新版本有问题时：退出 dictum，打开旧版本的 dmg，按上面的步骤把旧的 dictum 拖到「Applications」替换。两个版本签名相同，授权不用重新给。

## 没有做的事

- **不做苹果公证（notarization）**。公证需要付费的 Apple Developer 账号和 Developer ID 证书。dictum 是个人项目，只装在自己的 Mac 上，本机自签名已经够用。本机打出的 dmg 没有「从网上下载」的隔离标记，可以直接打开；如果把 dmg 拷到另一台 Mac 后被系统拦截，在「系统设置 › 隐私与安全性」里点「仍要打开」。
- **不发布到 GitHub Releases，没有自动更新**。安装包只留在本机的 `build-release/`。
- **不打 git 标签**。需要追溯时，用合并版本号修改的那个提交即可。
