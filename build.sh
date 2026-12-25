#!/bin/bash
# 吉哩 JLI 五端构建脚本（不依赖 Gradle，也不需要 Android Studio）
#
# 用法：
#   export XJ_KS_PASS=你的签名口令
#   bash build.sh
#
# 需要准备（仓库里不带，请自己放好）：
#   tools/jdk-17/bin           JDK 17（javac / keytool / apksigner 不在此目录）
#   tools/xj.keystore          你自己的签名证书（不存在会自动生成）
#   sdk/android-14/            aapt2 / d8 / zipalign / apksigner
#   sdk/android-34/android.jar
#
# 说明：五个 APK 必须用同一个证书签名，跨 App 读数据（signature 级权限）才通。
set -e
ROOT="$(cd "$(dirname "$0")" && pwd)"
JDK="${XJ_JDK:-$ROOT/tools/jdk-17/bin}"
BT="${XJ_BT:-$ROOT/sdk/android-14}"
PLATFORM="${XJ_PLATFORM:-$ROOT/sdk/android-34/android.jar}"
KEYSTORE="${XJ_KEYSTORE:-$ROOT/tools/xj.keystore}"
KS_PASS="${XJ_KS_PASS:-}"

if [ -z "$KS_PASS" ]; then
  echo "缺少签名口令。请先执行： export XJ_KS_PASS=你的口令"
  echo "（口令不会写进仓库，自己保管好）"
  exit 1
fi

build() {
  local APPDIR="$1" NAME="$2" VCODE="$3" VNAME="$4" OUTAPK="$5"
  local B="$ROOT/build/$NAME"
  echo "=== 构建 $NAME ==="
  rm -rf "$B"
  mkdir -p "$B/classes" "$B/dex" "$B/apk" "$B/gen"

  "$BT/aapt2" compile --dir "$APPDIR/res" -o "$B/res.zip"
  # 版本号必须真正写进清单（aapt2 的 --version-code 会被清单里的值盖掉）
  sed -e "s/android:versionCode=\"[0-9]*\"/android:versionCode=\"$VCODE\"/" \
      -e "s/android:versionName=\"[^\"]*\"/android:versionName=\"$VNAME\"/" \
      "$APPDIR/AndroidManifest.xml" > "$B/AndroidManifest.xml"
  "$BT/aapt2" link -o "$B/base.apk" -I "$PLATFORM" \
    --manifest "$B/AndroidManifest.xml" "$B/res.zip" -A "$APPDIR/assets" \
    --java "$B/gen" --min-sdk-version 21 --target-sdk-version 33 \
    --version-code "$VCODE" --version-name "$VNAME"

  local LIBS=""
  if [ -d "$APPDIR/libs" ]; then
    LIBS="$(find "$APPDIR/libs" -name '*.jar' | tr '\n' ':')"
  fi

  "$JDK/javac" -source 8 -target 8 -nowarn -classpath "$PLATFORM:$LIBS" \
    -d "$B/classes" $(find "$APPDIR/java" -name '*.java')

  local JARS=""
  if [ -d "$APPDIR/libs" ]; then JARS="$(find "$APPDIR/libs" -name '*.jar')"; fi
  "$BT/d8" --min-api 21 --lib "$PLATFORM" --output "$B/dex" \
    $(find "$B/classes" -name '*.class') $JARS

  # resources.arsc 必须以「不压缩」形式存放并 4 字节对齐，否则 targetSdk 30+ 的机型会直接装不上
  (cd "$B/apk" && unzip -oq ../base.apk && cp ../dex/classes.dex . \
    && rm -f ../unsigned.apk \
    && zip -qr ../unsigned.apk . -x resources.arsc \
    && zip -q -0 ../unsigned.apk resources.arsc)

  "$BT/zipalign" -f 4 "$B/unsigned.apk" "$B/aligned.apk"
  "$BT/apksigner" sign --ks "$KEYSTORE" --ks-pass "pass:$KS_PASS" \
    --key-pass "pass:$KS_PASS" --min-sdk-version 21 \
    --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled false \
    --out "$OUTAPK" "$B/aligned.apk"

  echo "OK  $OUTAPK  ($(du -h "$OUTAPK" | cut -f1))"
}

mkdir -p "$ROOT/tools" "$ROOT/dist"
if [ ! -f "$KEYSTORE" ]; then
  "$JDK/keytool" -genkeypair -keystore "$KEYSTORE" -alias jili -keyalg RSA -keysize 2048 \
    -validity 12000 -storepass "$KS_PASS" -keypass "$KS_PASS" \
    -dname "CN=JLI, OU=JLI Lab, O=JLI Studio, C=MY" >/dev/null 2>&1
  echo "已生成签名证书：$KEYSTORE（记得备份，丢了就没法覆盖安装）"
fi

# 顺序很重要：训练场先发（它定义 READ_MODEL 权限），主程序后发
build "$ROOT/source/jili-trainer"   "train"  6  "1.4.0" "$ROOT/dist/吉哩训练场-v1.4.0.apk"
build "$ROOT/source/jili-assistant" "ai"     44 "5.6.4" "$ROOT/dist/吉哩AI智能助手-v5.6.4.apk"
build "$ROOT/source/jili-brain"     "brain"  5  "1.1.0" "$ROOT/dist/吉哩大脑-v1.1.0.apk"
build "$ROOT/source/jili-kb"        "kbview" 7  "1.1.0" "$ROOT/dist/吉哩知识库-v1.1.0.apk"
build "$ROOT/source/jili-code"      "code"   10 "1.7.0" "$ROOT/dist/小J-验证码-v1.7.0.apk"
