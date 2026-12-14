# Settings merge: one settings interface

Owner decision, 2026-12-13. dictum has one settings interface: the dictum main window. The legacy TypeWhisper settings window (`dictum/Views/SettingsView.swift`) and the menu bar item `高级设置…` go away after all their controls move. Each setting appears in one place only.

## Rules

1. **Keep the first screen clean.** The sidebar top group holds only the core pages: 首页, 历史记录, 词典. Everything else is in the settings group.
2. **All AI configuration is in AI 模型.** Providers, provider details, model, effort, polish strength, style, translation languages, workflows.
3. **Do not change how the app runs.** Keep every UserDefaults key, default value, hotkey, voice bar behavior, menu bar behavior and window behavior. A moved control writes the same key as before. A migration must not reset or rewrite a stored value. The only behavior changes allowed are the conflict fixes in the "Conflicts to fix" table.
4. **Do not delete a setting that has no effect**, except speech synthesis (TTS). Keep it, and list it in the "Not effective" table. The owner decides later.
5. **Delete all speech synthesis (TTS).** dictum is a voice-to-text app only.
6. Follow `docs/design/DESIGN.md` for visual style (grouped form, max width 600–620, dictum components in `dictum/Dictum/Components/`). Copy rule in `docs/CODE_STANDARDS.md`: no unnecessary secondary labels.

## Target sidebar

| Group | Page | Contents | Source |
|---|---|---|---|
| (top) | 首页 | Current page plus a 统计 section: 常用应用, 使用的模型, 时段使用情况 | new 首页, legacy 首页 and 统计数据 |
| (top) | 历史记录 | Current page | new |
| (top) | 词典 | Tabs: 词条 / 快捷短语. 词条 adds per-entry enable switch, 正则表达式, 区分大小写, 术语包, 训练词语…, 从其他应用导入, 从修正中学习 settings. 快捷短语 = legacy snippets page | new 词典, legacy 词典, 快捷短语 |
| 设置 | 通用 | 应用 (开机时启动, one 显示方式 control for menu bar and Dock, 界面语言) · 历史与同步 (sync, sync history switch, folder, devices, delete sync data, keep history, keep recordings) | new 通用, legacy 通用, 外观 (app visibility), 历史记录与同步 |
| 设置 | 快捷键 | 听写 (hybrid/toggle/push-to-talk slots), 外接键盘, 翻译, 取消 (取消方式), 按住快捷键, 按住判定时间, 面板, 录音, 最近转录, 复制上次, 粘贴上次, 撤销上次听写, 恢复原文 | new 通用 › 快捷键, legacy 快捷键, 高级 › 取消方式 |
| 设置 | 听写 | 麦克风 (one device control with priority list), 更快启动蓝牙麦克风, 立即开始说话, 测试麦克风, 无声提醒, Whisper 模式 · 声音 (提示音 and per-event sounds) · 其他声音 (暂停媒体播放, 降低系统音量 with level) · 文字输出 (润色结果保留在剪贴板, 面板操作后恢复剪贴板, 按应用自动格式化, 数字转换, 移除末尾句号, 在当前文本框显示实时转录, 口语标点, 短或低音量片段) | new 通用 › 声音, legacy 听写, 高级 |
| 设置 | 语音条 | 语音条 on/off, 说话时显示文字, 实时预览引擎. Legacy indicator options (style, theme, size, visibility, display, position, left/right, screen capture) show only when the voice bar is off | legacy 外观, new 语音识别 › 显示文字 |
| 设置 | 语音识别 | Current page plus per-engine 详细设置 (plugin settings view in a sheet), 停用, 自动卸载模型, 失败重试 (legacy 恢复: engine, model, retry, race, recovery audio retention, recovery list) | new 语音识别, legacy plugin pages (ASR part), 恢复, 高级 |
| 设置 | AI 模型 | Tabs: 服务商 / 润色与风格 / 翻译 / 工作流. 服务商 = current list plus 推理强度 and per-provider 详细设置 and 停用. 润色与风格 = 润色强度 plus current 风格 page. 翻译 = 翻译语言. 工作流 = legacy workflows, plus a notice on 润色与风格 when an enabled workflow can match | new AI 模型, 风格, 通用 › 润色强度 and 翻译语言, legacy 工作流 and plugin pages (LLM part) |
| 设置 | 文件与录音 | Tabs: 文件转录 (with 监视文件夹) / 录音 (with 日历会议) / 说话人 | legacy 文件转录, 录音, 说话人 |
| 设置 | 高级 | 导入/导出设置, 导出诊断信息, 导出/删除全部数据, 清除使用统计, API 服务器 and token, 命令行工具, Raycast, 浏览器扩展, 关于 (version, 打开设置向导, based on TypeWhisper) | legacy 高级, 关于 |

