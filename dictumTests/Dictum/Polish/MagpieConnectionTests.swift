import XCTest
@testable import TypeWhisper
@_spi(Testing) import TypeWhisperPluginSDK

/// 替身只代替本机网络连接：`/api/hello` 的回应取自 Magpie 0.1.6284，模型清单和对话回应是 OpenAI 兼容接口的真实格式。
private final class MagpieHelloDouble: URLProtocol {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var requestCount = 0

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requestCount += 1
        let body = Self.status == 200 ? #"{"name":"magpie","version":"0.1.6284"}"# : "404 page not found"
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

/// 插件的请求按路径回应，记下每次对话请求用的模型。
private final class GatewayDouble: PluginHTTPClientSession, @unchecked Sendable {
    private let lock = NSLock()
    private var _chatModels: [String] = []
    var chatModels: [String] { lock.withLock { _chatModels } }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let url = try XCTUnwrap(request.url)
        let body: String
        switch url.path {
        case "/v1/models":
            body = #"{"object":"list","data":[{"id":"deepseek/deepseek-flash","object":"model","owned_by":"deepseek"},{"id":"openrouter/qwen3-coder:free","object":"model","owned_by":"openrouter"}]}"#
        case "/v1/chat/completions":
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
            lock.withLock { _chatModels.append(json["model"] as? String ?? "") }
            body = #"{"id":"chatcmpl-1","object":"chat.completion","choices":[{"index":0,"message":{"role":"assistant","content":"OK"},"finish_reason":"stop"}]}"#
        default:
            throw URLError(.unsupportedURL)
        }
        return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
    func finishTasksAndInvalidate() {}
}

@MainActor
final class MagpieConnectionTests: XCTestCase {
    private let pluginId = "com.typewhisper.openai-compatible"
    private var directory: URL!
    private var previousManager: PluginManager!
    private var previousBus: EventBus!
    private var previousOverride: URL?
    private var savedPluginDefaults: [String: Any] = [:]
    private var suite = ""
    private var gateway: GatewayDouble!
    private var processing: PromptProcessingService!

