# 错题星 · 技术设计文档

| 项 | 内容 |
| --- | --- |
| 版本 | v2.0 |
| 对应代码 | `feat/ai-plugins-papers` 分支 |
| 技术栈 | Flutter 3.35 / Dart 3.9 / Provider / SQLite / ML Kit / OpenAI 兼容大模型 |
| 目标平台 | Android（主）、iOS（同代码库） |

## 1. 设计目标与约束

- **默认离线、可选云端**：OCR、归类、相似度、存储默认全部端上完成；拍照识图与题目解答可切换到第三方 AI 大模型 API，切换开关实时生效。
- **原始数据不丢**：原图永远保留；OCR 机器原文与人工修订分开存档。
- **可替换**：OCR 通过接口隔离（端上 / 云端可插拔）；存储通过 Repository 隔离；AI 走 OpenAI 兼容协议，平台可增删。
- **结构化优先**：题目、标签、解法、备注独立建表，便于跨平台迁移与交给 AI agent（如 Muse、小豆）分析。
- **单代码库跨端**：不写平台专属 UI；平台差异收敛在权限与构建配置。
- **密钥安全**：API Key 只进系统安全存储，不落库、不导出。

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
| AI 调用 | `http` | dio | 轻量、`Client` 可注入，测试用 `MockClient` 且天然禁网 |
| PDF 生成 | `pdf` | printing | 纯 Dart，可内嵌 CJK 字体；`printing` 依赖联网字体 |
| 分享/下载 | `share_plus` | — | 交给系统分享到「文件/下载」，走 FileProvider，无需存储权限 |
| 密钥存储 | `flutter_secure_storage` | shared_preferences | Android Keystore / iOS Keychain，仅存 API Key |

> 依赖备注：`pdf` 与图片包对 `archive` 版本要求冲突，`pubspec.yaml` 用 `dependency_overrides: archive ^4.7.1` 解决，勿删。

## 3. 整体架构

```mermaid
flowchart TD
  UI[UI 层<br/>home / scan / detail / settings / papers] --> ST[AppState<br/>Provider + ChangeNotifier]
  UI --> SET[SettingsController<br/>Provider + ChangeNotifier]
  ST --> REPO[WrongQuestionRepository]
  REPO --> SQL[(SQLite v2<br/>questions / ocr_revisions / solutions<br/>notes / question_tags / papers / paper_items<br/>ai_profiles / app_settings)]
  REPO --> MEM[InMemoryRepository<br/>测试/降级]
  ST --> OCR[RoutingOcrService]
  OCR --> MLKIT[MlKitOcrService<br/>端上]
  OCR --> REMOTE[RemoteVisionOcrService<br/>云端]
  SET --> AISVC[AiService]
  AISVC --> AICLI[AiClient<br/>OpenAI 兼容]
  SET --> SSTORE[SecureSecretStore<br/>Keystore / Keychain]
  ST --> CLS[QuestionClassifier]
  ST --> MEDIA[MediaStore]
  MEDIA --> FS[(App Documents<br/>media/images,audio,notes,exports)]
  UI --> MEDIA
  ST --> PB[PaperBuilder] --> PDF[PdfService]
  ST --> EXP[ExportService<br/>结构化 JSON]
```

分层规则：

- UI 只读 `AppState` / `SettingsController` 与调用其方法，不直接碰数据库与网络。
- 业务计算（分类、相似度、组卷）集中在纯函数服务，可单测。
- 平台能力（OCR、文件、数据库、安全存储、网络）在 `services` / `data`，便于替换与 mock。
- 模型层 `models` 只依赖 Dart，不依赖 Flutter。

### 模块职责

