# dictum — 后续事项（FOLLOWUPS）

## 维护要求

- 本文件只保留开发过程中尚未修复、确认仍未解决的问题。
- 每次修复完成并验证通过后，立即将该条目从本文件中删除，不保留修改痕迹。
- 每个问题只写一条。记录新问题前先查本文件：已有同一问题时，在原条目的「出处」末尾追加新出处并补充新证据；没有时才新增条目。
- 条目按所属模块分小节（`## <模块名>`），小节内按「影响」从高到低排列；没有条目的小节直接省略。
- 固定格式：`- **标题**：现象与触发范围（已查明原因或可选做法附后）。影响：高｜中｜低｜开发。位置：`文件:行号`（提交号）。出处：……。证据：……。记录时间：YYYY-MM-DD。`

## AI 模型

- **Magpie 改端口后，旧端口上的其他服务会收到听写内容**：Magpie 改用新端口、另一个服务占用旧端口时，`/api/hello` 能判定 Magpie 没有运行，但实际润色和翻译仍按已保存的地址发送听写原文和提示词；`failedFallbackIDs` 只影响状态显示，不改变实际请求的供应商顺序。可选做法：Magpie 预设的实际请求路径先确认网关身份，失败时改用下一个供应商。影响：中。位置：`dictum/Dictum/Polish/ProviderConfiguration.swift:78`、`dictumPluginSDK/Plugins/OpenAICompatiblePlugin/OpenAICompatiblePlugin.swift:649`（cd332f6a）。出处：PR #52 第 2 轮审查 Act-on 1。证据：无，只有文字描述。记录时间：2026-12-12。
- **自定义端口的 Magpie DeepSeek 模型绕过 PR #50 的关闭思考修复**：PR #50 只在地址为 `127.0.0.1`/`localhost` 且端口为 3425 时把 Magpie 的 `deepseek/` 模型当作 DeepSeek；Magpie 使用其他端口时，请求不发送 `thinking: {type: disabled}`，输出上限仍为 4096，长文本润色会重新出现推理用完输出额度的失败。由 #55（三档思考开关，不再按地址识别 DeepSeek）一并解决。影响：中。位置：`dictumPluginSDK/Plugins/OpenAICompatiblePlugin/OpenAICompatiblePlugin.swift`（请求体构造，6c29d77c）。出处：PR #52 第 2 轮审查 Act-on 2；Issue #55。证据：无，只有文字描述。记录时间：2026-12-12。
- **Magpie 改端口后已添加的 Magpie 行仍连旧端口**：Magpie 行按创建时的预设 id 识别，改端口后仍显示 Magpie 标志、不显示密钥栏；但它的接口地址仍是添加时的端口，打开详情和测试连接会显示「Magpie 没有运行」。用户需要在「自定义接口地址…」里改成新端口，或移除后重新添加。可选做法：插件启用时读到的端口和 Magpie 行地址的端口不同时，更新这一行的地址。影响：低。位置：`dictumPluginSDK/Plugins/OpenAICompatiblePlugin/OpenAICompatiblePlugin.swift`（`reloadMagpiePort`）。出处：Issue #45 实现；PR #52 第 1 轮审查修复后缩小范围。证据：`/tmp/dictum-magpie-r1/02-magpie-not-running.png`（地址指向无人监听的端口时的界面）。记录时间：2026-12-12。
- **打开 Magpie 详情时状态点仍可能为绿色**：Magpie 关闭后重新打开详情，页面显示「Magpie 没有运行」，但只更新了 `magpieRunning`，没有记录失败；点击「测试连接」后状态点才变红。影响：低。位置：`dictum/Dictum/Pages/AIModelsPage.swift:275`（cd332f6a）。出处：PR #52 第 2 轮审查 Consider 1。证据：无，只有文字描述。记录时间：2026-12-12。
- **模型接口返回空列表时保留旧模型清单**：用户在 Magpie 关闭全部模型后，`/v1/models` 成功返回空数组，插件仍保留旧清单。可选做法：区分有效的空清单和请求失败。影响：低。位置：`dictumPluginSDK/Plugins/OpenAICompatiblePlugin/OpenAICompatiblePlugin.swift:721`（cd332f6a）。出处：PR #52 第 2 轮审查 Consider 2。证据：无，只有文字描述。记录时间：2026-12-12。
- **供应商行的键盘 Tab 选中没有实机验证**：开启系统「键盘导航」后，按 Tab 是否停在 AI 模型页的每一行、按空格或回车是否选中，只有代码分析（审查判断很可能可以），本机 `AppleKeyboardUIMode=0`，没有实测。行在 `List` 里，可能只有整个列表是一个 Tab 停留点。可选做法：在开启键盘导航的机器上实测；不行时给 `List` 绑定 `selection`，用方向键切换行。影响：低。位置：`dictum/Dictum/Pages/AIModelsPage.swift:31`（e9604991）。出处：PR #72 第 1 轮修复、第 2 轮审查。证据：`/tmp/dictum-p69-drag/r1-tab-1.png`、`/tmp/dictum-p69-drag/r1-tab-2.png`（键盘导航关闭时的 Tab 顺序）。记录时间：2026-12-13。
- **添加预设时写入密钥失败会留下无主配置**：密钥文件写入失败时，新配置已经保存，但页面没有添加对应行；再次添加得到「Magpie 2」。可选做法：写入失败时撤销新配置。影响：低。位置：`dictumPluginSDK/Plugins/OpenAICompatiblePlugin/OpenAICompatiblePlugin.swift:689`（cd332f6a）。出处：PR #52 第 2 轮审查 Consider 3。证据：无，只有文字描述。记录时间：2026-12-12。
- **供应商行的读屏测试没有检查辅助功能授权，也只测单独的行**：`AIModelsProviderRowTests` 通过系统辅助功能接口查找窗口；测试宿主没有辅助功能授权时会以「供应商行应作为一个带名称和模型的按钮出现」失败，不会像 `DuplicateInsertionRealFieldTests` 那样跳过；它扫描进程的所有窗口，并且把行单独放在窗口里，没有放在 `List` 里，也不覆盖 `keyboardActivatableCard`。可选做法：加 `AXIsProcessTrusted()` 判断后 `XCTSkip`，给测试窗口唯一标题，并把行放进 `List`。影响：开发。位置：`dictumTests/Dictum/AIModels/AIModelsProviderRowTests.swift:17`（e9604991）。出处：PR #72 第 2 轮审查 Non-blocking 1、2。证据：无，只有文字描述。记录时间：2026-12-13。

