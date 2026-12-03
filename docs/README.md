# 项目文档索引

本目录保存错题星的需求、设计与二次开发说明，目的是让后续开发者不依赖口头背景即可接手。

## 阅读顺序

| 顺序 | 文档 | 适合谁 | 内容 |
| --- | --- | --- | --- |
| 1 | [PRD.md](PRD.md) | 产品、开发、测试 | 背景、原始需求、14 条功能需求、验收清单、版本规划 |
| 2 | [DESIGN.md](DESIGN.md) | 开发 | 技术选型、架构、数据模型、存储、OCR、分类与相似度、构建、技术债 |
| 3 | [DEVELOPMENT.md](DEVELOPMENT.md) | 开发 | 环境、运行、常见改造 recipe、调试、发布、协作规范 |

## 文档与代码的对应关系

| 文档章节 | 主要代码 |
| --- | --- |
| PRD FR-01~04 | `lib/ui/scan/scan_screen.dart`、`lib/services/ocr_service.dart`、`lib/models/wrong_question.dart` |
| PRD FR-05~07 | `lib/core/taxonomy.dart`、`lib/services/classifier.dart`、`lib/ui/home/home_screen.dart` |
| PRD FR-08~09 | `lib/ui/detail/detail_screen.dart`、`lib/services/classifier.dart` |
| PRD FR-10 | `lib/ui/scan/scan_screen.dart`、`lib/ui/detail/handwriting_screen.dart` |
| PRD FR-11 | `lib/ui/detail/handwriting_screen.dart`、`lib/ui/widgets/voice_*.dart` |
| PRD FR-13 | `lib/data/sqflite_repository.dart`、`lib/services/media_store.dart`、`lib/state/app_state.dart` |
| DESIGN §5 | `lib/data/*`、`lib/services/media_store.dart` |
| DESIGN §7~8 | `lib/services/classifier.dart` |

## 维护约定

1. **需求先于实现**：新增/变更功能，先改 `PRD.md` 的功能条目与验收标准，再改代码。
2. **设计随代码同步**：涉及模型、存储、算法、权限、构建的改动，同一提交内更新 `DESIGN.md`。
3. **二次开发经验回流**：踩过的坑与通用改法补到 `DEVELOPMENT.md` 的「常见问题」。
4. **文档中的数字要可验证**：题型/错因数量、测试数量、minSdk、权重阈值等，改动后同步更新。
5. **不写未实现的能力**：规划内容放在「版本规划 / 演进方向」，并明确标注未实现。

## 当前基线

- 版本：v0.1.0（`pubspec.yaml`）
- 分支：`main`
- 验证：`flutter analyze` 无问题；`flutter test` 10/10
- 构建：Android release APK 可产出；iOS 工程待 macOS 验证
- 未完成：正式签名、真机全量验收、云同步
