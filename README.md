# 吉哩 JLI · AI 智能助手

一个**全部在手机上跑、不依赖服务器**的安卓 AI 助手系列。这是一个个人自学项目：一个主程序 + 四个配套 App，用 `aapt2 / javac / d8 / apksigner` 手动构建，不用 Gradle、不用 Android Studio。

> 中文名 **吉哩**，代号 **JLI**。目标不是做一个"壳子聊天框"，而是把离线知识库、可自训练的小语言模型、可见的"大脑日志"拼成一套能自己长大的东西。

---

## 📦 五个 App

| App | 包名 | 版本 | 作用 |
|---|---|---|---|
| **吉哩 AI 智能助手** | `com.xiaoj.assistant` | 5.6.4 | 主程序：聊天、语音、看图、离线知识库、调用自训练模型 |
| **吉哩训练场** | `com.xiaoj.train` | 1.4.0 | 在手机里**真的训练**一个小语言模型（真梯度下降，可续训、可存盘） |
| **吉哩大脑** | `com.xiaoj.brain` | 1.1.0 | 后台监控台：看模型在算什么、出了什么代码、学到了什么 |
| **吉哩知识库** | `com.xiaoj.kbview` | 1.1.0 | 查看/搜索/导出共用知识库 |
| **小J-验证码** | `com.xiaoj.code` | 1.7.0 | 早期工具：免验证码登录的辅助端（保留作历史） |

## ⬇️ 下载安装

到 [Releases](../../releases) 下载最新 APK。

**安装顺序很重要**（五个包用同一证书签名，跨 App 读数据靠 signature 级权限）：

1. 先装 **吉哩训练场**
2. 再装 **吉哩 AI 智能助手**（覆盖安装）
3. 其余三个随意

只装主程序不会崩，但「我练的脑子」会显示读不到模型。

要求：Android 5.0+（minSdk 21），无需 Root、无需联网也能聊天。

## 📸 界面

| 训练场 | 接进聊天 |
|---|---|
| ![训练场](screenshot-训练场-练成.png) | ![接进聊天](screenshot-训练场-接进吉哩.png) |

| 大脑 App | 大脑监控台 |
|---|---|
| ![大脑](screenshot-大脑App界面.png) | ![监控台](screenshot-大脑监控台.png) |

## ✨ 能做什么

- **离线聊天**：内置知识库 + 自学习条目，断网可用
- **自训练小模型**：训练场里点「练一轮」，真在手机上做梯度下降，练完存盘（约 943 KB 权重）
- **模型接进聊天**：主程序通过 ContentProvider 读取训练场的权重，回答完在下面接一句"自己写的"话
- **大脑日志**：每次思考、搜索、生成代码都记一条，可导出、可在监控台看
- **看图**：接相机/相册，走视觉模型
- **语音**：安卓 TTS/STT，可换音色
- **知识总账**：能背的（训练场语料字数）+ 能查的（知识库条数）= 它现在会的一切

## 🔬 技术说明

**构建**：无 Gradle。`aapt2 compile/link` → `javac` → `d8` → `zip`（`resources.arsc` 不压缩 + 4 字节对齐）→ `zipalign` → `apksigner`（V1+V2）。见 [`build.sh`](build.sh)。

**前端**：WebView 承载 HTML/CSS/JS，Java 侧通过 `addJavascriptInterface` 暴露 Bridge（相机、TTS、剪贴板、Provider 读取、自检）。所以界面改起来像改网页一样快。

**跨 App 数据**：
- 主程序 Provider `com.xiaoj.assistant.kb`（`/kb`、`/brain`）
- 训练场 Provider `com.xiaoj.train.model`（`/model`）
- 大文件（模型 ~0.94 MB JSON）**必须走 `openFile()` 返回 `ParcelFileDescriptor`**，不能塞进 `MatrixCursor` —— UTF-16 过 Binder 会翻倍到 1.88 MB，必撞 1 MB 事务上限。这是本项目踩过最深的坑。

**小语言模型**（`jili-source-v5.6.4.zip` 里的 `jili-trainer/assets/www/train.js`）：
- 字符级神经语言模型，Bengio 2003 结构：`CTX=8, DIM=32, HID=192`，词表 601，参数 **184,569**
- 纯 JS 手写前向/反向传播，手机 15–25 步/秒，500 步约 40–90 秒
- 训练时屏幕常亮、顶部横幅提示不要离开、每 100 步自动存盘
- 语料：内置知识 9431 字（273 句），可换成吉哩的对话记录或自己贴的文字

**诚实的边界**：18 万参数只能学到"字与字的搭配规律"，能接龙、能续写，**不能推演**。问它"高斯的父亲是谁"会胡说，这不是 bug，是规模问题。想要推理能力需要跨量级的参数与数据，手机端做不到 —— 所以这个项目的定位是：**智商交给规则与检索，嘴交给小模型**。

## 🧱 目录结构

```
README.md                 项目说明
LICENSE                   MIT
CHANGELOG.md              更新记录
build.sh                  五端构建脚本（口令走环境变量，不落盘）
jili-source-v5.6.4.zip    完整源码
screenshot-*.png          界面截图
吉哩*-v*.apk              可直接安装的安装包
```

源码包解开后是五个标准安卓工程：

```
jili-assistant/   主程序（assets/www 是前端，java 是 Bridge）
jili-trainer/     训练场（assets/www/train.js 是小模型本体）
jili-brain/       大脑监控台
jili-kb/          知识库查看器
jili-code/        验证码辅助端
```

每个目录都是 `AndroidManifest.xml` / `res/` / `assets/` / `java/`，可以直接用 `build.sh` 编。

> 为什么源码是 zip？因为项目作者只用手机，GitHub 网页版没法上传多层文件夹，所以把源码压成一个包，根目录保持扁平，手机上也能一键传完。

## 🔨 自己构建

```bash
unzip jili-source-v5.6.4.zip -d source
export XJ_KS_PASS=你的签名口令
bash build.sh          # 脚本默认从 source/ 取工程
# 产物在 dist/
```

需要自备：JDK 17、`aapt2`/`d8`/`zipalign`/`apksigner`、`android.jar`（路径可用 `XJ_JDK`、`XJ_BT`、`XJ_PLATFORM` 覆盖）。

## 📄 License

MIT，见 [LICENSE](LICENSE)。代码随便用，出问题自己负责。

## ⚠️ 说明

- 这是个人学习项目，不是商业产品，没有隐私政策、没有账号体系、没有云同步。
- 所有数据都在本机（`localStorage` + App 私有目录），卸载即清空。
- 仓库里**不含**任何签名证书、口令、API Key。要接自己的模型接口，在 App 设置里填。
