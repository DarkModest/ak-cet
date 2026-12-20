# AK-CET

AK-CET 是一个基于 Dart 与 Flutter 的跨平台原生大学英语四、六级（CET-4 / CET-6）模拟考试应用（当前原生版本 `v1.0.0`），覆盖 Windows、macOS、Linux、Android、iOS 与 iPadOS。仓库同时在根目录保留 v1.3.1 单文件网页版 `ak-cet4.html`。

## 界面预览

| 试卷库与级联选卷（浅色 / 英文） | 设置与双语切换（浅色 / 中文） |
|---|---|
| ![试卷库与级联选卷](docs/screenshots/library.png) | ![设置与双语切换](docs/screenshots/settings-zh.png) |

| 阅读作答与选词填空（深色模式） | 成绩分析与 AI 评分 |
|---|---|
| ![阅读作答与选词填空](docs/screenshots/exam-reading-dark.png) | ![成绩分析与 AI 评分](docs/screenshots/results.png) |

## 项目结构

工程将纯 Dart 领域核心与 Flutter 多端壳层分离，并配套语料校验脚本与本地验证工具。

- `packages/cet_core` 是纯 Dart 领域核心，不依赖 Flutter 与平台接口。内部包含题库解析器 `PaperCorpusParser`、考试状态机 `ExamReducer`、客观题评分器 `ExamGrader`、AI 评分契约解析器 `AiGradeParser`、分项得分合成器 `SectionScorecard` 与 Markdown 报告生成器 `MarkdownReportBuilder`。
- `apps/ak_cet4` 是 Flutter 原生应用（`pubspec.yaml` 版本 `1.0.0+1`，[app_version.dart](apps/ak_cet4/lib/app/app_version.dart) 导出 `v1.0.0`）。应用集成 `material_ui` 界面组件、中英双语字符串表 `AppStrings`、Drift SQLite（Schema v6，5 张表）本地持久化、B 站音频流拉取器 `BiliAudioFetcher`、`media_kit` 音频播放器与原生文件导出适配层。
- `papers/` 保存两级语料：`papers/cet4/` 70 份与 `papers/cet6/` 68 份经严格格式校验的规范 `.txt` 真题文本，索引 `papers/papers_index.json` 共 138 条。同步脚本 `tools/sync_assets.py` 会将其镜像至 `apps/ak_cet4/assets/papers/` 并打入安装包。
- `tools/paper-pipeline/` 提供离线语料构建、清洗与严格校验脚本，并附带 `unittest` 测试套件。
- `.agents/skills/` 包含本地验证技能 `verify-ak-cet4`（含六份功能说明文档与隔离 SQLite 驱动脚本 `verify.ps1`）与 TLA+/TLC 状态机形式化验证技能 `verify-exam-engine`。
- `ak-cet4.html` 为 v1.3.1 单文件纯前端基线版本，保留在仓库根目录供离线浏览器直接使用。

## 题库与功能

应用内置 CET-4 `2016.06` 至 `2026.06` 共 24 个考次 70 份、CET-6 `2015.06` 至 `2026.06` 共 24 个考次 68 份规范 `.txt` 真题。CET-4 语料通过严格模式检验且保持 0 错误，按级别计算的 zip 压缩体积为 `658,920 bytes`（见 [proofread_report.md](papers/proofread_report.md)）；CET-6 语料结构、索引与音频映射已校验，当前 43 份试卷已写入双源校验答案键（28 份完整 + 15 份部分），其余 25 份仍缺少共识答案键且不可客观计分，校验详情见 [papers/cet6/README.md](papers/cet6/README.md) 与 [papers/cet6/completeness.md](papers/cet6/completeness.md)。CET-4 `2014` 至 `2015` 早期旧题型考次尚未纳入当前内置语料，可通过 `ak-cet4.html` 本地导入 PDF 使用。

