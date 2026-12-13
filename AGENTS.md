# dictum — AGENTS.md

> Universal communication, verification, safety, and formatting rules live in `~/.agents/AGENTS.md`.
> Standard doc formats: `~/.agents/docs/coding-project-agents-template.md`, `~/.agents/docs/memory-template.md`, `~/.agents/docs/followups-template.md`.

## Project Overview
- **What this repo is**: `dictum`（全小写）is a native macOS voice dictation & transcription app forked from TypeWhisper and maintained as an independent repository.
- **Primary repo**: `schneidervvv/dictum` (`/Users/schneider/Documents/dictum`).

## Engineering & Collaboration Rules
- **Code language**: Write code comments, commit messages, and PR descriptions in plain Chinese; keep code identifiers in English.
- **Clarify & test before guessing**: Ask first when a requirement has material ambiguity; verify technical questions directly with code, prototypes, or tests.
- **Distinguish history from current checks**: Separate past records from verification run in the current session; never report an unrun check as passed.
- **Automate over prose**: Encode recurring checkable rules in linters, scripts, hooks, or tests.
- **Model selection**: Follow `~/.config/t3-pstack/models.md` for subagent model and reasoning choices.
- **Routing map discipline**: Read every entry marked **Default read** before starting work. Register newly added docs in the Routing Map with a one-line summary and read trigger. Keep `AGENTS.md` under 200 lines.
- **GitHub Issues note**: Enable repository Issues in GitHub settings before filing the first issue.
- **Core docs discipline**:
  - `docs/MEMORY.md` stores **durable core decisions only** (no feature changelogs, PR lists, or todo tables).
  - `docs/FOLLOWUPS.md` stores **confirmed unresolved issues deferred during development only**; delete an entry immediately once fixed and verified.

## Routing Map
- [MEMORY](docs/MEMORY.md)：项目的长期核心决策。**Default read.**
- [LESSONS](docs/LESSONS.md)：Agent 犯过的错误、证据和修复方法。**Default read.**
- [CODE STANDARDS](docs/CODE_STANDARDS.md)：项目的代码编写标准。**Default read.**
- [FOLLOWUPS](docs/FOLLOWUPS.md)：开发中确认、暂缓处理的未解决问题。修改相关模块或处理审查遗留问题前阅读。
- [ROADMAP](docs/ROADMAP.md)：V0.1.0 的完成标准、阶段划分、每阶段的开发与审查流程和关键决策。开始任何开发阶段前阅读。
- [TYPELESS RESEARCH](docs/TYPELESS_RESEARCH.md)：Typeless 的功能、教程、定价和 UX 细节调研，附来源。规划功能范围或设计交互时阅读。
- [DATA FORMATS](docs/research/DATA_FORMATS.md)：词典与历史导入导出格式的官方来源和兼容范围。修改导入、导出或同步文件格式时阅读。
- [DESIGN](docs/design/DESIGN.md)：V0.1.0 的界面设计规范（颜色、字体、动效、每个页面和语音条每个状态的布局、文案与数据来源），HTML 原型在 `docs/design/prototypes`。实现或审查任何界面前阅读。
- [SETTINGS MERGE](docs/design/SETTINGS_MERGE.md)：把旧设置窗口并入主窗口的方案：目标侧栏、每页内容、要修的冲突（C1–C8）、不生效的设置和交付顺序。修改任何设置页、旧设置窗口或设置导航前阅读。
- [RELEASE](docs/RELEASE.md)：用 `scripts/dictum-release.sh` 打出签名的 dictum.app 和 dmg 的前提条件、版本号修改、检查项、安装与回退。修改版本号、打包或修改发布脚本前阅读。
- [UPSTREAM AGENTS](docs/UPSTREAM_AGENTS.md)：TypeWhisper 上游仓库的 PR 说明和截图要求。准备 PR 时阅读。
- [KNOWN TEST FAILURES](scripts/known-test-failures.txt)：已确认的测试失败及原因。运行验证或处理新增失败前阅读；只有清单内的失败允许验证命令返回成功。
