#!/usr/bin/env bash
# PieMenu v1.3.3 构建脚本：moc 生成 host.moc 并编译 pie-menu-host
#   ./build.sh
# 依赖：Qt 6 开发包（Core / Gui / Qml / Quick）、moc、支持 C++17 的 g++
# 产物：同目录下的 pie-menu-host（与 run.sh、Main.qml 放一起）
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

INC_FLAGS=()
LIB_FLAGS=()
MOC="${MOC:-}"

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists Qt6Quick Qt6Qml Qt6Gui Qt6Core 2>/dev/null; then
  # 常规发行版（Arch / Fedora / Debian 等）：pkg-config 一次给全
  read -r -a INC_FLAGS <<<"$(pkg-config --cflags Qt6Quick Qt6Qml Qt6Gui Qt6Core)"
  read -r -a LIB_FLAGS <<<"$(pkg-config --libs Qt6Quick Qt6Qml Qt6Gui Qt6Core)"
  if [ -z "$MOC" ]; then
    MOC="$(command -v moc-qt6 2>/dev/null || command -v moc 2>/dev/null || true)"
  fi
  if [ -z "$MOC" ]; then
    LIBEXECS="$(pkg-config --variable=libexecdir Qt6Core 2>/dev/null || true)"
    [ -n "$LIBEXECS" ] && [ -x "$LIBEXECS/moc" ] && MOC="$LIBEXECS/moc"
  fi
  if [ -z "$MOC" ]; then
    for cand in /usr/lib/qt6/libexec/moc /usr/lib64/qt6/libexec/moc; do
      if [ -x "$cand" ]; then MOC="$cand"; break; fi
    done
  fi
  if [ -z "$MOC" ] && command -v qmake6 >/dev/null 2>&1; then
    cand="$(qmake6 -query QT_HOST_LIBEXECS)/moc"
    [ -x "$cand" ] && MOC="$cand"
  fi
else
  # NixOS 等 qtbase / qtdeclarative 分属不同 store 路径的环境
  QMAKE="${QMAKE:-$(command -v qmake6 2>/dev/null || command -v qmake 2>/dev/null || true)}"
  if [ -z "$QMAKE" ]; then
    echo "build.sh: 找不到 Qt 6 开发环境（需要 pkg-config Qt6Quick 或 qmake6）" >&2
    exit 1
  fi
  QT_VERSION="$("$QMAKE" -query QT_VERSION)"
  QT_LIB="$("$QMAKE" -query QT_INSTALL_LIBS)"
  QT_HDR="$("$QMAKE" -query QT_INSTALL_HEADERS)"
  [ -z "$MOC" ] && MOC="$("$QMAKE" -query QT_HOST_LIBEXECS)/moc"

  INC_FLAGS=(-I"$QT_HDR" -I"$QT_HDR/QtCore" -I"$QT_HDR/QtGui")
  LIB_FLAGS=(-L"$QT_LIB" -Wl,-rpath,"$QT_LIB" -lQt6Quick -lQt6Qml -lQt6Gui -lQt6Core)

  if [ ! -d "$QT_HDR/QtQuick" ]; then
    # qtdeclarative 独立目录（NixOS）：按同版本 glob 找 QtQuick 头文件与库
    for d in /nix/store/*-qtdeclarative-"$QT_VERSION"; do
      if [ -d "$d/include/QtQuick" ]; then
        INC_FLAGS+=(-I"$d/include" -I"$d/include/QtQml" -I"$d/include/QtQuick")
        LIB_FLAGS=(-L"$QT_LIB" -L"$d/lib" -Wl,-rpath,"$d/lib" -Wl,-rpath,"$QT_LIB" \
                   -lQt6Quick -lQt6Qml -lQt6Gui -lQt6Core)
        break
      fi
    done
  fi
fi

if [ -z "$MOC" ] || [ ! -x "$MOC" ]; then
  echo "build.sh: 找不到 moc" >&2
  exit 1
fi
CXX="${CXX:-g++}"

# 1. 生成 host.moc（host.cpp 末尾 #include "host.moc"）
"$MOC" host.cpp "${INC_FLAGS[@]}" -o host.moc

# 2. 编译（先写临时文件，成功后再替换，避免失败留下半成品）
"$CXX" -std=c++17 -O2 -fPIC -o pie-menu-host.new host.cpp -I. "${INC_FLAGS[@]}" "${LIB_FLAGS[@]}"
mv -f pie-menu-host.new pie-menu-host
chmod +x pie-menu-host
echo "built: $HERE/pie-menu-host ($(./pie-menu-host --version))"
