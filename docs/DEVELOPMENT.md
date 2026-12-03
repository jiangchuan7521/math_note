# 错题星 · 二次开发指南

面向拿到仓库后要改功能、换引擎或接入云同步的开发者。需求背景见 [PRD](PRD.md)，架构与算法细节见 [DESIGN](DESIGN.md)。

## 1. 环境准备

| 依赖 | 版本 | 说明 |
| --- | --- | --- |
| Flutter | 3.35+（验证于 3.50.1） | `flutter --version` |
| Dart | 3.9+（验证于 3.14.0） | 随 Flutter |
| JDK | 21 | Android Gradle 构建 |
| Android SDK | 36 | `flutter doctor` 检查 |
| Xcode | 15+ | 仅 iOS，需 macOS |

```bash
flutter doctor
flutter doctor --android-licenses
```

## 2. 克隆、运行、构建

```bash
git clone git@github.com:jiangchuan7521/math_note.git
cd math_note
flutter pub get

flutter analyze          # 静态检查，当前应为 No issues found
flutter test             # 单元 + 冒烟，当前 10 个
flutter devices          # 确认手机/模拟器
flutter run              # 调试运行，r 热重载 / R 热重启
```

Android 构建：

```bash
flutter build apk --release       # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release # 上架用 AAB
```

iOS：

```bash
cd ios && pod install && cd ..
flutter run -d ios
```

## 3. 目录速查

```
lib/
├─ app.dart / main.dart       入口与依赖注入
├─ core/                      主题、格式化、题型/错因字典
├─ models/                    WrongQuestion 等纯 Dart 模型
├─ data/                      仓储接口 + SQLite/内存实现 + 示例数据
├─ services/                  OCR、分类器、媒体文件
├─ state/                     AppState（Provider）
└─ ui/                        home / scan / detail / widgets

test/                         分类器、状态、首页冒烟
tool/                         演示图、图标生成脚本（Python + Pillow）
docs/                         本目录
assets/demo/                  3 道示例题的图片
assets/branding/              图标源图与商店图标
```

## 4. 常见二次开发任务

### 4.1 新增题型或调整关键词

1. 编辑 `lib/core/taxonomy.dart` 的 `Taxonomy.types`，追加 `QuestionType('名称', ['关键词', ...])`。
2. 如需符号级加成，在 `lib/services/classifier.dart` 的 `_patternBoost` 增加分支。
3. 补一个分类用例到 `test/classifier_test.dart`，运行 `flutter test`。
4. 首页筛选条会自动出现新题型，无需改 UI。

> 关键词尽量选「教材术语 + 常见符号」，避免过短（如「圆」会命中「圆心」「圆周」以外的无关文本，可配合正则加成）。

### 4.2 调整自动选中策略

当前 `_runOcr` 在 `lib/ui/scan/scan_screen.dart` 中无条件选中 Top 2。若只想高置信度自动选：

```dart
for (final g in guesses) {
  if (g.confidence >= 0.6) _typeTags.add(g.name);
}
```

阈值建议先用真实错题样本评估，避免漏选导致用户手动补标签。

### 4.3 新增错因类型

编辑 `lib/core/taxonomy.dart` 的 `Taxonomy.errorTypes` 即可；筛选条、编辑页、详情页均从该列表读取。自定义标签入口已支持用户临时添加。

### 4.4 给 WrongQuestion 加字段

1. 在 `lib/models/wrong_question.dart` 增加字段、构造参数、`copyWith`、`toJson`、`fromJson`。
2. `fromJson` 必须给默认值，兼容旧 JSON（数据库里已有记录）。
3. 若字段需要展示，改详情/编辑/扫题页。
4. 只有改动 SQL 列或索引时才需要升 `SqfliteRepository.open` 的 `version` 并实现 `onUpgrade`。

示例：

```dart
final String? source; // 题目来源：作业/考试/其他

// fromJson
source: json['source'] as String?,
```

### 4.5 替换 OCR 引擎

1. 新建类实现 `OcrService`：

```dart
class CloudOcrService implements OcrService {
  @override
  Future<OcrOutcome> recognize(String imagePath) async { ... }

  @override
  Future<void> dispose() async { ... }
}
```

2. 在 `lib/main.dart` 注入：

```dart
final state = AppState(
  repository: repository,
  ocr: CloudOcrService(), // 替换这里
  media: media,
);
```

3. `OcrOutcome` 的 `engine` 会写入 OCR 档案，建议填可读名称；`elapsedMs` 用于展示耗时。
4. 失败请抛异常，`ScanScreen` 会提示并允许手动输入。

### 4.6 替换题型分类器

`AppState.classifier` 当前类型是具体的 `QuestionClassifier`。接大模型前建议先抽接口：

```dart
abstract class QuestionTagger {
  List<TypeGuess> classify(String text);
}
```

让 `QuestionClassifier implements QuestionTagger`，`AppState` 依赖接口；远端实现失败时回退本地规则，保证离线可用。

### 4.7 调整相似度

修改 `lib/services/classifier.dart`：

- 权重：`similarity()` 中的 `0.5 / 0.4 / 0.1`。
- 阈值与数量：`similarTo(..., threshold: 0.12, limit: 5)`。
- 文本相似度：`textSimilarity()` 的 bigram 方案可换成分词或 embedding。
- 同标签排序：当前按时间倒序，可改为按标签重合数排序。

改完在 `test/classifier_test.dart` 固化预期，避免调参回归。

### 4.8 新增备注类型

