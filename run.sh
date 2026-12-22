#!/usr/bin/env bash
# PieMenu v1.3.5 启动脚本（常驻悬浮球 + 饼菜单）
#   ./run.sh
# 优先用自带宿主 pie-menu-host 启动（不创建多余的 "Qml Runtime" 窗口），
# 找不到宿主时回退到 qtdeclarative 的 qml 工具。
set -u
SELF="${BASH_SOURCE[0]:-$0}"
case "$SELF" in
  */*) HERE="$(cd "${SELF%/*}" && pwd)" ;;
  *)   HERE="$(pwd)" ;;
esac
HOSTBIN="$HERE/pie-menu-host"

# ---- 1. 运行时：宿主二进制 / qml 工具 + 对应的 QML 模块根 ----
QMLBIN=""
QMLROOT=""
USEHOST=""

if [ -x "$HOSTBIN" ]; then
  # 宿主链接的是某个特定的 qtdeclarative 构建，QML 模块根必须与它一致：
  # 从 ldd 找到 libQt6Quick.so.6，反推同前缀的 lib/qt-6/qml
  QMLROOT="$(ldd "$HOSTBIN" 2>/dev/null | awk '/libQt6Quick\.so\.6/ {print $3; exit}' | sed 's|/lib/libQt6Quick\.so\.6$|/lib/qt-6/qml|')"
  if [ -n "$QMLROOT" ] && [ -d "$QMLROOT" ]; then
    USEHOST=1
  fi
fi

if [ -z "$USEHOST" ]; then
  for cand in "$(command -v qml6 2>/dev/null || true)" \
              "$(command -v qml 2>/dev/null || true)" \
              /usr/lib/qt6/bin/qml /usr/lib64/qt6/bin/qml \
              /run/current-system/sw/bin/qml \
              /nix/store/*-qtdeclarative-*/bin/qml; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then QMLBIN="$cand"; break; fi
  done
  if [ -z "$QMLBIN" ]; then
    echo "run.sh: 找不到 pie-menu-host 或 qml（请先构建宿主，或安装 qt6-declarative）" >&2
    exit 1
  fi
  PREFIX="${QMLBIN%/*}"; PREFIX="${PREFIX%/*}"
  for q in "$PREFIX/lib/qt-6/qml" "$PREFIX/lib64/qt-6/qml" \
           /usr/lib/qt6/qml /usr/lib64/qt6/qml; do
    if [ -d "$q" ]; then QMLROOT="$q"; break; fi
  done
fi

if [ -z "$QMLROOT" ] || [ ! -d "$QMLROOT" ]; then
  echo "run.sh: 找不到 QtQuick QML 模块目录" >&2
  exit 1
fi

# ---- 2. layer-shell-qt 的 QML 模块（org.kde.layershell）----
LAYERQML=""
for p in "$QMLROOT" \
         /usr/lib/qt6/qml /usr/lib64/qt6/qml \
         /usr/lib/x86_64-linux-gnu/qt6/qml /usr/lib/aarch64-linux-gnu/qt6/qml \
         /run/current-system/sw/lib/qt-6/qml \
         /nix/store/*-layer-shell-qt-*/lib/qt-6/qml; do
  if [ -n "$p" ] && [ -d "$p/org/kde/layershell" ]; then LAYERQML="$p"; break; fi
done
if [ -z "$LAYERQML" ]; then
  echo "run.sh: 未找到 org.kde.layershell QML 模块（需要安装 layer-shell-qt）" >&2
fi

# 基础模块根 + layer-shell 一起放进三个 import 路径变量（覆盖/追加都安全）
EXTRA="$QMLROOT${LAYERQML:+:$LAYERQML}"
export NIXPKGS_QT6_QML_IMPORT_PATH="$EXTRA${NIXPKGS_QT6_QML_IMPORT_PATH:+:$NIXPKGS_QT6_QML_IMPORT_PATH}"
export QML_IMPORT_PATH="$EXTRA${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
export QML2_IMPORT_PATH="$EXTRA${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"

# ---- 3. 强制 GPU 渲染后端（ShaderEffect 需要 RHI；避免继承 software backend）----
export QSG_RHI_BACKEND="${QSG_RHI_BACKEND:-opengl}"

# ---- 4. 让 console.log 落到 stderr ----
# 不设这个，qml 工具默认把日志吞掉，PIE_EXEC 命令传不出来
export QT_FORCE_STDERR_LOGGING=1

# ---- 5. 启动；读 stderr 抓 PIE_EXEC:，setsid 后台执行（脱离本进程组）----
if [ -n "$USEHOST" ]; then
  RUN=("$HOSTBIN" "$HERE/Main.qml")
else
  RUN=("$QMLBIN" "$HERE/Main.qml")
fi

"${RUN[@]}" 2>&1 | while IFS= read -r line; do
  case "$line" in
    *PIE_EXEC:*)
      cmd="${line#*PIE_EXEC:}"
      setsid sh -c "$cmd" >/dev/null 2>&1 </dev/null &
      ;;
  esac
done