    private var helloSession: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MagpieHelloDouble.self]
        return URLSession(configuration: configuration)
    }

    override func setUp() async throws {
        try await super.setUp()
        directory = try TestSupport.makeTemporaryDirectory()
        previousManager = PluginManager.shared
        previousBus = EventBus.shared
        previousOverride = AppConstants.testAppSupportDirectoryOverride
        // 插件的配置写在标准偏好设置里，密钥写在应用支持文件夹的密钥文件里，两处都在测试后还原。
        savedPluginDefaults = UserDefaults.standard.dictionaryRepresentation().filter { $0.key.hasPrefix("plugin.\(pluginId).") }
        AppConstants.testAppSupportDirectoryOverride = directory
        PluginManager.shared = PluginManager(appSupportDirectory: directory)
        EventBus.shared = EventBus()
        let gateway = GatewayDouble()
        self.gateway = gateway
        PluginHTTPClient.configureForTesting { _ in gateway }
        PluginHTTPClient.configureRetryForTesting(sleeper: { _ in })
        MagpieHelloDouble.status = 200
        MagpieHelloDouble.requestCount = 0
        let bundleURL = try XCTUnwrap(Bundle.main.builtInPlugInsURL).appendingPathComponent("OpenAICompatiblePlugin.bundle")
        try PluginManager.shared.loadPlugin(at: bundleURL)
        suite = "MagpieConnectionTests.\(UUID().uuidString)"
        processing = PromptProcessingService(userDefaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
    }

    override func tearDown() async throws {
        PluginManager.shared.unloadPlugin(pluginId, keepsSavedEngine: true)
        PluginHTTPClient.resetTestingHooks()
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("plugin.\(pluginId).") {
            UserDefaults.standard.removeObject(forKey: key)
        }
        for (key, value) in savedPluginDefaults { UserDefaults.standard.set(value, forKey: key) }
        UserDefaults.standard.removePersistentDomain(forName: suite)
        PluginManager.shared = previousManager
        EventBus.shared = previousBus
        AppConstants.testAppSupportDirectoryOverride = previousOverride
        TestSupport.remove(directory)
        try await super.tearDown()
    }

    private func addMagpie() throws -> LLMFallbackPriorityItem {
        let id = try XCTUnwrap(try ProviderConfiguration.configure(["preset": "magpie"])["id"] as? String)
        processing.addLLMFallback(providerId: id, modelId: nil)
        return try XCTUnwrap(processing.fallbackPriorityList.last)
    }

    /// 添加时 Magpie 没有运行，所以还没有模型；打开 Magpie 后测试连接要先读完模型清单再发请求。
    func testConnectionWaitsForModelListWhenMagpieStartedAfterAdding() async throws {
        let item = try addMagpie()
        XCTAssertTrue(processing.modelsForProvider(item.providerId).isEmpty)

        let outcome = await ProviderConfiguration.testConnection(item, processing: processing, helloSession: helloSession)

        guard case .connected = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(gateway.chatModels, ["deepseek/deepseek-flash"])
        XCTAssertFalse(processing.failedFallbackIDs.contains(item.id))
    }

    /// Magpie 没有运行时测试连接记为失败，列表和侧栏不再显示可用。
    func testConnectionRecordsFailureWhenMagpieIsNotRunning() async throws {
        let item = try addMagpie()
        processing.recordConnectionResult(for: item, succeeded: true)
        MagpieHelloDouble.status = 404

        let outcome = await ProviderConfiguration.testConnection(item, processing: processing, helloSession: helloSession)

        XCTAssertEqual(outcome, .magpieNotRunning)
        XCTAssertTrue(processing.failedFallbackIDs.contains(item.id))
        XCTAssertTrue(gateway.chatModels.isEmpty)
    }

    /// 只有从 Magpie 预设添加的配置才是 Magpie：改了地址仍然是；自定义配置指向同一地址也不是，测试连接不检查 /api/hello。
    func testOnlyProfilesAddedFromTheMagpiePresetAreMagpie() async throws {
        let magpie = try addMagpie()
        _ = try ProviderConfiguration.configure(["id": magpie.providerId, "url": "http://127.0.0.1:4519/v1"])
        XCTAssertEqual(ProviderConfiguration.presetID(providerID: magpie.providerId), "magpie")

        let customID = try XCTUnwrap(try ProviderConfiguration.configure(["preset": "custom", "name": "OpenAI Compatible"])["id"] as? String)
        _ = try ProviderConfiguration.configure(["id": customID, "url": "http://127.0.0.1:3425/v1", "key": "magpie-dictum"])
        XCTAssertNil(ProviderConfiguration.presetID(providerID: customID))
        processing.addLLMFallback(providerId: customID, modelId: "deepseek/deepseek-flash")
        let custom = try XCTUnwrap(processing.fallbackPriorityList.last)
        MagpieHelloDouble.status = 404

        let outcome = await ProviderConfiguration.testConnection(custom, processing: processing, helloSession: helloSession)

        guard case .connected = outcome else { return XCTFail("\(outcome)") }
        XCTAssertEqual(MagpieHelloDouble.requestCount, 0)
        XCTAssertEqual(gateway.chatModels, ["deepseek/deepseek-flash"])
    }

    /// 列表和选择框显示润色实际使用的模型：行里没有选模型时用插件里选中的模型，不是清单第一个。
    func testDisplayedModelIsTheModelPolishUses() async throws {
        let item = try addMagpie()
        await ProviderConfiguration.refreshModels(item.providerId).value
        _ = try ProviderConfiguration.configure(["id": item.providerId, "model": "openrouter/qwen3-coder:free"])

        XCTAssertEqual(processing.modelsForProvider(item.providerId).first?.id, "deepseek/deepseek-flash")
        XCTAssertEqual(ProviderConfiguration.effectiveModelID(item, processing: processing), "openrouter/qwen3-coder:free")
        _ = try await processing.processWorkflow(prompt: "Return only OK.", text: "Connection test", providerOverride: item.providerId,
                                                 cloudModelOverride: item.modelId, temperatureDirective: .providerDefault)
        XCTAssertEqual(gateway.chatModels, ["openrouter/qwen3-coder:free"])
    }
}
