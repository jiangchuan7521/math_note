# 错题星 · 技术设计文档

| 项 | 内容 |
| --- | --- |
| 版本 | v1.0 |
| 对应代码 | `main` 分支 v0.1.0 |
| 技术栈 | Flutter 3.50 / Dart 3.14 / Provider / SQLite / ML Kit |
| 目标平台 | Android（主）、iOS（同代码库） |

## 1. 设计目标与约束

- **离线可用**：OCR、归类、相似度、存储全部端上完成。
- **原始数据不丢**：原图永远保留；OCR 机器原文与人工修订分开存档。
- **可替换**：OCR 通过接口隔离；存储通过 Repository 隔离。
- **单代码库跨端**：不写平台专属 UI；平台差异收敛在权限与构建配置。
- **首版不过度设计**：单表 JSON 存储、规则分类器、Provider 状态，优先把流程跑通。

## 2. 技术选型

| 领域 | 方案 | 备选 | 取舍理由 |
| --- | --- | --- | --- |
| 跨端框架 | Flutter | React Native / 原生双端 | 一套 UI 与业务代码，Android 优先且 iOS 成本低 |
| 状态管理 | Provider + ChangeNotifier | Riverpod / Bloc | 页面规模小，Provider 足够且上手快 |
| 本地数据库 | sqflite | Hive / Isar / Drift | 官方生态稳定，SQL 便于后续统计与迁移 |
| OCR | Google ML Kit 中文（端上） | 云端 OCR / PaddleOCR | 免费、离线、隐私好；手写精度有限但可人工校对 |
| 图片选择 | image_picker | camera + photo_manager | 覆盖拍照与相册，系统 Photo Picker 无需相册权限 |
| 录音 | record + audioplayers | just_audio | 录制/播放 API 简单，满足备注场景 |
| 手写 | 自绘 Canvas + RepaintBoundary | signature 等三方包 | 可控笔迹、纸张背景与导出分辨率 |
| ID | uuid v4 | 自增 ID | 端上生成，未来同步不冲突 |
| 定位/日期 | path_provider + intl | — | 标准方案，中文本地化 |

## 3. 整体架构

```mermaid
flowchart TD
  UI[UI 层<br/>home / scan / detail / widgets] --> ST[AppState<br/>Provider + ChangeNotifier]
  ST --> REPO[WrongQuestionRepository]
  REPO --> SQL[(SQLite<br/>wrong_questions)]
  REPO --> MEM[InMemoryRepository<br/>测试/降级]
  ST --> OCR[OcrService]
  OCR --> MLKIT[ML Kit 中文识别]
  ST --> CLS[QuestionClassifier]
  ST --> MEDIA[MediaStore]
  MEDIA --> FS[(App Documents<br/>media/images,audio,notes)]
  UI --> MEDIA
```

分层规则：

- UI 只读 `AppState` 与调用其方法，不直接碰数据库。
- 业务计算（分类、相似度）集中在 `QuestionClassifier`，纯函数、可单测。
- 平台能力（OCR、文件、数据库）在 `services` / `data`，便于替换与 mock。
- 模型层 `models` 只依赖 Dart，不依赖 Flutter。

### 模块职责

| 路径 | 职责 |
| --- | --- |
| `lib/main.dart` | 初始化目录、媒体库、SQLite（失败降级内存）、注入 `AppState` |
| `lib/app.dart` | MaterialApp、主题、中文本地化 |
| `lib/core/taxonomy.dart` | 15 类题型（关键词）与 12 类错因 |
| `lib/core/app_theme.dart` | 墨蓝/珊瑚/纸色主题、卡片与输入框样式 |
| `lib/core/formatters.dart` | 日期、相对时间、时长、百分比格式化 |
| `lib/models/wrong_question.dart` | 错题、OCR 修订、解法、备注、掌握度 |
| `lib/data/*` | 仓储接口、SQLite 实现、内存实现、示例数据 |
| `lib/services/ocr_service.dart` | OCR 抽象与 ML Kit 实现 |
| `lib/services/classifier.dart` | 题型分类、文本相似度、相似题/同标签题 |
| `lib/services/media_store.dart` | 图片导入、手写/录音落盘、删除 |
| `lib/state/app_state.dart` | 错题集合、筛选、统计、CRUD、关联查询 |
| `lib/ui/home` | 首页列表、筛选、分组、搜索 |
| `lib/ui/scan` | 两步扫题：采集 → OCR 校对入库 |
| `lib/ui/detail` | 详情、编辑、手写板 |
| `lib/ui/widgets` | 图片、标签、卡片、空状态、图片查看器、录音 |

## 4. 数据模型

### 4.1 枚举