| 路径 | 职责 |
| --- | --- |
| `lib/main.dart` | 初始化目录、媒体库、SQLite v2（打开前备份 `.bak-v1`，失败明确提示）、装配 `AppState` 与 `SettingsController` |
| `lib/app.dart` | MaterialApp、主题、中文本地化 |
| `lib/core/taxonomy.dart` | 15 类题型（关键词）与 12 类错因 |
| `lib/core/app_theme.dart` | 墨蓝/珊瑚/纸色主题、卡片与输入框样式 |
| `lib/core/formatters.dart` | 日期、相对时间、时长、百分比格式化 |
| `lib/models/wrong_question.dart` | 错题、OCR 修订、解法、备注、掌握度、错误次数 |
| `lib/models/paper.dart` | 试卷、试卷题目快照、来源枚举 |
| `lib/models/ai_config.dart` | AI 平台模板、模型配置、全局开关（不含密钥） |
| `lib/data/*` | 仓储接口、SQLite v2 实现、内存实现、示例数据、AI 设置存储、密钥存储 |
| `lib/services/ocr_service.dart` | OCR 抽象与 ML Kit 实现 |
| `lib/services/routing_ocr_service.dart` | 可插拔识图路由：端上 / 云端，云端失败自动回退 |
| `lib/services/ai/*` | OpenAI 兼容客户端、能力服务、平台模板、错误类型、云端识图实现 |
| `lib/services/classifier.dart` | 题型分类、文本相似度、相似题/同标签题 |
| `lib/services/paper_builder.dart` | 历史错题合并组卷 / AI 生成题组装 |
| `lib/services/pdf_service.dart` | 内嵌中文字体的试卷 PDF 生成 |
| `lib/services/export_service.dart` | 结构化 JSON 导出落盘 |
| `lib/services/media_store.dart` | 图片导入、手写/录音落盘、导出落盘、删除 |
| `lib/state/app_state.dart` | 错题集合、筛选、统计、CRUD、关联查询、试卷与导出入口 |
| `lib/state/settings_controller.dart` | AI 模型配置、密钥、识图与出题开关 |
| `lib/ui/home` | 首页列表、筛选、分组、搜索、试卷/设置入口 |
| `lib/ui/scan` | 两步扫题：采集 → OCR 校对入库 |
| `lib/ui/detail` | 详情、编辑、手写板、AI 解答弹层 |
| `lib/ui/settings` | 设置页、模型编辑页 |
| `lib/ui/papers` | 试卷列表、组卷、预览与导出 PDF |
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
| `mistakeCount` | int | 错误次数（每点一次「又错一次」+1，可撤销） |
| `starred` | bool | 派生属性：`mistakeCount > 0` |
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
  "mistakeCount": 2,
  "starred": true,
  "createdAt": "...",
  "updatedAt": "..."
}
```

### 4.4 其它模型

- `Paper`：`id`、`title`、`source`（`history` / `ai`）、`typeTag`、`createdAt`、`meta`、`items`。
- `PaperItem`（快照式）：`id`、`questionId?`、`orderIndex`、`problemText`、`correctAnswer`、`solutions`、`typeTags`。删除原错题不影响已出的卷。
- `AiProfile`：`id`、`name`、`providerId`、`baseUrl`、`model`、`visionModel?`、`isActive`、`createdAt`。**不含 API Key**。
- `AiSettings`：`ocrUseRemote`、`aiSolveEnabled`、`activeProfileId`。

### 4.5 兼容策略

- `fromJson` 对所有字段提供默认值，新增可选字段无需升级数据库。
- 只有修改 SQL 列或索引时才需要提升 `openDatabase(version:)` 并实现 `onUpgrade`（v1 → v2 见 §5.3）。

## 5. 存储设计

### 5.1 SQLite v2（结构化拆表）

数据库版本 `version: 2`，`onConfigure` 开启 `PRAGMA foreign_keys = ON`。表结构：

```sql
CREATE TABLE questions (
  id TEXT PRIMARY KEY, problem_text TEXT NOT NULL,
  correct_answer TEXT NOT NULL DEFAULT '', problem_image TEXT, working_image TEXT,
  raw_problem_ocr TEXT NOT NULL DEFAULT '', raw_working_ocr TEXT NOT NULL DEFAULT '',
  mastery TEXT NOT NULL DEFAULT 'unmastered', mistake_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL, updated_at TEXT NOT NULL);
CREATE INDEX idx_questions_created ON questions(created_at DESC);
CREATE INDEX idx_questions_mastery ON questions(mastery);
CREATE INDEX idx_questions_mistake ON questions(mistake_count DESC);

CREATE TABLE ocr_revisions (
  id TEXT PRIMARY KEY,
  question_id TEXT NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  target TEXT NOT NULL,          -- 'problem' | 'working'
  text TEXT NOT NULL DEFAULT '', source TEXT NOT NULL DEFAULT 'ocr',
  engine TEXT, elapsed_ms INTEGER, created_at TEXT NOT NULL);
