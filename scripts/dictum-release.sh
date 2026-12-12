#!/usr/bin/env bash
# 从 main 打出用 dictum Local Signing 签名的 dictum.app 和 dmg 安装包。步骤说明见 docs/RELEASE.md。
set -euo pipefail

# 用物理路径：mount 报告的挂载点是真实路径，经符号链接进入仓库时也要能匹配。
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
built_app="$repo_root/.build/DerivedData/Build/Products/Release/dictum.app"
bundle_id="com.schneidervvv.dictum"
signer="dictum Local Signing"

usage() {
  printf '用法：%s <版本号，例如 0.1.1> [--allow-dirty] [--allow-branch]\n' "$0" >&2
  exit 2
}

fail() {
  printf '发布失败：%s\n' "$*" >&2
  exit 1
}

version=""
allow_dirty=0
allow_branch=0
for argument in "$@"; do
  case "$argument" in
    --allow-dirty) allow_dirty=1 ;;
    --allow-branch) allow_branch=1 ;;
    -*) usage ;;
    *) [[ -z "$version" ]] || usage; version="$argument" ;;
  esac
done
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage

cd "$repo_root"
dmg="$repo_root/build-release/dictum-$version.dmg"
branch="$(git branch --show-current)"
[[ "$branch" == main || "$allow_branch" == 1 ]] ||
  fail "当前分支是 ${branch:-分离的 HEAD}，正式安装包只从 main 打出。确需从其他分支打包时加 --allow-branch。"
[[ -z "$(git status --porcelain)" || "$allow_dirty" == 1 ]] ||
  fail "工作区有未提交的修改。提交后再打包，确需打包时加 --allow-dirty。"
[[ ! -e "$dmg" ]] ||
  fail "$dmg 已存在。旧安装包留作回退，不覆盖；确需重新打包时先手动移走它。"

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist"
}

check_app() {
  local app="$1" authority nested
  codesign --verify --deep --strict "$app" || fail "$app 没有通过严格签名检查。"
  authority="$(codesign -dvv "$app" 2>&1 | awk -F= '$1 == "Authority" && !found++ { print $2 }')"
  [[ "$authority" == "$signer" ]] ||
    fail "$app 的签名者是「${authority:-临时签名}」，需要「$signer」。运行 scripts/dictum-signing-identity.sh 后重新打包。"
  [[ "$(plist_value "$app" CFBundleIdentifier)" == "$bundle_id" ]] ||
    fail "$app 的 bundle id 不是 $bundle_id。"
  [[ "$(plist_value "$app" CFBundleShortVersionString)" == "$version" ]] ||
    fail "$app 的版本是 $(plist_value "$app" CFBundleShortVersionString)，需要 $version。先按 docs/RELEASE.md 修改版本号。"
  # 扩展和 XPC 服务的版本必须与所在应用一致；插件有各自的版本，不检查。
  while IFS= read -r -d '' nested; do
    [[ "$(plist_value "$nested" CFBundleShortVersionString)" == "$version" ]] ||
      fail "$nested 的版本与应用不一致。"
  done < <(find "$app/Contents" \( -name '*.appex' -o -name '*.xpc' \) -type d -print0)
  # 命令行工具的 Info.plist 嵌在可执行文件里，需要单独读取。
  [[ "$(otool -P "$app/Contents/MacOS/typewhisper-cli" | sed 1,2d |
    plutil -extract CFBundleShortVersionString raw -o - -)" == "$version" ]] ||
    fail "$app/Contents/MacOS/typewhisper-cli 的版本与应用不一致。"
}

DICTUM_VERIFY_CONFIGURATION=Release "$repo_root/scripts/dictum-verify.sh" build
check_app "$built_app"

mkdir -p "$repo_root/build-release"
work="$(mktemp -d "$repo_root/build-release/.dictum-$version.XXXXXX")"
cleanup() {
  if mount | grep -qF " on $work/mount "; then
    diskutil eject "$work/mount" >/dev/null 2>&1 ||
      diskutil eject force "$work/mount" >/dev/null 2>&1 || true
  fi
  rm -rf "$work"
}
# macOS 自带的 bash 3.2 被 Ctrl-C 或 TERM 结束时不执行 EXIT 陷阱，先把信号转成正常退出。
trap 'exit 130' INT
trap 'exit 143' TERM
trap cleanup EXIT

mkdir "$work/stage"
ditto "$built_app" "$work/stage/dictum.app"
ln -s /Applications "$work/stage/Applications"
diskutil image create from --format UDZO --volumeName "dictum $version" \
  "$work/stage" "$work/dictum.dmg" >/dev/null

# 挂载刚生成的安装包，检查用户实际拿到的那份应用。
diskutil image attach --readOnly --nobrowse --mountPoint "$work/mount" "$work/dictum.dmg" >/dev/null
check_app "$work/mount/dictum.app"
[[ "$(readlink "$work/mount/Applications")" == /Applications ]] || fail "安装包里缺少 Applications 快捷方式。"
diskutil eject "$work/mount" >/dev/null

mv "$work/dictum.dmg" "$dmg"
printf '安装包：%s\n' "$dmg"
printf 'SHA-256：%s\n' "$(shasum -a 256 "$dmg" | awk '{ print $1 }')"