```dart
enum Mastery { unmastered('未掌握'), reviewing('需复习'), mastered('已掌握') }
enum NoteKind { text('文字'), handwriting('手写'), voice('语音') }
```

### 4.2 WrongQuestion

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `id` | String | UUID v4 |
| `problemText` | String | 题干（校对后） |
| `problemImage` | String? | 题目原图路径；`asset:` 前缀表示内置资源 |
| `workingImage` | String? | 错题现场原图路径 |
| `rawProblemOcr` | String | 题目图机器 OCR 原文 |
| `rawWorkingOcr` | String | 现场图机器 OCR 原文 |
| `ocrHistory` | List\<OcrRevision\> | 机器/人工修订历史 |
| `typeTags` | List\<String\> | 题型标签（自动推荐 + 可调整） |
| `errorTags` | List\<String\> | 错因标签（手动） |
| `correctAnswer` | String | 正确答案 |
| `solutions` | List\<Solution\> | 多种解法 |
| `notes` | List\<QuestionNote\> | 文字/手写/语音备注 |
| `mastery` | Mastery | 掌握度 |
| `starred` | bool | 星标 |
| `createdAt/updatedAt` | DateTime | 时间戳 |

`OcrRevision`：`text`、`createdAt`、`source`（`ocr` / `manual`）、`engine`、`elapsedMs`。
`Solution`：`id`、`title`、`content`。
`QuestionNote`：`id`、`kind`、`createdAt`、`text` / `path` / `durationMs`。

### 4.3 序列化示例

```json
{
  "id": "1f0c...",
  "problemText": "解方程 x²-5x+6=0",
  "problemImage": "/data/user/0/com.cuotixing.cuotixing/app_flutter/media/images/uuid.jpg",
  "workingImage": ".../media/images/uuid.png",
  "rawProblemOcr": "解方程 x2-5x+6=0",
  "rawWorkingOcr": "(x-1)(x-6)=0 ...",
  "ocrHistory": [
    {"text": "解方程 x2-5x+6=0", "createdAt": "...", "source": "ocr", "engine": "ML Kit 中文识别（端上）", "elapsedMs": 812},
    {"text": "解方程 x²-5x+6=0", "createdAt": "...", "source": "manual"}
  ],
  "typeTags": ["方程与不等式", "整式与因式分解"],
  "errorTags": ["思路错误", "公式记错"],
  "correctAnswer": "x₁=2，x₂=3",
  "solutions": [{"id": "...", "title": "因式分解法", "content": "..."}],
  "notes": [{"id": "...", "kind": "text", "createdAt": "...", "text": "注意符号"}],
  "mastery": "unmastered",
  "starred": false,
  "createdAt": "...",
  "updatedAt": "..."
}
```

### 4.4 兼容策略

- `fromJson` 对所有字段提供默认值，新增可选字段无需升级数据库。
- 只有修改 SQL 列或索引时才需要提升 `openDatabase(version:)` 并实现 `onUpgrade`。

## 5. 存储设计

### 5.1 SQLite

```sql
CREATE TABLE wrong_questions (
  id           TEXT PRIMARY KEY,
  problem_text TEXT NOT NULL,
  created_at   TEXT NOT NULL,
  updated_at   TEXT NOT NULL,
  payload      TEXT NOT NULL
);
CREATE INDEX idx_wq_created ON wrong_questions(created_at DESC);
```

- `payload` 为 `WrongQuestion.toJson()` 的完整 JSON，查询列表时整体反序列化。
- 单表 JSON 的取舍：字段演进无需迁移，适合首版；缺点是 SQL 无法直接按标签统计，当前统计在内存完成。
- 数据库文件：`<AppDocuments>/cuotixing.db`。
- 首次创建时写入 `DemoData.build()` 的 3 条示例。
- 打开失败时 `main.dart` 降级到 `InMemoryRepository`，保证 App 仍可演示。

### 5.2 媒体目录

```
<AppDocuments>/
├─ cuotixing.db
└─ media/
   ├─ images/   # 错题原图、手写 PNG
   ├─ audio/    # 语音备注 m4a
   └─ notes/    # 预留（当前手写也写入 images/）
```

- `MediaStore.importImage` 把 image_picker 的缓存文件复制到 `images/`，避免被系统清理。
- 文件名使用 UUID，保留原扩展名。
- 删除错题时，`AppState.deleteQuestion` 删除 `problemImage`、`workingImage` 与所有非文字备注的 `path`；`asset:` 路径跳过。

## 6. OCR 流水线