CREATE INDEX idx_ocr_q ON ocr_revisions(question_id, target, created_at);

CREATE TABLE solutions (
  id TEXT PRIMARY KEY,
  question_id TEXT NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  title TEXT NOT NULL DEFAULT '', content TEXT NOT NULL DEFAULT '',
  order_index INTEGER NOT NULL DEFAULT 0);
CREATE INDEX idx_sol_q ON solutions(question_id, order_index);

CREATE TABLE notes (
  id TEXT PRIMARY KEY,
  question_id TEXT NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  kind TEXT NOT NULL DEFAULT 'text', text TEXT, path TEXT, duration_ms INTEGER,
  created_at TEXT NOT NULL);
CREATE INDEX idx_note_q ON notes(question_id, created_at);

CREATE TABLE question_tags (            -- 标签次数 = SUM(weight)
  question_id TEXT NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
  tag_name TEXT NOT NULL, kind TEXT NOT NULL,   -- 'type' | 'error'
  weight INTEGER NOT NULL DEFAULT 1,
  PRIMARY KEY (question_id, tag_name, kind));
CREATE INDEX idx_qtag_name ON question_tags(tag_name, kind);

CREATE TABLE papers (
  id TEXT PRIMARY KEY, title TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'history', type_tag TEXT,
  created_at TEXT NOT NULL, meta TEXT);
CREATE TABLE paper_items (
  id TEXT PRIMARY KEY,
  paper_id TEXT NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
  question_id TEXT REFERENCES questions(id) ON DELETE SET NULL,   -- 快照式，删题不毁卷
  order_index INTEGER NOT NULL DEFAULT 0,
  problem_text TEXT NOT NULL, correct_answer TEXT NOT NULL DEFAULT '',
  solutions_json TEXT NOT NULL DEFAULT '[]', type_tags_json TEXT NOT NULL DEFAULT '[]');
CREATE INDEX idx_paper_items ON paper_items(paper_id, order_index);

CREATE TABLE ai_profiles (               -- 只存非密文，Key 进安全存储
  id TEXT PRIMARY KEY, name TEXT NOT NULL,
  provider_id TEXT NOT NULL DEFAULT 'custom',
  base_url TEXT NOT NULL, model TEXT NOT NULL, vision_model TEXT,
  is_active INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL);
CREATE TABLE app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
```

- 数据库文件：`<AppDocuments>/cuotixing.db`；首次创建时写入 `DemoData.build()` 的 3 条示例。
- 读取：`getAll` 用 5 条查询（主表 + 4 子表）后按 `question_id` 分组，完全复刻原语义。
- 标签次数 SQL：`SELECT tag_name, SUM(weight) AS c FROM question_tags WHERE kind = ? GROUP BY tag_name`。
- 打开失败时不再静默降级；改为明确提示用户并退化为临时内存存储。

### 5.2 媒体目录

```
<AppDocuments>/
├─ cuotixing.db
├─ cuotixing.db.bak-v1     # v1→v2 升级前的一次性备份
└─ media/
   ├─ images/   # 错题原图、手写 PNG
   ├─ audio/    # 语音备注 m4a
   ├─ notes/    # 预留（当前手写也写入 images/）
   └─ exports/  # 试卷 PDF、结构化 JSON 导出物
```

- `MediaStore.importImage` 把 image_picker 的缓存文件复制到 `images/`，避免被系统清理。
- 文件名使用 UUID，保留原扩展名；导出文件名会把 `\ / : * ? " < > |` 替换为 `_`。
- 删除错题时，`AppState.deleteQuestion` 删除 `problemImage`、`workingImage` 与所有非文字备注的 `path`；`asset:` 路径跳过。

### 5.3 v1 → v2 自动迁移

`SqfliteRepository.onUpgrade` 在单事务内执行（抛错自动回滚，保持 v1 可用）：

