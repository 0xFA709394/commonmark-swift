#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 拦截 URLSession 请求的 mock(不发真实网络请求)。
final class MockURLProtocol: URLProtocol {
    static var requestCount = 0
    static var handler: ((URLRequest) -> Data?)?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.requestCount += 1
        if let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil) {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        if let data = Self.handler?(request) {
            client?.urlProtocol(self, didLoad: data)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class MarkdownImageLoaderTests: XCTestCase {

    private func makePNGData(width: Int = 4, height: Int = 2) -> Data {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func makeLoader() -> URLSessionImageLoader {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSessionImageLoader(session: URLSession(configuration: configuration))
    }

    override func setUp() {
        super.setUp()
        MockURLProtocol.requestCount = 0
        MockURLProtocol.handler = nil
    }

    func testLoadSuccessReturnsImageOnMainThread() {
        MockURLProtocol.handler = { [weak self] _ in self?.makePNGData() }
        let loader = makeLoader()
        let didLoad = expectation(description: "load")
        loader.loadImage(for: URL(string: "https://example.com/a.png")!) { image in
            XCTAssertNotNil(image)
            XCTAssertTrue(Thread.isMainThread)
            didLoad.fulfill()
        }
        waitForExpectations(timeout: 5)
    }

    func testLoadFailureReturnsNil() {
        MockURLProtocol.handler = { _ in nil }
        let loader = makeLoader()
        let didLoad = expectation(description: "load")
        loader.loadImage(for: URL(string: "https://example.com/b.png")!) { image in
            XCTAssertNil(image)
            didLoad.fulfill()
        }
        waitForExpectations(timeout: 5)
    }

    func testSecondLoadHitsCacheWithoutNewRequest() {
        MockURLProtocol.handler = { [weak self] _ in self?.makePNGData() }
        let loader = makeLoader()
        let url = URL(string: "https://example.com/c.png")!
        let first = expectation(description: "first")
        loader.loadImage(for: url) { image in
            XCTAssertNotNil(image)
            first.fulfill()
        }
        waitForExpectations(timeout: 5)
        let second = expectation(description: "second")
        loader.loadImage(for: url) { image in
            XCTAssertNotNil(image)
            second.fulfill()
        }
        waitForExpectations(timeout: 5)
        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }
}
#endif