```mermaid
sequenceDiagram
  participant U as 用户
  participant S as ScanScreen
  participant M as MediaStore
  participant O as MlKitOcrService
  participant C as QuestionClassifier
  participant A as AppState

  U->>S: 拍照/相册（题目、现场）
  S->>M: importImage() 复制到私有目录
  U->>S: 开始识别
  S->>O: recognize(problemImage)
  O-->>S: 文本 / 引擎 / 耗时
  S->>O: recognize(workingImage)（可选）
  S->>C: classify(problemText)
  C-->>S: TypeGuess 列表（最多 2 个）
  U->>S: 校对文本、确认标签、填写答案/解法
  S->>A: addQuestion(WrongQuestion)
```

关键行为：

- `MlKitOcrService` 懒加载 `TextRecognizer(script: chinese)`，`dispose` 时关闭。
- 超时/异常/空结果都只提示，不阻断流程；用户可以手动输入。
- 保存时构造 OCR 历史：
  - 题干 OCR 非空 → 写入一条 `source=ocr`；
  - 校对后文本与原始文本不同 → 追加一条 `source=manual`；
  - 现场 OCR 非空 → 写入一条 `source=ocr`；
  - 现场图的人工修改目前不单独留修订（技术债，见 §15）。
- 人工重新跑分类不会清空用户已选标签，只追加推荐（当前实现为追加 Top 2）。

## 7. 题型归类算法

`lib/services/classifier.dart`：

1. 题干转小写。
2. 对每个题型累加关键词得分：

   ```
   score += (1 + 0.25 × 关键词长度) × 出现次数
   ```

3. 规则加成 `_patternBoost`：
   - 方程与不等式：`x^2`、`=0`、`解方程`、`解不等式` → +3
   - 二次函数：`y=`、`顶点`、`抛物线` → +2
   - 三角形：`△`、`∠`、`AB/BC/AC` → +2
   - 圆：`⊙`、`半径`、`切线` → +2
   - 分式：`/`、`分之` → +2
   - 相似与全等：`∽`、`≌`、`相似`、`全等` → +4
4. 取分数最高的前 2 个，置信度：

   ```
   confidence = clamp(topScore / totalScore, 0.35, 0.98)
   ```

5. UI 在 OCR 完成后默认选中这 2 个题型，用户可取消。

已知限制：关键词法对表述差异大的题目会漏判；置信度是相对占比，不是概率；低置信度当前也会被自动选中（可在 `scan_screen.dart` 增加阈值过滤）。

## 8. 相似度与关联

### 8.1 相似度

```
similarity = 0.5 × typeJaccard
           + 0.4 × textSimilarity
           + 0.1 × errorJaccard
```

- `typeJaccard`：题型标签集合的 Jaccard。
- `errorJaccard`：错因标签集合的 Jaccard。
- `textSimilarity`：题干去空白与标点后，字符 bigram 集合的 Jaccard，适配中文短题干，避免分词依赖。
- 结果 clamp 到 `[0, 1]`。
- `similarTo` 过滤阈值 `0.12`，按分数降序取前 5，并生成原因文案（同题型 / 错因相似 / 题干相近）。

### 8.2 同标签题

- 取题型与错因标签并集，与候选题求交集，非空即命中。
- 按 `createdAt` 倒序取前 8（当前未按标签重合数排序，后续可优化）。

### 8.3 复杂度

- 每次详情页计算与全部错题比较，O(N × 题干长度)。百条量级无压力；千条以上建议预计算或倒排索引。

## 9. 状态管理与筛选

`AppState` 持有：

- `List<WrongQuestion> _questions`
- 筛选状态：`_query`、`_typeFilter`、`_errorFilter`、`_masteryFilter`
- 统计派生：`typeCounts`、`errorCounts`、`thisWeekCount`、`reviewCount`、`masteredCount`

`visibleQuestions` 计算顺序：题型交集 → 错因交集 → 掌握度 → 关键词（题干/答案/标签）→ 按创建时间倒序。

CRUD 均先落库再更新内存并 `notifyListeners()`；删除时联动清理媒体文件。

## 10. 导航与返回

- 全部使用 `Navigator.push(MaterialPageRoute(...))`，返回 `Navigator.pop`。
- 扫题页用 `PopScope`：
  - `_step == 0` 允许退出；
  - `_step == 1` 拦截返回并回到第 1 步，保留照片与表单。
- 手写页用 `PopScope`：有笔迹时返回弹「放弃/继续编辑」。
- 详情页 AppBar 显式返回；相似题/同标签题继续压栈，逐级返回。
- 详情页编辑保存后 `pop` 回详情并刷新（通过 `AppState.findById` 取最新数据）。

## 11. 备注与媒体