1. `_createSchema`（全部 `IF NOT EXISTS`）。
2. 读 `SELECT id, payload FROM wrong_questions`。
3. 逐行 `jsonDecode` → `LegacyConversion.toStructured`（纯函数，可单测）：
   - `mistake_count = payload['mistakeCount'] ?? (payload['starred'] == true ? 1 : 0)`
   - `typeTags` / `errorTags` → `question_tags`（`weight = 1`）
   - `solutions` → 行，`order_index` 取原下标
   - `notes` → 行，保留原 `id/kind/text/path/durationMs/createdAt`
   - `ocrHistory` 每条 → `ocr_revisions(target='problem')`；`rawWorkingOcr` 非空再补一条 `target='working'`
   - `rawProblemOcr` / `rawWorkingOcr` 冗余写入主表列
4. `db.batch()` 批量插入后 `commit(noResult: true)`。
5. `DROP TABLE wrong_questions;`

打开数据库前，`main.dart` 会 best-effort 复制一份 `<db>.bak-v1`，进一步降低升级失败的数据丢失风险。

### 5.4 结构化 JSON 导出

`ExportRepository.exportBundle()` 输出一个自描述数据包（`ExportService` 落盘到 `exports/`），字段包含：

- `schema`（`cuotixing.export`）、`schemaVersion`、`exportedAt`
- `totals`：题目数、错误总次数等汇总
- `tags`：题型 / 错因及次数
- `papers`：试卷与题目快照
- `questions`：题目 + OCR 修订 + 解法 + 备注 + 标签；图片路径归一为 `media/...` 相对路径（`asset:` 前缀保持原样）

**不含任何 API Key**。该格式面向跨平台迁移与 AI agent 消费，结构稳定、易解析。


## 6. OCR 流水线

识图引擎可插拔：`RoutingOcrService` 每次识别时实时读取设置——默认走端上 `MlKitOcrService`；若开启云端且当前模型支持视觉，则走 `RemoteVisionOcrService`（OpenAI 兼容视觉接口），**云端抛错自动回退端上**并在 `engine` 标注「云端失败，已回退」。

