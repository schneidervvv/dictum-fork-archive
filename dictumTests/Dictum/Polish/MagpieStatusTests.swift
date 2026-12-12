import XCTest
@testable import TypeWhisper

/// 替身只代替本机网络连接，回应内容取自 Magpie 0.1.6284 的真实 `/api/hello` 返回。
private final class HelloEndpointDouble: URLProtocol {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = Data()
    nonisolated(unsafe) static var requestedURL: URL?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.requestedURL = request.url
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor
final class MagpieStatusTests: XCTestCase {
    private var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HelloEndpointDouble.self]
        return URLSession(configuration: configuration)
    }

    func testRunningGatewayAnswersHelloWithItsName() async {
        HelloEndpointDouble.status = 200
        HelloEndpointDouble.body = Data(#"{"name":"magpie","version":"0.1.6284"}"#.utf8)
        let running = await ProviderConfiguration.magpieIsRunning(baseURL: "http://127.0.0.1:3425", session: session)
        XCTAssertTrue(running)
        XCTAssertEqual(HelloEndpointDouble.requestedURL?.absoluteString, "http://127.0.0.1:3425/api/hello")
    }

    func testOtherServiceOnThePortIsNotMagpie() async {
        HelloEndpointDouble.status = 200
        HelloEndpointDouble.body = Data(#"{"status":"ok"}"#.utf8)
        let otherService = await ProviderConfiguration.magpieIsRunning(baseURL: "http://127.0.0.1:3425", session: session)
        XCTAssertFalse(otherService)

        HelloEndpointDouble.status = 404
        HelloEndpointDouble.body = Data("404 page not found".utf8)
        let notFound = await ProviderConfiguration.magpieIsRunning(baseURL: "http://127.0.0.1:3425", session: session)
        XCTAssertFalse(notFound)
    }

    func testClosedPortIsNotRunning() async {
        // 端口 1 在本机没有服务监听，连接被直接拒绝。
        let running = await ProviderConfiguration.magpieIsRunning(baseURL: "http://127.0.0.1:1")
        XCTAssertFalse(running)
    }
}