- **级联选卷与模式启动。** `Papers` 标签页默认折叠全部列表，提供 `YEAR`、`MONTH`、`NO.` 三级联下拉选择（最大宽度 580 dp），选中试卷后展示元数据徽标（`legacy`、`No Listening`/`Standard Audio`、`No Keys`/`No Listening Keys`/`Answer Keys`、警告数）、`Start Strict Mock`、`Pre-fetch Audio` 与可勾选科目和阅读子题型的 `Practice Builder`。
- **全真模考（`StrictMockMode`）。** 按真实考场顺序推进写作（30 分钟）、听力（CET-4 25 分钟 / CET-6 30 分钟）、阅读（40 分钟）与翻译（30 分钟）四节。单节超时自动提交并切入下一节，已提交章节不可回退修改。
- **自由练习（`PracticeMode`）。** 支持自选作答科目与阅读子题型（选词填空 `Cloze`、段落匹配 `Match`、仔细阅读 `Careful`），支持开启或隐藏计时器及即时核对答案。
- **中英双语与设置面板（`SettingsDialog`）。** 试卷库顶栏与考试顶栏均提供设置按钮，支持实时切换 `English` 与 `中文` 界面、深浅色主题、`75%` 至 `200%` 字体缩放、练习计时器与即时答案开关，以及默认听力倍速（`0.8x`、`1.0x`、`1.2x`、`1.5x`）。所有偏好通过 Drift `preferences` 表持久化。
- **断点续考与错题本。** 应用通过 Drift SQLite 持久化作答快照 `active_sessions`、历史成绩 `attempts`、错题本 `mistakes` 与自定义答案键 `user_keys`。意外退出后重新打开试卷库时，顶部横幅提示一键恢复或丢弃未完成场次；`Mistakes` 标签页仅统计未掌握错题并支持切换已掌握状态。
- **客观题自动评分、AI 评分回填与报告导出。** 听力与阅读交卷后立即按 710 分制核算（无听力时按 `461.5` 满分等比例折算），支持成绩页补全用户答案键并实时重算。写作与翻译不再由程序估分：成绩页复制提示词交给 AI 助手，把回复粘贴回来，App 只读取回复末尾 `cet4-ai-grade` 代码块里的 15 分制分数与点评，据此计算 710 总分；未回填时显示“等待 AI 评分”，不会给出任何自动分数。支持导出 `.md` 文件或复制含 AI 复盘提示词的 Markdown 报告。
- **听力音频拉取与本地加载。** 每份含听力的试卷在元数据中直接绑定 `biliPage` 与 `biliBvid`。`BiliAudioFetcher` 采用 `tier1_playinfo`（含 WBI 签名）、`tier2_desktop_html`、`tier3_mobile_html` 三级解析并自动回退 `backupUrl`，配合 `.part` 临时文件与 HTTP Range 断点续传缓存至本地，交由 `media_kit` 播放与倍速控制；也支持通过 `file_selector` 加载本地 `.mp3`、`.m4a`、`.aac`、`.wav`、`.ogg`、`.flac` 文件。

## 响应式断点与主题

应用内置日光纸面（`AkCetTokens.light`，页面底色 `#F4F6F9`）与夜间护眼（`AkCetTokens.dark`，页面底色 `#0F172A`）两套主题，界面、输入框与正文统一采用仓库内置的 `PlusJakartaSans` 字体（中文按 `Microsoft YaHei` / `PingFang SC` / `Noto Sans SC` 回退），并支持 `A-` / `A+` 字号缩放。

| 界面区域 | 宽度断点 | 布局行为 |
|---|---|---|
| 试卷库顶栏 | `>= 780 dp` / `< 780 dp` | 宽屏单行排列标题、标签切换与控制区，窄屏拆分为双行 |
| 试卷库级联栏 | `>= 520 dp` / `< 520 dp` | 宽屏横向并排 `YEAR`、`MONTH`、`NO.` 与清除按钮，窄屏纵向堆叠 |
| 写作与翻译区 | `>= 900 dp` / `< 900 dp` | 宽屏采用左题右写双栏，窄屏切换为上下分栏 |
| 阅读工作区 | `>= 1024 dp` / `768` 至 `1023 dp` / `< 768 dp` | 分别采用 `58:42` 桌面双栏、`52:48` 平板双栏与手机端上下分栏 |
| 选词填空词库 | `>= 460 dp` / `< 460 dp` | 词库面板按宽度自动切换 3 列与 2 列网格 |
| 段落匹配吸顶条 | `<= 900 dp` | 在段落原文区上方固定显示当前选中的题干摘要与前后切题按钮 |
| 考试顶部栏 | `<= 900 dp` | 从单行宽栏切换为双行紧凑栏 |
| 考试底部栏 | `>= 720 dp` / `< 720 dp` | 宽屏展示内联题号条，窄屏保留跳题弹窗按钮与 44 dp 最小触控图标按钮 |

## 键盘快捷键速查表

在考试作答界面（[exam_shortcuts.dart](apps/ak_cet4/lib/ui/keyboard/exam_shortcuts.dart)），键盘快捷键可加速客观题作答与切题操作。

