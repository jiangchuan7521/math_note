# 错题星

面向中学生的数学错题本。扫描错题 → OCR 题干 → 自动归类题型 → 记录错因与正确解法 → 关联相似题 / 同标签题 → 用文字、手写或语音写下复盘备注。

Flutter 单代码库，**Android 优先**，同一套代码可直接构建 iOS 版本。

## 项目文档

| 文档 | 内容 |
| --- | --- |
| [docs/PRD.md](docs/PRD.md) | 产品需求：原始需求原文、14 条功能需求、验收清单、版本规划 |
| [docs/DESIGN.md](docs/DESIGN.md) | 技术设计：架构、数据模型、存储、OCR、分类与相似度、构建、技术债 |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | 二次开发：环境、常见改造 recipe、调试、发布、协作规范 |
| [docs/README.md](docs/README.md) | 文档索引与维护约定 |

---

## 功能总览

| 需求 | 实现 |
| --- | --- |
| 扫描错题，OCR 出题目，保留原图 | 拍照 / 相册选取「题目原图」，端上 ML Kit 中文 OCR，图片原样存入 App 私有目录 |
| 错题现场（错误解题过程）原图 + OCR | 第二张「错题现场」照片，独立 OCR，详情页可全屏查看 |
| 错误 OCR 过程可追溯 | 每次 OCR 的原始文本、人工校对后的修订、引擎名与耗时全部入档，详情页「OCR 档案」可回看 |
| 题型自动归类打标签 | 本地规则分类器（15 类题型，关键词 + 正则加权），给出置信度并自动选中 |
| 错误类型手动打标签 | 12 类错因（计算失误、概念混淆、审题不清、分类讨论遗漏……）手动多选，支持自定义标签 |
| 按两种维度归类 / 筛选 | 首页两条筛选条：题型、错因；支持搜索、掌握度筛选、按题型 / 按错因分组 |
| 正确答案 + 解析 | 正确答案独立卡片，解析支持多条「多种做法」 |
| 相似错题 / 同标签题链接 | 本地相似度排序（题型 + 题干文本 + 错因），并列出同标签题目，点击跳转详情 |
| 支持返回上一界面 | 全部使用原生路由返回；扫题分步流程、手写板有未保存确认 |
| 手写 / 输入 / 语音备注 | 文字备注、Canvas 手写板（导出 PNG）、录音 + 回放 |

### 界面

- **首页**：品牌头部 + 本周新增 / 待复习 / 已掌握统计；搜索；题型与错因筛选（带真实计数）；列表 / 按题型 / 按错因三种视图；右下角「扫错题」。
- **扫题**：第 1 步拍摄题目与错题现场（现场可选），第 2 步校对 OCR、确认自动题型标签、勾选错因、填写答案与多种解法后保存。每一步都可返回上一步。
- **详情**：原图条（可全屏缩放）、掌握度切换、题目与标签、OCR 档案、正确答案、解析与做法、错题现场、相似错题、同标签题目、备注（文字 / 手写 / 语音）。
- **编辑**：修改题干、题型 / 错因标签、答案、解法、掌握度。

首次启动会写入 3 道示例错题（含题目原图与现场图），方便直接体验全部功能。

---

## 技术方案

```
lib/
├─ app.dart                  MaterialApp、主题、中文本地化
├─ main.dart                 启动：文档目录、媒体库、SQLite（失败降级内存）、AppState
├─ core/
│  ├─ app_theme.dart         墨蓝 / 珊瑚 / 纸色主题（Material 3 定制）
│  ├─ formatters.dart        日期、时长、百分比等中文格式化
│  └─ taxonomy.dart          15 类题型（含关键词）、12 类错因
├─ models/
│  └─ wrong_question.dart    错题、OCR 修订、解法、备注、掌握度
├─ data/
│  ├─ wrong_question_repository.dart   仓储接口
│  ├─ sqflite_repository.dart          SQLite 实现（单表 + JSON 负载）
│  ├─ memory_repository.dart           内存实现（测试 / 降级）
│  └─ demo_data.dart                   示例错题
├─ services/
│  ├─ ocr_service.dart       OCR 抽象 + ML Kit 端上中文识别
│  ├─ classifier.dart        题型规则分类器、文本相似度、相似题 / 同标签题
│  └─ media_store.dart       图片 / 录音 / 手写图落盘与清理
├─ state/
│  └─ app_state.dart         Provider 状态：错题、筛选、统计、关联计算
└─ ui/
   ├─ home/                  首页
   ├─ scan/                  拍摄 + OCR 校对 + 归档
   ├─ detail/                详情、编辑、手写板
   └─ widgets/               图片、标签、卡片、空状态、图片查看器、录音弹层与播放器
```

### OCR

- 使用 `google_mlkit_text_recognition` 的端上中文模型，**无需联网、不上传图片**。
- OCR 在 `OcrService` 接口之后，测试与后续替换（云端 OCR、其他引擎）都不影响业务层。
- 识别结果先展示原始文本，用户可逐字校对；题干与现场文本分开保存，并保留 `OcrRevision` 历史。
- 识别失败或环境不支持时给出提示，仍可手动录入，流程不中断。

### 自动归类与相似度