## 录音启动

- **蓝牙录音有时 5 秒后才就绪并只录到静音**：机主 2026-12-12 的 25 次蓝牙听写中有 4 次在约 4.95 秒时才判定输入就绪，随后整段只有数字静音或启动失败；其中 17:27 那次系统日志里没有出现建立蓝牙通话连接（eSCO）的请求，应用在静音 3 秒后重建音频引擎一次，仍没有声音。原因未查明，这台 Mac mini 没有麦克风，无法复现。影响：中。位置：`dictum/Services/AudioRecordingService.swift:2668`（1907deec）。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --start "2026-12-12 17:27:35" --end "2026-12-12 17:27:50" --predicate 'process == "dictum" OR process == "coreaudiod"'`，日志中的 `Dictation latency: failed=true ... requestToFirstAudioBufferMs=4970.2`。记录时间：2026-12-12。
- **听写结束后耳机通话模式又被打开几秒**：机主的系统日志显示，听写停止、通话连接拆除后约 0.15 秒又建立了一次新的通话连接，并保持 1.5 到 4 秒才拆除（例如 16:50:01.193 建立、16:50:05.043 拆除）。这段时间麦克风处于打开状态，耳机音质也降到通话模式。由谁打开尚未查明。影响：低。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --start "2026-12-12 16:49:55" --end "2026-12-12 16:50:06" --predicate 'process == "coreaudiod" AND eventMessage CONTAINS "TriggerSCOAudio"'`。记录时间：2026-12-12。
- **应用每 100 毫秒查询一次系统权限**：机主正在运行的 dictum 在空闲时每 100 毫秒发出一次 `TCCAccessRequest() IPC`，持续不断。来源未查明。影响：低。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --last 10s --predicate 'process == "dictum" AND eventMessage CONTAINS "TCCAccessRequest"'`。记录时间：2026-12-12。
- **同时开启「降低系统音量」时蓝牙快速启动不能持续生效**：听写页「其他声音」的「降低系统音量」开关启用 `audioDuckingEnabled`，听写结束执行 `.release`，关闭蓝牙输入且不重新预热，下一次听写仍要等蓝牙连接。可选做法：在「更快启动蓝牙麦克风」的说明里写明这个例外，或在恢复系统声音后重新预热。影响：低。位置：`dictum/Dictum/Pages/Dictation/DictationPage.swift:28`、`dictum/ViewModels/DictationViewModel.swift:2450`、`dictum/Services/AudioRecordingService.swift:2433`（0d3de1b4）。出处：PR #56 第 2 轮审查 Consider 2；Issue #62 把原来的合并开关拆成「暂停媒体播放」和「降低系统音量」。证据：无，只有文字描述。记录时间：2026-12-12。
- **共享激活时第二个请求可能误判默认输入没有切换**：AirPods 重新连接期间第一次读取默认设备返回 `nil`、随后设置成功时，第一次激活返回 `.switchedDefault`，加入同一次激活的第二个请求因 `previousDeviceID == nil` 返回 `.defaultUnchanged`，可能跳过尚未结束的稳定等待。可选做法：在 `Activation` 中保存首次激活结果。影响：低。位置：`dictum/Services/AudioDeviceService.swift:3749`（0d3de1b4）。出处：PR #56 第 2 轮审查 Consider 3。证据：无，只有文字描述。记录时间：2026-12-12。
- **测试宿主拦截默认输入写入时不会让测试失败**：`CoreAudioInputDeviceDefaultController.setDefaultInputDeviceID` 在测试宿主中只写警告日志并返回 `false`。仍有测试经默认初始化器使用真实控制器（`AudioRecordingService()`、`AudioRecorderService()`、`ServiceContainer.shared`）；以后有测试经这些路径选择蓝牙设备时，录音启动会因路由错误失败，期待错误的测试仍会通过，作者看不出走了被拦截的路径。目前完整验证日志只有回归测试本身产生的一条 `Test host blocked`。可选做法：验证脚本发现回归测试以外的 `Test host blocked` 日志时判定失败。影响：开发。位置：`dictum/Services/AudioDeviceService.swift:3681`（f673f02d）。出处：PR #59 第 1 轮审查 Consider 1。证据：无，只有文字描述。记录时间：2026-12-13。
- **共享的无输入设备测试夹具放在超大测试文件里**：`TestSupport.makeAudioDeviceServiceWithoutInputs()` 定义在约 23000 行的 `dictumIntegrationTests.swift` 中，并依赖该文件的私有替身，另有 4 个文件调用它；在 `dictumTests/Support/TestSupport.swift` 找不到它的人可能直接构造 `AudioDeviceService`，重新走到真实激活控制器。可选做法：把夹具和两个替身移到 `dictumTests/Support/`。影响：开发。位置：`dictumTests/dictumIntegrationTests.swift:50`（f673f02d）。出处：PR #59 第 1 轮审查 Consider 2。证据：无，只有文字描述。记录时间：2026-12-13。

## 快捷键

- **两项按住判定测试只有约 100 ms 的调度余量**：`testSixTenthsSettingHalfSecondReleaseKeepsRecording` 与 `testChangedSettingAppliesToTheNextPress` 在 0.6 秒判定时间下真实等待 500 ms 后断言仍是轻按；并行测试导致主线程唤醒延迟超过 100 ms 时会误判为按住而失败。可选做法：注入时钟，或加大等待与判定时间的差距。影响：开发。位置：`dictumTests/Dictum/VoiceBar/HybridHotkeyTimingTests.swift:109`、`:140`（b9628e2b）。出处：PR #53 第 2 轮审查 Consider 1。证据：无，只有文字描述。记录时间：2026-12-12。

## 说话人

- **说话人接口的真实连接测试偶尔等不到本地服务启动**：`SpeakerProfileAPITests/testRealHTTPConnectionCanNameEnrollAndRetry` 在完整验证中等待「Loopback API listening」超过 5 秒而失败，单独重跑这一类 22 个测试全部通过。完整验证负载高时本地服务启动慢，5 秒等待不够。可选做法：加长等待，或等服务回报端口后再发请求。影响：开发。位置：`dictumTests/VoiceProfileTests.swift:809`（cc15f56a）。出处：Issue #70（删除语音合成）的完整验证。证据：`/tmp/dictum-p70-tts/verify-all.log`（3428 个测试中 1 个失败）、`/tmp/dictum-p70-tts/speaker-rerun.out`（22 个全部通过）。记录时间：2026-12-13。

## 语音条

- **语音条开着时，粘贴上次、撤销、工作流面板等操作的提示不显示**：PR #73 让语音条开着时旧指示器在任何状态下都不出现。「粘贴上次转录」「最近转录」「撤销上次听写」「恢复原文」、独立的工作流面板操作和自动学习纠正，调用 `showNotchFeedback(..., isError: false)` 时没有录音（`recordingStartTime == nil`），语音条按 `.idle` 处理，旧指示器又被隐藏，所以这些确认提示和自动学习后的「撤销」按钮都看不到；听写本身的提示和所有错误提示照常显示。可选做法：语音条增加非错误提示状态，显示 `actionFeedbackMessage` 和操作按钮。影响：中。位置：`dictum/Views/NotchIndicatorPanel.swift:269`、`dictum/Dictum/VoiceBar/VoiceBarState.swift:138`（52a36d9a）。出处：PR #73 第 2 轮审查 Non-blocking 1；Issue #74。证据：无，只有文字描述。记录时间：2026-12-13。
- **设置页打开语音条时，旧指示器可能不会立即隐藏**：旧指示器面板不直接监听 `dictumVoiceBarEnabled`。语音条关着、可见性为「一直显示」时再打开语音条，旧指示器靠 `IndicatorPreviewSession.stop()` 改变 `isActive` 才隐藏；预览已经结束时（例如先关了旧设置窗口，或通过导入备份修改了开关），旧指示器会留在屏幕上，直到听写状态变化。可选做法：开关语音条时通知 `IndicatorCoordinator` 重新判断。影响：低。位置：`dictum/Dictum/Pages/VoiceBar/VoiceBarPage.swift:48`、`dictum/Services/IndicatorPreviewSession.swift:66`（52a36d9a）。出处：PR #73 第 2 轮审查 Non-blocking 2；Issue #74。证据：无，只有文字描述。记录时间：2026-12-13。
- **重试后原位替换时语音条短暂显示旧文字的字数**：润色或翻译失败后点「重试」，文字在原位置被替换时，语音条显示 `.inserted`，字数取自 `recentTranscriptionStore` 中重试前的原文（例如 20 字中文重试成 8 个英文词，仍显示「已插入 · 20 字」），约 1.2 秒后消失。`retryPolish()` 没有更新最近转写记录。`FeedbackBannerTimingTests.testRetryOutcomeReplacesThePolishFailureOnTheVoiceBar` 只覆盖未替换（`.copied`）的分支。影响：低。位置：`dictum/ViewModels/DictationViewModel.swift:4986`、`dictum/Dictum/VoiceBar/VoiceBarPanel.swift:158`（8b22ecbc）。出处：PR #57 第 2 轮审查 Consider 1。证据：无，只有文字描述。记录时间：2026-12-12。

## 设置

- **旧设置窗口留下两个空源文件**：外观页和快捷键页的代码全部搬到主窗口后，`dictum/Views/AppearanceSettingsView.swift` 和 `dictum/Views/HotkeySettingsView.swift` 是空文件；它们登记在 `dictum.xcodeproj/project.pbxproj` 的 `dictum/Views` 组里，删除文件要同时修改工程文件，本批次的规定不允许修改工程文件。可选做法：在删除旧设置窗口的最后一个 PR 里一并删除这两个文件和工程文件里的引用。影响：开发。位置：`dictum.xcodeproj/project.pbxproj`（ef6884e1）。出处：Issue #62 实现。证据：`wc -c dictum/Views/AppearanceSettingsView.swift dictum/Views/HotkeySettingsView.swift` 输出 0。记录时间：2026-12-13。

## 剪贴板

- **导入设置备份后「润色结果保留在剪贴板」要重启才生效**：应用运行时导入含 `keepPolishedTextOnClipboard` 的备份（高级设置或 `/v1/settings-backup/import`）只写入偏好，`DictationViewModel` 和通用页开关仍用旧值，直到重启。`preserveClipboard`、声音反馈等旧设置有同样的行为。可选做法：为该键接上偏好变化回调。影响：低。位置：`dictum/Services/SettingsBackupExporter.swift:1034`（7c93acde）。出处：PR #51 第 2 轮审查 Consider 2。证据：无，只有文字描述。记录时间：2026-12-12。
- **高级设置里的「Preserve clipboard content」说明仍写成控制听写**：旧版高级设置的说明是「听写后恢复剪贴板」，现在这个开关只影响提示词面板、工作流快捷键和最近转写面板，听写由通用页的「润色结果保留在剪贴板」控制。影响：低。位置：`dictum/Views/SettingsView.swift:1293`（7c93acde）。出处：PR #51 第 2 轮审查 Consider 3。证据：无，只有文字描述。记录时间：2026-12-12。
- **8 项听写集成测试与 350 ms 剪贴板恢复存在竞争**：这些测试仍设 `preserveClipboard = false` 并在听写后读取测试剪贴板，但听写现在按 `keepPolishedTextOnClipboard`（默认关）在 350 ms 后恢复剪贴板；轮询超过 350 ms 时会读到空值而失败。可选做法：在这些测试里打开并在结束时恢复 `keepPolishedTextOnClipboard`，或在粘贴回调里记录文字。影响：开发。位置：`dictumTests/dictumIntegrationTests.swift:9837`、`:10348`、`:10521`、`:10615`、`:10695`、`:11222`、`:11403`、`:11732`（7c93acde）。出处：PR #51 第 2 轮审查 Consider 1。证据：无，只有文字描述。记录时间：2026-12-12。