## Conflicts to fix

These are the only allowed behavior changes. Each comes from two controls that edit one behavior.

| # | Conflict | Fix |
|---|---|---|
| C1 | 语音识别 › 说话时显示文字 writes `indicatorTranscriptPreviewEnabled` with `@AppStorage`; `DictationViewModel` reads it once at init (`DictationViewModel.swift:846`), so the change needs a relaunch | Bind the one control to `DictationViewModel.indicatorTranscriptPreviewEnabled` |
| C2 | 麦克风 › 自动 sets `selectedDeviceUID = nil` but keeps `inputDevicePriorityList` (`AudioDeviceService.swift:1954`); recording resolves from the list first | 自动 clears the priority list, as legacy 系统默认 does (`SettingsView.swift:913`) |
| C3 | 在 Dock 中显示 (`dictumShowInDock`) and legacy 应用显示方式 (`showMenuBarIcon`, `dockIconBehaviorWhenMenuBarHidden`) | One 显示方式 control that writes all three keys consistently. Current stored values must resolve to the same visible result as today |
| C4 | 通用 › 取消 always shows esc; behavior follows `cancellationBehavior` | The 取消 row shows and edits `cancellationBehavior` |
| C5 | 同步到 iCloud Drive can show on while `premiumSync.historyEnabled` is off | Show the history sync switch under it; status text reflects both |
| C6 | `pttHotkeys` and second slots fire but the new page does not show them | 快捷键 page shows every slot |
| C7 | 润色结果保留在剪贴板 (`keepPolishedTextOnClipboard`) and 保留剪贴板内容 (`preserveClipboard`) look like one setting | Keep both keys. Put them next to each other with labels that say what each covers |
| C8 | 听写时暂停其他声音 writes both `mediaPauseEnabled` and `audioDuckingEnabled` | Show the two legacy controls (pause media, lower volume with level) in one place; remove the combined switch |

## Not effective (keep, do not delete)

| Where | Setting | Why |
|---|---|---|
| 词典 › entry editor | 增强 Boosting, 阈值 Threshold (`ctcMinSimilarity`) | No shipped plugin reads it (Parakeet only) |
| 词典 | 社区术语包 | `registryURL = nil` (`ServiceContainer.swift:175`) |
| 词典 | Engine Support 启用 button and banner | No plugin conforms to `DictionaryTermsSettingEnabling` |
| OpenAI plugin | LLM 模型 picker | Plugin is not `LLMModelSelectable`; host passes the model |
| Claude plugin | 温度模式, 温度 | Current models drop temperature |
| OpenAI, OpenAI 兼容, Gemini, OpenRouter, Groq plugins | 温度模式, 温度 | Polish and translation send 0.2; only workflows and the HTTP API read it |
| OpenAI 兼容, Claude, Gemini, OpenRouter, Groq plugins | LLM model picker | AI 模型 row `modelId` wins once set |
| OpenAI 兼容 plugin | 添加配置文件 | New profile never joins the polish fallback list |
| Apple Speech plugin | 选择 language model | Replaced when 说话语言 is a specific language |
| 外观 (now 语音条) | Legacy indicator options | Only apply when the voice bar is off or for Recorder |
| 听写 | 保留剪贴板内容 | Only palettes, not dictation |
| 高级 | 跳过 AI 后处理 | Only workflows |
| 通用 | 应用语言 Deutsch / 日本語 | dictum tables have only en and zh-Hans |
| 历史记录与同步 › 模式 | 自动 iCloud 同步 | Unconfirmed; depends on the iCloud bridge |

## Delivery

One GitHub issue per PR. Order: settings pages (快捷键, 听写, 语音条, 高级) → 语音识别 → AI 模型 → 文件与录音 → 词典 → 首页 → delete the legacy window. TTS removal and the AI 模型 drag bug are separate PRs. Until the last PR, the legacy window stays reachable; a control moved to the main window is removed from the legacy window in the same PR.