- 题型分类：每个题型配置关键词与正则加权规则，取最高分并归一化为置信度；当前自动选中 Top 2，用户可取消或补选。
- 相似度：`0.5 × 题型 Jaccard + 0.4 × 题干文本相似度 + 0.1 × 错因 Jaccard`
- 题干相似度：去空白与标点后做字符二元组 Jaccard，避免分词依赖。
- 同标签题：题型 / 错因标签有交集即命中，按创建时间倒序展示。
- 全部本地计算，不依赖网络。

### 数据模型

`WrongQuestion` 保存：

- 题干文本、题目原图、错题现场图
- 两份原始 OCR 文本、OCR 修订历史（机器结果 / 人工校对、引擎、耗时）
- 题型标签（自动 + 可补充）、错因标签（手动 + 自定义）
- 正确答案、多条解法、掌握度、星标
- 备注列表：文字 / 手写图路径 / 录音路径与时长
- 创建与更新时间

SQLite 使用单表 `wrong_questions (id, problem_text, created_at, updated_at, payload)`，完整对象以 JSON 存入 `payload`，结构简单、迁移成本低；接口层为 `WrongQuestionRepository`，可平滑替换为远程同步实现。

### 本地存储

- 数据库：应用文档目录 `cuotixing.db`
- 图片：`.../media/images/<uuid>.jpg|png`
- 录音：`.../media/audio/<uuid>.m4a`
- 手写：`.../media/images/<uuid>.png`（`notes/` 目录预留）
- 删除错题时同步清理关联媒体文件。

---

## 运行与构建

### 环境

- Flutter 3.35+（本项目在 Flutter 3.50 / Dart 3.14 下开发）
- Android：JDK 21、Android SDK 36、minSdk 24（Android 7.0）
- iOS：Xcode 15+、CocoaPods（需在 macOS 上操作）

### 启动

```bash
flutter pub get
flutter run                 # 连接真机 / 模拟器
```

> 相机、相册、录音在真机上体验最佳；模拟器没有相机时可用相册与手动录入。

### Android

```bash
flutter build apk --release            # 产物 build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release      # 上架用 AAB
```

模板默认使用 debug 签名，正式发布前请在 `android/app/build.gradle.kts` 配置自己的 `signingConfig`。

### iOS

```bash
cd ios && pod install && cd ..
flutter run -d ios
flutter build ipa --release
```

`Info.plist` 已配置相机、相册、麦克风权限说明；发布前替换 Bundle ID、签名团队与商店图标素材（`assets/branding/store_icon_1024.png`）。

### 权限

| 平台 | 权限 | 说明 |
| --- | --- | --- |
| Android | `RECORD_AUDIO` | 语音备注（运行时申请） |
| Android | 相机 Intent | 调起系统相机拍摄题目 / 错题现场，无需额外相机权限 |
| Android | 系统 Photo Picker | 选取已有照片，无需读取整个相册 |
| iOS | `NSCameraUsageDescription` | 拍摄错题 |
| iOS | `NSPhotoLibraryUsageDescription` | 选取照片 |
| iOS | `NSMicrophoneUsageDescription` | 语音备注 |

相机为可选特性（平板无相机也能安装使用）；未声明 `CAMERA` 权限，拍摄由系统相机应用完成。

### 测试与静态检查

```bash
flutter analyze     # 应输出 No issues found!
flutter test        # 分类器 / 状态 / 首页冒烟测试
```

测试使用 `InMemoryRepository` 与假 OCR 服务，不依赖设备能力。

---

## 设计说明与取舍

- **Android 优先、保留 iOS**：Flutter 单代码库；OCR、图片、录音、SQLite 均有跨端实现，iOS 工程已生成，只需在 macOS 上完成签名与 `pod install`。
- **端上 OCR**：隐私优先、离线可用；中文手写/印刷混排识别率有限，因此始终保留原图与人工校对入口，并把「原始 OCR → 人工修订」作为一等数据。
- **规则分类器**：可解释、可离线、可增量维护；若后续接入大模型，建议先抽出 `QuestionTagger` 接口，再替换实现，UI 与存储无需改动。
- **返回体验**：每个页面都有显式返回，扫题与手写板用 `PopScope` 拦截未保存状态，避免误退。
- **Flutter 3.50 的 `material_ui` 迁移**：当前保留 `package:flutter/material.dart` 以兼容现有生态，`analysis_options.yaml` 中集中忽略该弃用提示并注明原因，后续统一迁移。

## 已知限制 / 后续计划

- OCR 对手写过程的识别率一般，建议以原图为准并人工校对文本。
- 相似题目前为本地规则匹配，后续可引入向量检索与题库。
- 暂无云同步 / 多设备；仓储接口已预留，可接 Supabase / 自建服务。
- 语音备注暂不做转写，仅保存与回放。
- 发布前需配置正式签名、商店截图与隐私政策。

## 开发辅助脚本

```bash
python3 tool/generate_demo_assets.py     # 生成 assets/demo 示例题图（需 Pillow 与中文字体）
python3 tool/generate_app_icon.py         # 生成品牌图标源图
python3 tool/apply_launcher_icons.py     # 导出 Android mipmap 与 iOS AppIcon 全尺寸
```