1. `lib/models/wrong_question.dart` 的 `NoteKind` 增加枚举值。
2. `lib/ui/detail/detail_screen.dart` 的备注入口与 `_NoteTile` 展示分支。
3. `AppState.deleteQuestion` 中的媒体清理逻辑（非文字备注才删文件）。
4. 如涉及新文件类型，扩展 `MediaStore` 的目录与保存方法。

### 4.9 接入云同步

建议不要把同步逻辑塞进 UI：

1. 本地 SQLite 仍是主库，新增 `SyncingRepository implements WrongQuestionRepository` 装饰器。
2. `getAll` 先读本地，再后台拉远端并合并；`add/update/delete` 先写本地并打同步标记。
3. 冲突合并用 `updatedAt` + 设备 ID；删除用软删除（`deletedAt`）避免「删除后又被同步回来」。
4. 媒体文件先上传对象存储，payload 里保存远端 URL 与本地路径，展示优先本地。
5. 同步失败要静默重试，不能阻塞录入。

### 4.10 修改主题 / 品牌

- 颜色与组件样式集中在 `lib/core/app_theme.dart`（`AppColors` + `ThemeData`）。
- 应用名：`android/app/src/main/AndroidManifest.xml` 的 `android:label`、`ios/Runner/Info.plist` 的 `CFBundleDisplayName`。
- 图标：改 `tool/generate_app_icon.py` 后依次运行：

```bash
python3 tool/generate_app_icon.py
python3 tool/apply_launcher_icons.py
```

### 4.11 重新生成演示题图

```bash
python3 tool/generate_demo_assets.py
```

依赖 Pillow 与中文字体。脚本会优先查找 `tool/fonts/`（已被 `.gitignore` 排除），也可放在 `/tmp/fonts/`。输出覆盖 `assets/demo/q1~q3`。字体仅用于生成图片，不随仓库分发，商用前确认字体授权。

## 5. 调试技巧

### Android 真机

```bash
adb devices -l
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n com.cuotixing.cuotixing/.MainActivity
adb logcat -s flutter AndroidRuntime
```

数据库与媒体目录（debug 包可访问）：

```bash
adb shell run-as com.cuotixing.cuotixing ls -l app_flutter
adb shell run-as com.cuotixing.cuotixing ls -l app_flutter/media/images
```

清空数据重新体验首次启动（会删除全部本地错题）：

```bash
adb shell pm clear com.cuotixing.cuotixing
```

### 常见问题

| 现象 | 原因 / 处理 |
| --- | --- |
| `Missing class ... ChineseTextRecognizerOptions` | 缺 `implementation("com.google.mlkit:text-recognition-chinese:16.0.1")`，见 `android/app/build.gradle.kts` |
| Release 包 OCR 崩溃 | 检查 `android/app/proguard-rules.pro` 是否保留，中文库是否被打包 |
| `flutter` 不是命令 | 未安装或未把 `flutter/bin` 加入 PATH |
| 手机不显示在 `flutter devices` | USB 调试未开 / USB 用途不是传输文件 / 驱动缺失 / 未点允许 |
| 相机在模拟器打不开 | 模拟器无相机，用相册或手动录入 |
| `material_ui` 弃用提示 | Flutter 3.50 迁移提醒，已在 `analysis_options.yaml` 集中忽略，后续统一迁移 |
| 首页没数据 | 数据库初始化失败会降级内存并打印日志；查看 `flutter logs` |

## 6. 发布配置

### Android 正式签名

1. 生成 keystore：

```bash
keytool -genkey -v -keystore ~/keys/cuotixing.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias cuotixing
```

2. 新建 `android/key.properties`（已在 `.gitignore`，不要提交）：

```properties
storePassword=***
keyPassword=***
keyAlias=cuotixing
storeFile=/absolute/path/to/cuotixing.jks
```

3. 在 `android/app/build.gradle.kts` 读取并配置 `signingConfigs.release`，把 `buildTypes.release.signingConfig` 指向它。
4. `flutter build appbundle --release`，上传 AAB。

### 版本号

`pubspec.yaml` 的 `version: 0.1.0+1`（语义版本 + versionCode）。每次发版递增 `+N`。

### iOS

1. Xcode 打开 `ios/Runner.xcworkspace`。
2. 修改 Bundle Identifier 与 Team。
3. 确认 `Info.plist` 权限文案符合实际上架要求。
4. `flutter build ipa --release`。

## 7. 协作规范

- 提交前必须：`flutter analyze` 无问题、`flutter test` 全绿。
- 需求变更先改 `docs/PRD.md`；架构/算法变更同步 `docs/DESIGN.md`；代码与文档同一提交。
- 提交信息用「类型: 摘要」，例如：
  - `feat: 支持按错因统计`
  - `fix: 修复删除错题后图片残留`
  - `docs: 补充云同步设计`
- 不提交：`build/`、`.dart_tool/`、`android/local.properties`、`key.properties`、`*.jks`、`tool/fonts/`。
- 新增三方依赖前先评估包体积与离线可用性；本项目刻意保持无网络依赖。

## 8. 测试建议

新增功能至少覆盖：

- 纯逻辑（分类、相似度、格式化）→ 单元测试。
- 状态变更（增删改、筛选、统计）→ `AppState` 测试，用 `InMemoryRepository`。
- 页面关键路径 → Widget 测试，用假 OCR，避免依赖相机。

真机手工清单见 [PRD §9](PRD.md#9-验收清单)。
