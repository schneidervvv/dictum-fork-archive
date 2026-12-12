import Foundation
import TypeWhisperPluginSDK

@MainActor
enum ProviderConfiguration {
    struct Choice: Identifiable {
        let id: String
        let name: String
        var preset: Bool = false
    }
    static var compatiblePlugin: NSObject? {
        PluginManager.shared?.loadedPlugins.first { $0.id == "com.typewhisper.openai-compatible" }?.instance as? NSObject
    }
    static var choices: [Choice] {
        let native = PluginManager.shared.loadedPlugins.compactMap { loaded -> Choice? in
            guard loaded.id != "com.typewhisper.openai-compatible",
                  let provider = loaded.instance as? any LLMProviderPlugin else { return nil }
            return Choice(id: provider.llmProviderId, name: displayName(provider))
        }
        return native + presets.compactMap { value in
            guard let id = value["id"], let name = value["name"] else { return nil }
            return Choice(id: id, name: localizedName(name), preset: true)
        } + [Choice(id: "custom", name: String(localized: "OpenAI Compatible", table: "DictumStyle"), preset: true)]
    }
    static var presets: [[String: String]] {
        let selector = NSSelectorFromString("dictumPresets")
        guard compatiblePlugin?.responds(to: selector) == true else { return [] }
        return compatiblePlugin?.perform(selector)?.takeUnretainedValue() as? [[String: String]] ?? []
    }
    /// 创建这个兼容接口配置的预设 id。只有从预设添加的配置才有，Magpie 的专属行为只看它。
    static func presetID(providerID: String) -> String? {
        // 只传 id 的 configure 调用不写入任何配置，也不触发能力变更通知，仅返回当前配置快照。
        guard providerID.hasPrefix("openai-compatible"),
              let preset = (try? configure(["id": providerID]))?["preset"] as? String, !preset.isEmpty else { return nil }
        return preset
    }
    /// 标志用：先看创建时的预设；自填地址的配置按接口地址认出供应商。
    static func logoPresetID(providerID: String) -> String? {
        if let preset = presetID(providerID: providerID) { return preset }
        guard providerID.hasPrefix("openai-compatible"),
              let baseURL = (try? configure(["id": providerID]))?["url"] as? String else { return nil }
        return presetID(baseURL: baseURL, presets: presets)
    }
    /// 端口参与比较：Magpie 在 127.0.0.1 上，本机其他兼容服务（如 Ollama）不能被认成 Magpie。
    static func presetID(baseURL: String, presets: [[String: String]]) -> String? {
        guard let url = URL(string: baseURL), let host = url.host?.lowercased() else { return nil }
        return presets.first { value in
            guard let presetURL = URL(string: value["url"] ?? "") else { return false }
            return presetURL.host?.lowercased() == host && effectivePort(presetURL) == effectivePort(url)
        }?["id"]
    }
    /// 地址里写明的 443（https）或 80（http）和不写端口是同一个地址。
    private static func effectivePort(_ url: URL) -> Int? {
        url.port ?? ["https": 443, "http": 80][url.scheme?.lowercased() ?? ""]
    }
    /// Magpie 的 `/api/hello` 返回 `{"name":"magpie"}`；连不上或回应的是其他服务时都算没有运行。
    static func magpieIsRunning(baseURL: String, session: URLSession = .shared) async -> Bool {
        guard var components = URLComponents(string: baseURL) else { return false }
        components.path = "/api/hello"
        components.query = nil
        guard let url = components.url,
              let (data, response) = try? await session.data(for: URLRequest(url: url, timeoutInterval: 3)),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let body = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return body["name"] as? String == "magpie"
    }
    /// 润色时这一行实际使用的模型，和润色走同一套解析：行里选的、插件里选中的、插件推荐的、清单第一个。
    static func effectiveModelID(_ item: LLMFallbackPriorityItem, processing: PromptProcessingService) -> String? {
        processing.workflowProviderResolution(providerOverride: item.providerId, cloudModelOverride: item.modelId,
                                              effortOverride: nil).attempts.first?.modelId
    }
    enum ConnectionOutcome: Equatable { case connected(Double), failed(String), magpieNotRunning }
    /// 「测试连接」：结果记入供应商状态，列表和侧栏的状态点随之变化。
    static func testConnection(_ item: LLMFallbackPriorityItem, processing: PromptProcessingService,
                               helloSession: URLSession = .shared) async -> ConnectionOutcome {
        if presetID(providerID: item.providerId) == "magpie" {
            let baseURL = (try? configure(["id": item.providerId]))?["url"] as? String ?? ""
            guard await magpieIsRunning(baseURL: baseURL, session: helloSession) else {
                processing.recordConnectionResult(for: item, succeeded: false)
                return .magpieNotRunning
            }
            // 添加时 Magpie 没有运行、之后才打开：先读完模型清单，否则测试时没有模型可用。
            await refreshModels(item.providerId).value
        }
        let start = Date()
        do {
            _ = try await processing.processWorkflow(prompt: "Return only OK.", text: "Connection test",
                providerOverride: item.providerId, cloudModelOverride: item.modelId, temperatureDirective: .providerDefault)
            processing.recordConnectionResult(for: item, succeeded: true)
            refreshModels(item.providerId)
            return .connected(Date().timeIntervalSince(start))
        } catch {
            processing.recordConnectionResult(for: item, succeeded: false)
            return .failed(connectionErrorKey(error))
        }
    }
    static func displayName(_ provider: any LLMProviderPlugin) -> String {
        switch type(of: provider).pluginId {
        case "com.typewhisper.openai": return "OpenAI"
        case "com.typewhisper.claude": return "Anthropic"
        default: return localizedName(provider.llmProviderDisplayName)
        }
    }
    private static func localizedName(_ name: String) -> String {
        switch name {
        case "通义千问", "智谱", "硅基流动":
            return String(localized: String.LocalizationValue(name), table: "DictumStyle")
        default: return name
        }
    }
    static func configure(_ values: [String: Any]) throws -> [String: Any] {
        let selector = NSSelectorFromString("dictumConfigure:")
        guard let plugin = compatiblePlugin, plugin.responds(to: selector),
              let result = plugin.perform(selector, with: values as NSDictionary)?.takeUnretainedValue() as? [String: Any],
              result["error"] == nil else { throw ConfigurationError.unavailable }
        return result
    }
    static func saveKey(_ key: String, providerID: String) throws {
        if providerID.hasPrefix("openai-compatible") {
            _ = try configure(["id": providerID, "key": key])
            refreshModels(providerID)
        } else {
            guard let provider = PluginManager.shared.llmProvider(for: providerID) else { throw ConfigurationError.unavailable }
            let pluginID = type(of: provider).pluginId
            try KeychainService.save(key: key, service: pluginID + ".api-key")
            PluginManager.shared.setPluginEnabled(pluginID, enabled: true)
            refreshModels(providerID)
        }
    }
    static func removeProfile(_ providerID: String) {
        let selector = NSSelectorFromString("dictumRemoveProfile:")
        if providerID.hasPrefix("openai-compatible:"), compatiblePlugin?.responds(to: selector) == true {
            compatiblePlugin?.perform(selector, with: providerID)
        }
    }
    /// 同一个兼容供应商可以有多个模型行，只有最后一行被移除时才删除配置和密钥。
    static func removeFallback(_ item: LLMFallbackPriorityItem, from processing: PromptProcessingService) {
        processing.removeLLMFallback(item)
        guard !processing.fallbackPriorityList.contains(where: { $0.providerId == item.providerId }) else { return }
        removeProfile(item.providerId)
    }
    /// 返回的任务在兼容接口的模型清单写入后结束；需要用清单的调用方（如测试连接）等它，其他调用方不用等。
    @discardableResult static func refreshModels(_ providerID: String) -> Task<Void, Never> {
        if providerID.hasPrefix("openai-compatible") {
            let selector = NSSelectorFromString("dictumRefreshModels:completion:")
            guard let plugin = compatiblePlugin, plugin.responds(to: selector) else { return Task {} }
            return Task {
                await withCheckedContinuation { continuation in
                    let completion: @convention(block) @Sendable () -> Void = { continuation.resume() }
                    _ = plugin.perform(selector, with: providerID, with: completion)
                }
            }
        }
        // 内置插件（如 OpenRouter）通过各自的选择子刷新模型菜单。
        if let instance = PluginManager.shared?.llmProvider(for: providerID) as? NSObject {
            let selector = NSSelectorFromString("dictumRefreshLLMModels")
            if instance.responds(to: selector) {
                _ = instance.perform(selector)
            }
        }
        return Task {}
    }
    /// 页面上的模型选择同步回插件，插件需要把手输的自定义 id 留在可解析的模型集合里。
    static func selectModel(_ model: String, providerID: String) {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if providerID.hasPrefix("openai-compatible") {
            _ = try? configure(["id": providerID, "model": trimmed])
            return
        }
        guard let instance = PluginManager.shared?.llmProvider(for: providerID) as? NSObject else { return }
        let selector = NSSelectorFromString("dictumSelectLLMModel:")
        if instance.responds(to: selector) {
            _ = instance.perform(selector, with: trimmed)
        }
    }
    static func connectionErrorKey(_ error: Error) -> String {
        if let error = error as? PluginChatError {
            switch error {
            case .invalidApiKey: return "provider.error.401"
            case .rateLimited: return "provider.error.429"
            default: break
            }
        }
        return ["401", "402", "429"].first { error.localizedDescription.contains($0) }
            .map { "provider.error." + $0 } ?? "provider.error.network"
    }
    enum ConfigurationError: Error { case unavailable }
}
