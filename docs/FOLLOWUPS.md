# dictum — 后续事项（FOLLOWUPS）

## 维护要求

- 本文件只保留尚未修复、确认仍未解决的问题；修复并验证后立即删除对应条目。
- 每个问题只写一条；同一问题再次出现时在原条目的「出处」末尾追加。
- 固定格式：`- **标题**：现象与触发范围（已查明原因或可选做法附后）。影响：高｜中｜低｜开发。位置：`文件:行号`（提交号）。出处：……。证据：……。记录时间：YYYY-MM-DD。`

## 录音启动

- **蓝牙录音有时 5 秒后才就绪并只录到静音**：机主 2026-12-12 的 25 次蓝牙听写中有 4 次在约 4.95 秒时才判定输入就绪，随后整段只有数字静音或启动失败；其中 17:27 那次系统日志里没有出现建立蓝牙通话连接（eSCO）的请求，应用在静音 3 秒后重建音频引擎一次，仍没有声音。原因未查明，这台 Mac mini 没有麦克风，无法复现。影响：中。位置：`dictum/Services/AudioRecordingService.swift:2668`（1907deec）。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --start "2026-12-12 17:27:35" --end "2026-12-12 17:27:50" --predicate 'process == "dictum" OR process == "coreaudiod"'`，日志中的 `Dictation latency: failed=true ... requestToFirstAudioBufferMs=4970.2`。记录时间：2026-12-12。
- **听写结束后耳机通话模式又被打开几秒**：机主的系统日志显示，听写停止、通话连接拆除后约 0.15 秒又建立了一次新的通话连接，并保持 1.5 到 4 秒才拆除（例如 16:50:01.193 建立、16:50:05.043 拆除）。这段时间麦克风处于打开状态，耳机音质也降到通话模式。由谁打开尚未查明。影响：低。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --start "2026-12-12 16:49:55" --end "2026-12-12 16:50:06" --predicate 'process == "coreaudiod" AND eventMessage CONTAINS "TriggerSCOAudio"'`。记录时间：2026-12-12。
- **应用每 100 毫秒查询一次系统权限**：机主正在运行的 dictum 在空闲时每 100 毫秒发出一次 `TCCAccessRequest() IPC`，持续不断。来源未查明。影响：低。出处：PR fast-start（#44）实测。证据：`/usr/bin/log show --last 10s --predicate 'process == "dictum" AND eventMessage CONTAINS "TCCAccessRequest"'`。记录时间：2026-12-12。