```mermaid
sequenceDiagram
  participant U as 用户
  participant S as ScanScreen
  participant M as MediaStore
  participant O as RoutingOcrService
  participant C as QuestionClassifier
  participant A as AppState

  U->>S: 拍照/相册（题目、现场）
  S->>M: importImage() 复制到私有目录
  U->>S: 开始识别
  S->>O: recognize(problemImage)
  Note over O: 按设置路由：端上 / 云端，云端失败自动回退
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

计数语义：`mistakeCount` 表示错误次数，「又错一次」+1、菜单可撤销 -1；`starred` 为派生属性（`mistakeCount > 0`）。标签次数优先走 `TagStatsRepository.tagCounts()`（SQL 聚合 `SUM(weight)`），否则回退内存 fold；结果缓存并在 CRUD 后刷新。`buildStats()` 汇总为 `QuestionStats` 供后续分析。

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
- 权限：`RECORD_AUDIO` 与 `INTERNET`（云端 OCR / AI 解答）；拍照走系统相机 Intent，相册走系统 Photo Picker。
- 发布配置目前使用 debug 签名，上架前需替换。

### iOS

- 工程已生成，`Info.plist` 配置相机、相册、麦克风用途说明。
- 需在 macOS 执行 `pod install` 并配置签名团队；未在 CI 环境验证。

### 图标

- 源图由 `tool/generate_app_icon.py` 生成，`tool/apply_launcher_icons.py` 导出：
  - Android：`mipmap-*/ic_launcher.png` + 自适应前景 + `mipmap-anydpi-v26/ic_launcher.xml`
  - iOS：`AppIcon.appiconset` 全尺寸
- 未引入 `flutter_launcher_icons`，避免额外依赖。

### 字体

- 试卷 PDF 中文必须内嵌字体：`assets/fonts/NotoSansSC-VF.ttf`（Noto Sans SC，可变字重），许可证为 **SIL Open Font License 1.1**，随包附带 `assets/fonts/OFL.txt`。
- 该字体仅作为 asset 引入（不进 `pubspec` 的 `fonts:` 段），由 `PdfService` 通过 `rootBundle.load` 读取并 `pw.Font.ttf(byteData)` 全量套用（base/bold/italic/boldItalic）。
- 系统自带中文字体（如 `msyh.ttc` / `simhei.ttf`）版权不允许打包进公开仓库，禁止使用。
- 本机无 Python/fonttools，暂未做字体子集化，先内置完整 OFL 字体。

## 13. 测试策略

| 层级 | 文件 | 覆盖 |
| --- | --- | --- |
| 单元 | `test/classifier_test.dart` | 一元二次/分式/空文本分类；相似度排序；同标签 |
| 单元 | `test/app_state_test.dart` | 筛选/清空、CRUD 同步、统计、错误次数 |
| 单元 | `test/question_mapper_test.dart` | 结构化编解码与 v1 → 结构化转换 |
| 单元 | `test/structured_repo_test.dart` | 内存仓储的标签聚合、试卷、JSON 导出 |
| 单元 | `test/counting_test.dart` | 错误次数与标签次数 |
| 单元 | `test/ai_client_test.dart` | URL 拼接、缺 Key、错误码映射、超时、视觉请求体（`MockClient`，不触网） |
| 单元 | `test/ai_service_test.dart` | JSON 围栏剥离与解析、解析失败兜底 |
| 单元 | `test/settings_controller_test.dart` | 模型配置增删改、active/开关持久化、密钥读写 |
| 单元 | `test/routing_ocr_test.dart` | 端上/云端路由与云端失败回退 |
| 单元 | `test/paper_builder_test.dart` | 历史组卷与 AI 出题组装 |
| 单元 | `test/export_test.dart` | 结构化 JSON 落盘与文件名安全化 |
| Widget | `test/app_state_test.dart` | 首页渲染品牌、统计、示例题（假 OCR + 内存仓储） |

- `InMemoryRepository` 与 `_FakeOcr` 使测试不依赖设备。
- AI 相关测试一律注入 `MockClient` / 假客户端，禁止真实联网。
- 当前无集成测试与真机自动化；真机手工验收清单见 PRD §9。

## 14. 关键设计决策

1. **默认端上 OCR、可选云端**：隐私、离线、零成本优先；识别质量用「保留原图 + 人工校对 + 原文留档」兜底，需要更强识别时切第三方大模型。
2. **规则分类器而非模型**：可解释、可离线、便于按教材版本维护关键词；后续可换接口实现。
3. **结构化拆表存储**：题目、标签、解法、备注独立成表，标签次数用 SQL 聚合；便于迁移与 AI agent 分析。
4. **OCR 历史一等公民**：满足「错误 OCR 过程」需求，也为后续评估 OCR 质量提供数据。
5. **Provider 而非重型状态框架**：页面与状态规模小，避免模板代码。
6. **Material 3 定制主题**：纸感背景 + 墨蓝 + 珊瑚，贴近学习场景，不引入图片背景以保证性能。
7. **AI 走 OpenAI 兼容协议 + 密钥独立存储**：一套客户端对接多家平台；Key 进系统安全存储，配置与导出都不含密钥。

## 15. 已知限制与技术债

- 手写过程 OCR 精度有限，仍以原图为准。
- 现场图的人工修订不进入 `ocrHistory`（题干有）。
- 相似题阈值与权重为经验值，未用真实数据评估。
- 同标签题仅按时间排序，未按标签重合度排序。
- `QuestionClassifier` 是具体类，替换为大模型需要先抽接口。
- `MediaStore.noteDir` 预留未使用；手写图落在 `images/`。
- Flutter 3.50 弃用 `package:flutter/material.dart`，当前集中忽略提示，待生态迁移到 `material_ui`。
- 无数据库加密；敏感场景可接 SQLCipher。
- AI 出题/解答依赖模型按约定返回 JSON；已做围栏剥离与纯文本兜底，但结果仍需人工校对。
- 试卷 PDF 未内嵌题目原图（仅文本快照）；`Paper` 的迁移走 JSON，不做跨设备行级同步。
- 中文字体未子集化，APK 体积因此偏大（OFL 字体已随包）。

## 16. 演进方向

| 方向 | 设计建议 |
| --- | --- |
| 云同步 | 保留本地库为主库，新增 `SyncingRepository` 装饰器；用 `updatedAt` + 设备 ID 做增量与冲突合并 |
| 大模型分类 | 抽出 `QuestionTagger` 接口，规则与远端实现可切换；远端失败回退本地 |
| 向量相似 | 题干 embedding 存本地向量表，余弦相似度替代 bigram；冷启动可继续用规则 |
| 公式识别 | OCR 结果增加 LaTeX 字段，展示层接 KaTeX/Flutter 公式组件 |
| 语音转写 | 录音后接端上 ASR，转写文本作为备注正文，原音频保留 |
| 复习计划 | 基于 `mastery` 与 `updatedAt` 生成 SRS 队列，新增复习页 |
| 分析报告 | 基于 `buildStats()` 与导出 JSON，按题型/错因/错误次数生成阶段报告 |
| 试卷还原 | 组卷时按 `questionId` 取原图内嵌进 PDF，保留书写空间 |
| 字体瘦身 | 引入 fonttools 子集化，或按需下载字体，减小包体 |

## 17. AI 层与可插拔识图

### 17.1 客户端

`AiClient`（`lib/services/ai/ai_client.dart`）统一走 OpenAI 兼容的 `{baseUrl}/chat/completions`：

- `chat(messages)` 文本对话；`vision(prompt, imagePath)` 把本地图片编码为 base64 data-url 提交。
- `http.Client` 构造注入，测试用 `MockClient`，天然禁网护栏。
- 超时 60s（可配）；错误统一映射为 `AiException`，`kind ∈ {noKey, network, timeout, auth, rateLimit, server, badResponse}`，`userMessage` 为中文提示。
- 响应体按 UTF-8 解码，避免中文乱码。

### 17.2 能力与平台

`AiService` 提供 `recognizeImage` / `solve` / `generatePaper` / `testConnection`。`solve` 与 `generatePaper` 要求模型返回严格 JSON，解析前先剥离 ` ```json ` 围栏；解析失败走纯文本兜底，不报错。