| 按键 | 适用范围 | 触发动作 |
|---|---|---|
| `A` 至 `O`、`Q` | 听力与阅读作答 | 选中对应选项或段落字母；听力和仔细阅读仅 `A` 至 `D` 有效，选词与匹配按当卷选项范围生效 |
| `1` 至 `4` | 听力与阅读作答 | 等同于选中选项 `A` 至 `D` |
| `M` | 听力与阅读作答 | 当前题型存在选项 `M` 时选中 `M`，否则切换当前题星标 |
| `P` | 作答中或暂停遮罩 | 在阅读段落匹配且存在 `P` 段时选中 `P`，其余情况切换暂停遮罩 |
| `Shift+P` | 作答中或暂停遮罩 | 强制切换暂停遮罩，在有 `P` 段的匹配题中也不触发选 `P` |
| `Shift+A` 至 `Shift+D` | 听力与阅读作答 | 切换当前题对应选项 `A` 至 `D` 的排除划线状态 |
| `Shift+1` 至 `Shift+4` | 听力与阅读作答 | 同 `Shift+A` 至 `Shift+D`，切换选项 `A` 至 `D` 的排除状态 |
| `Shift+F` | 听力与阅读作答 | 切换当前题目星标 |
| `Backspace` / `Delete` | 听力与阅读作答 | 清除当前题目已选答案 |
| `ArrowLeft` / `ArrowUp` | 听力与阅读作答 | 跳转至上一题 |
| `ArrowRight` / `ArrowDown` / `Enter` | 听力与阅读作答 | 跳转至下一题（含小键盘 `Enter`） |
| `Ctrl+1` 至 `Ctrl+4` | 任意作答阶段 | 切换至写作（1）、听力（2）、阅读（3）、翻译（4） |
| `Ctrl+Enter` | 任意作答阶段 | 提交当前作答或当前科目 |

当写作输入框、翻译输入框或本地路径输入框等可编辑文本控件处于获焦状态时，单键、Shift 修饰、切题与暂停快捷键均自动屏蔽，避免打字时误触；`Ctrl+1` 至 `Ctrl+4` 与 `Ctrl+Enter` 仍保持可用。

## 本地开发与验证命令

以下命令在仓库根目录或对应子包目录执行。中国大陆网络环境可在运行 Dart 或 Flutter 命令前设置环境变量 `FLUTTER_STORAGE_BASE_URL=https://mirrors.cloud.tencent.com/flutter` 与 `PUB_HOSTED_URL=https://mirrors.tuna.tsinghua.edu.cn/dart-pub`。

### 语料校验与资产同步

```bash
python tools/paper-pipeline/validate_corpus.py --level cet4 --strict --check
python -m unittest discover -s tools/paper-pipeline -p "test_*.py" -v
python tools/sync_assets.py --check
```

`validate_corpus.py` 用 `--level` 选择校验级别：

- `--level auto`（默认）：逐篇读取 `META` 的 `level` 字段，缺省或非 `cet6` 时按 CET-4 校验，因此现有 CET-4 语料的命令行、输出与错误信息完全不变。
- `--level cet4` / `--level cet6`：强制整批按指定级别校验。

CET-6 与 CET-4 的阅读（26–55）、写作、翻译校验相同，差异集中在听力分节与元数据：CET-6 听力为 Section A 1–8（长对话）、Section B 9–15（篇章）、Section C 16–25（讲座），且要求 `META` 声明 `level: cet6`。校验 CET-6 语料：

```bash
python tools/paper-pipeline/validate_corpus.py --papers-dir papers --level cet6 --strict --check
```

若修改了 `papers/` 下的真题文本或索引，可执行不带 `--check` 的 `python tools/sync_assets.py` 将改动同步至 `apps/ak_cet4/assets/papers/`。

### Dart 核心包与 Flutter 应用测试

```bash
cd packages/cet_core
dart analyze
dart test
```

```bash
cd apps/ak_cet4
flutter pub get
flutter analyze
flutter test --timeout 45s
```

当前仓库测试覆盖 `186` 项 `cet_core` 核心单元测试、`101` 项 `ak_cet4` Flutter 测试与 `82` 项 Python 语料管线测试。若需重新生成 README 截图，可在 `apps/ak_cet4` 设置 `AK_CET4_SCREENSHOT_DIR` 后运行 `flutter test --timeout 45s tool/capture_readme_screenshots_test.dart`。

### Windows 端到端隔离验证（`verify.ps1`）

```powershell
$RunId = 'local-verify-1'
$Verify = '.agents/skills/verify-ak-cet4/scripts/verify.ps1'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify launch -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify doctor -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify drive -RunId $RunId
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Verify cleanup -RunId $RunId
```

该脚本验证 `138` 份（`70` 份 CET-4 + `68` 份 CET-6）真实打包试卷的选卷、Strict Mock 开考、写作输入、返回重进恢复以及 Drift SQLite Schema v6 五表落盘快照。

### B 站音频拉取与播放验证

```bash
cd apps/ak_cet4
flutter test tool/verify_bili_playback.dart
```