| 类型 | 交互 | 存储 |
| --- | --- | --- |
| 文字 | 详情页输入弹窗 | `QuestionNote.text` |
| 手写 | Canvas 画板，颜色/笔宽/撤销/清空 | `RepaintBoundary.toImage(pixelRatio: 2.5)` → PNG → `media/images` |
| 语音 | `record` 录音，最短 500ms | `media/audio/<uuid>.m4a`，保存 `durationMs`；`audioplayers` 回放 |

手写板背景为横线纸，导出图片包含背景，保证详情页观感一致。

## 12. 平台与构建

### Android

- `compileSdk 36`、`targetSdk 36`、`minSdk 24`，JDK 21。
- ML Kit 插件以 `compileOnly` 引用中文识别库，App 必须显式依赖：

  ```kotlin
  dependencies {
      implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
  }
  ```

  否则运行时会出现 `NoClassDefFoundError`。
- R8 对未使用的日/韩/梵文识别类加 `-dontwarn`（`android/app/proguard-rules.pro`），中文库正常打包。
- 权限：仅 `RECORD_AUDIO`；拍照走系统相机 Intent，相册走系统 Photo Picker。
- 发布配置目前使用 debug 签名，上架前需替换。

### iOS

- 工程已生成，`Info.plist` 配置相机、相册、麦克风用途说明。
- 需在 macOS 执行 `pod install` 并配置签名团队；未在 CI 环境验证。

### 图标

- 源图由 `tool/generate_app_icon.py` 生成，`tool/apply_launcher_icons.py` 导出：
  - Android：`mipmap-*/ic_launcher.png` + 自适应前景 + `mipmap-anydpi-v26/ic_launcher.xml`
  - iOS：`AppIcon.appiconset` 全尺寸
- 未引入 `flutter_launcher_icons`，避免额外依赖。

## 13. 测试策略

| 层级 | 文件 | 覆盖 |
| --- | --- | --- |
| 单元 | `test/classifier_test.dart` | 一元二次/分式/空文本分类；相似度排序；同标签 |
| 单元 | `test/app_state_test.dart` | 筛选/清空、CRUD 同步、统计 |
| Widget | `test/app_state_test.dart` | 首页渲染品牌、统计、示例题（假 OCR + 内存仓储） |

- `InMemoryRepository` 与 `_FakeOcr` 使测试不依赖设备。
- 当前无集成测试与真机自动化；真机手工验收清单见 PRD §9。

## 14. 关键设计决策

1. **端上 OCR 而非云端**：隐私、离线、零成本优先；识别质量用「保留原图 + 人工校对 + 原文留档」兜底。
2. **规则分类器而非模型**：可解释、可离线、便于按教材版本维护关键词；后续可换接口实现。
3. **单表 JSON 存储**：首版字段频繁调整，JSON 演进成本最低；统计在内存完成。
4. **OCR 历史一等公民**：满足「错误 OCR 过程」需求，也为后续评估 OCR 质量提供数据。
5. **Provider 而非重型状态框架**：页面与状态规模小，避免模板代码。
6. **Material 3 定制主题**：纸感背景 + 墨蓝 + 珊瑚，贴近学习场景，不引入图片背景以保证性能。

## 15. 已知限制与技术债

- 手写过程 OCR 精度有限，仍以原图为准。
- 现场图的人工修订不进入 `ocrHistory`（题干有）。
- 相似题阈值与权重为经验值，未用真实数据评估。
- 同标签题仅按时间排序，未按标签重合度排序。
- 单表 JSON 无法用 SQL 做标签统计；数据量大时全量反序列化有开销。
- `QuestionClassifier` 是具体类，替换为大模型需要先抽接口。
- `MediaStore.noteDir` 预留未使用；手写图落在 `images/`。
- Flutter 3.50 弃用 `package:flutter/material.dart`，当前集中忽略提示，待生态迁移到 `material_ui`。
- 无数据库加密；敏感场景可接 SQLCipher。

## 16. 演进方向

| 方向 | 设计建议 |
| --- | --- |
| 云同步 | 保留本地库为主库，新增 `SyncingRepository` 装饰器；用 `updatedAt` + 设备 ID 做增量与冲突合并 |
| 大模型分类 | 抽出 `QuestionTagger` 接口，规则与远端实现可切换；远端失败回退本地 |
| 向量相似 | 题干 embedding 存本地向量表，余弦相似度替代 bigram；冷启动可继续用规则 |
| 公式识别 | OCR 结果增加 LaTeX 字段，展示层接 KaTeX/Flutter 公式组件 |
| 语音转写 | 录音后接端上 ASR，转写文本作为备注正文，原音频保留 |
| 复习计划 | 基于 `mastery` 与 `updatedAt` 生成 SRS 队列，新增复习页 |