预置平台（OpenAI 兼容，可加自定义）：

| providerId | baseUrl | model | visionModel |
| --- | --- | --- | --- |
| deepseek | `https://api.deepseek.com/v1` | `deepseek-chat` | — |
| dashscope | `https://dashscope.aliyuncs.com/compatible-mode/v1` | `qwen-plus` | `qwen-vl-max` |
| glm | `https://open.bigmodel.cn/api/paas/v4` | `glm-4-plus` | `glm-4v` |
| kimi | `https://api.moonshot.cn/v1` | `moonshot-v1-8k` | `moonshot-v1-8k-vision-preview` |
| ark | `https://ark.cn-beijing.volces.com/api/v3` | `doubao-1-5-pro-32k` | `doubao-1-5-vision-pro` |
| openai | `https://api.openai.com/v1` | `gpt-4o-mini` | `gpt-4o-mini` |
| custom | 手填 | 手填 | 手填 |

### 17.3 密钥与设置

- `SecretStore` 抽象：`SecureSecretStore`（Keystore / Keychain）、`MemorySecretStore`（测试）。Key 以 `ai_key_<profileId>` 为键。
- `SettingsController`：读取 `ai_profiles` / `app_settings`，暴露 `profiles`、`activeProfile`、`ocrUseRemote`、`aiSolveEnabled`、`apiKeyOf()`、`testConnection()`。
- `RoutingOcrService` 每次识别实时读取设置，云端失败回退端上（见 §6）。

### 17.4 设置页

- 识图引擎开关、AI 解答开关、模型列表（选择/编辑/删除）、新增模型、测试连接、关于。
- 模型编辑页选择平台模板自动填充 baseUrl/model/visionModel；API Key 掩码输入，可清除；保存时为空则保留原 Key。

## 18. 组卷、PDF 与导出

- `PaperBuilder`：`fromQuestions`（历史错题合并）与 `fromGenerated`（AI 出题）都生成**快照式** `Paper`，先存入 `papers` / `paper_items`，删除原错题不影响。
- `PdfService`：`pw.Document(theme: ThemeData.withFont(base/bold/italic/boldItalic: font))` 全局套用 Noto Sans SC；含题目页与参考答案页，页脚显示页码。
- `PaperPreviewScreen`：切换是否显示答案，导出 / 下载 PDF（`share_plus` 交系统分享到文件/下载）。
- `ExportService.writeBundle`：把 `ExportRepository.exportBundle()` 写成缩进 JSON 到 `media/exports/`，供迁移或 AI agent 分析。