该测试会在线解析默认测试分 P（可通过环境变量 `BILI_BVID`、`BILI_PAGE`、`LIBMPV_PATH`、`KEEP_AUDIO=1` 覆盖；Windows 无原生构建目录时需通过 `LIBMPV_PATH` 指向 `libmpv-2.dll`），校验下载文件头并验证 `media_kit` 的跳转与倍速播放。

### TLC 状态机形式化验证

`ExamReducer` 状态机的 TLA+ 规格位于 [.agents/skills/verify-exam-engine/model/ExamReducer.tla](.agents/skills/verify-exam-engine/model/ExamReducer.tla) 与 [ExamReducer.cfg](.agents/skills/verify-exam-engine/model/ExamReducer.cfg)。在受限配置下，TLC 已穷举校验 `1,925,128` 个生成状态与 `280,788` 个去重状态（搜索深度 `16`），8 项状态不变量全部通过，完整输出收据保存在 [tlc.out](.agents/skills/verify-exam-engine/receipts/tlc.out)。本地需安装 Java 11 及以上版本与 `tla2tools.jar`。

```bash
java -XX:+UseParallelGC -cp <path-to-tla2tools.jar> tlc2.TLC -config .agents/skills/verify-exam-engine/model/ExamReducer.cfg .agents/skills/verify-exam-engine/model/ExamReducer.tla
cd packages/cet_core
dart test test/engine_test.dart
```

### 架构决策与审查记录

- **[docs/architecture/adr/](docs/architecture/adr/)** 按 ADR 记录了核心与壳层分离、`ExamReducer` 状态机、AI 回填评分、710 分制合成、Drift Schema v6 持久化、语料管线与 B 站音频拉取这些承重决策及其后果。
- **[docs/architecture/defect-backlog.md](docs/architecture/defect-backlog.md)** 是 2026-12-13 全仓正确性审查（三组并行审查加一名独立复核者）的按严重度排序缺陷与回归测试清单。

### 发布与 CI 工作流

- **日常 CI（[.github/workflows/ci.yml](.github/workflows/ci.yml)）。** 在 `main` 分支推送与 PR 时运行语料校验、核心与 Flutter 测试，并构建 Linux、Windows、macOS 与 Android 产物。
- **GitHub Release 发布（[.github/workflows/release.yml](.github/workflows/release.yml)）。** 在推送 `v*` 标签或手动触发时运行完整校验与四端构建，并自动打包上传 `linux-x64.tar.gz`、`windows-x64.zip`、`macos.zip`、`.apk` 与 `.aab` 至 GitHub Release。
- **iOS TestFlight（[.github/workflows/ios-testflight.yml](.github/workflows/ios-testflight.yml)）。** 在推送 `v*` 标签或手动触发时运行于 `macos-latest`，构建 Release IPA 并上传至 TestFlight（Bundle ID 为 `io.github.darkmodest.akCet4`），需在仓库配置下表 GitHub Secrets。

| Secret 名称 | 是否必填 | 说明 |
|---|---|---|
| `IOS_BUILD_CERTIFICATE_BASE64` | 必填 | Base64 编码的 Apple Distribution `.p12` 证书 |
| `IOS_P12_PASSWORD` | 必填 | `.p12` 证书保护密码 |
| `IOS_PROVISIONING_PROFILE_BASE64` | 必填 | Base64 编码的 App Store `.mobileprovision` 描述文件 |
| `KEYCHAIN_PASSWORD` | 必填 | macOS 临时构建钥匙串密码 |
| `IOS_TEAM_ID` | 必填 | Apple Developer 10 位 Team ID |
| `APP_STORE_CONNECT_API_KEY_ID` | 必填 | App Store Connect API Key ID |
| `APP_STORE_CONNECT_API_ISSUER_ID` | 必填 | App Store Connect API Issuer ID |
| `APP_STORE_CONNECT_API_KEY_P8` | 必填 | App Store Connect API `.p8` 私钥 PEM 原文或 Base64 |
| `IOS_PROVISIONING_PROFILE_SPECIFIER` | 可选 | 描述文件名称或 UUID，缺省时从 `.mobileprovision` 的 `Name` 字段提取 |

## 参考基线与许可协议

### 单文件 HTML 版

在线地址为 <https://darkmodest.github.io/ak-cet4/ak-cet4.html>，也可下载 [`ak-cet4.html`](ak-cet4.html) 后用现代浏览器本地打开。该文件已内联 PDF.js、docx、worker 与中文字体 CMap，本地 PDF 解析离线可用，仅使用 B 站在线听力时需要联网。

### 版权与许可协议

代码部分以 [MIT](LICENSE) 协议开源。`papers/` 中的真题试卷内容版权归原出版方所有，仅供个人学习与备考使用，不属于本项目的 MIT 授权范围。
