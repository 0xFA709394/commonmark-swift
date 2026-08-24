//  Derived from XMLKit (https://github.com/Cocoanetics/XMLKit), MIT License.
//  Copyright (c) 2024-2026 Oliver Drobnik. See LICENSES/XMLKit-LICENSE.txt.

import Foundation
#if canImport(CommonMarkHTMLParserC)
import CommonMarkHTMLParserC
#endif

// Pure-Swift OptionSet for libxml2 HTML parser options.
// Replaces the former C header HTMLParserOptions.h (NS_OPTIONS), which
// produced an OptionSet on macOS but just an Int32 on Linux.
public struct HTMLParserOptions: OptionSet, Sendable
{
	public let rawValue: Int32
	public init(rawValue: Int32) { self.rawValue = rawValue }

	public static let recover   = HTMLParserOptions(rawValue: 1 << 0)
	public static let noError   = HTMLParserOptions(rawValue: 1 << 1)
	public static let noWarning = HTMLParserOptions(rawValue: 1 << 2)
	public static let pedantic  = HTMLParserOptions(rawValue: 1 << 3)
	public static let noBlanks  = HTMLParserOptions(rawValue: 1 << 4)
	public static let noNet     = HTMLParserOptions(rawValue: 1 << 5)
	public static let compact   = HTMLParserOptions(rawValue: 1 << 6)
}

public struct HTMLParserError: Error, Sendable, Equatable
{
	public let message: String
}

public class HTMLParser: @unchecked Sendable
{
	private let data: Data
	private let encoding: String.Encoding
	private let options: HTMLParserOptions
	private let runContextLock = NSLock()
	private var activeRunContext: HTMLParserRunContext?
	private var parserError: HTMLParserError?
	var lastParseSucceeded = false

	public init(
		data: Data,
		encoding: String.Encoding,
		options: HTMLParserOptions = [.recover, .noNet, .compact, .noBlanks]
	)
	{
		self.data = data
		self.encoding = encoding
		self.options = options
	}

	public var lineNumber: Int {
		runContextLock.lock()
		let runContext = activeRunContext
		runContextLock.unlock()

		guard let runContext else { return 0 }
		// 取指针 + C getter 必须在同一临界区,否则 parse 线程可并发 free。
		return runContext.withParserContext { Int(htmlparser_line_number($0)) } ?? 0
	}

	public var columnNumber: Int {
		runContextLock.lock()
		let runContext = activeRunContext
		runContextLock.unlock()

		guard let runContext else { return 0 }
		return runContext.withParserContext { Int(htmlparser_column_number($0)) } ?? 0
	}

	public var systemID: String? {
		runContextLock.lock()
		let runContext = activeRunContext
		runContextLock.unlock()

		guard let runContext else { return nil }
		return runContext.withParserContext { context in
			htmlparser_system_id(context).map { String(cString: $0) }
		} ?? nil
	}

	public var publicID: String? {
		runContextLock.lock()
		let runContext = activeRunContext
		runContextLock.unlock()

		guard let runContext else { return nil }
		return runContext.withParserContext { context in
			htmlparser_public_id(context).map { String(cString: $0) }
		} ?? nil
	}

	public var error: Error? {
		parserError
	}

	public func parseEvents() -> AsyncStream<HTMLParserEvent>
	{
		// bufferingPolicy 必须为 .unbounded:SAX 回调由 libxml2 在 parse 线程上同步
		// 触发,C 回调无法挂起等待消费者,有界缓冲的 backpressure 在此推模型下
		// 无法表达;事件量为文档规模的线性函数,可接受。
		AsyncStream(bufferingPolicy: .unbounded) { continuation in
			let task = Task { [weak self] in
				guard let self else {
					continuation.finish()
					return
				}

				let runContext = HTMLParserRunContext { event in
					continuation.yield(event)
				}

				_ = self.parseSynchronously(emittingWith: runContext)
				continuation.finish()
			}

			continuation.onTermination = { [weak self] _ in
				self?.abortParsing()
				task.cancel()
			}
		}
	}

	public func abortParsing()
	{
		runContextLock.lock()
		let activeRunContext = activeRunContext
		runContextLock.unlock()

		activeRunContext?.abort()
	}

	private func makeCallbacks() -> htmlparser_sax_callbacks
	{
		htmlparser_sax_callbacks(
			startDocument: { context in
				guard let context else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.emit(.startDocument)
			},
			endDocument: { context in
				guard let context else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				runContext.emit(.endDocument)
			},
			startElement: { context, name, atts in
				guard let context, let name else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				let elementName = String(cString: name)
				var attributes = [String: String]()
				var i = 0
				while let att = atts?[i] {
					let key = String(cString: att)
					i += 1
					if let valueAtt = atts?[i] {
						let value = String(cString: valueAtt)
						attributes[key] = value
					}
					i += 1
				}
				runContext.emit(.startElement(name: elementName, attributes: attributes))
			},
			endElement: { context, name in
				guard let context, let name else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				let elementName = String(cString: name)
				runContext.emit(.endElement(name: elementName))
			},
			characters: { context, chars, len in
				guard let context else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.accumulateCharacters(chars, length: len)
			},
			comment: { context, chars in
				guard let context, let chars else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				let comment = String(cString: chars)
				runContext.emit(.comment(comment))
			},
			cdataBlock: { context, value, len in
				guard let context, let value else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				let data = Data(bytes: value, count: Int(len))
				runContext.emit(.cdata(data))
			},
			processingInstruction: { context, target, data in
				guard let context, let target else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				let targetString = String(cString: target)
				// libxml2 对 <?target?> 可能传 NULL data:用空串,事件仍须发出。
				let dataString = data.map { String(cString: $0) } ?? ""
				runContext.emit(.processingInstruction(target: targetString, data: dataString))
			},
			error: { context, message in
				guard let context, let message else { return }
				let runContext = Unmanaged<HTMLParserRunContext>.fromOpaque(context).takeUnretainedValue()
				guard !runContext.abortIfCancelled() else { return }

				runContext.flushAccumulatedCharacters()
				runContext.record(error: HTMLParserError(message: String(cString: message)))
			}
		)
	}

	@discardableResult
	func parseSynchronously(emittingWith runContext: HTMLParserRunContext) -> Bool
	{
		parserError = nil
		lastParseSucceeded = false

		guard !Task.isCancelled else {
			runContext.abort()
			return false
		}

		var charEnc = Int32(HTMLPARSER_ENCODING_NONE)
		if encoding == .utf8 {
			charEnc = Int32(HTMLPARSER_ENCODING_UTF8)
		}

		let callbacks = makeCallbacks()
		runContextLock.lock()
		activeRunContext = runContext
		runContextLock.unlock()

		defer {
			// 先锁内摘出指针(此后任何线程都无法再取得),再锁外释放,
			// 与持锁的 abort()/访问器互斥。
			if let context = runContext.detachParserContext() {
				htmlparser_free(context)
			}

			runContextLock.lock()
			if activeRunContext === runContext {
				activeRunContext = nil
			}
			runContextLock.unlock()

			parserError = runContext.parserError
		}

		data.withUnsafeBytes { (ptr: UnsafeRawBufferPointer) in
			runContext.parserContext = htmlparser_create(
				ptr.baseAddress,
				Int32(ptr.count),
				Unmanaged.passUnretained(runContext).toOpaque(),
				callbacks,
				charEnc
			)
		}

		// 指针由本线程独占负责释放;abort 线程只会 xmlStopParser(不再置空/释放),
		// 因此取一次局部指针跨 htmlParseDocument 使用是安全的。
		guard let parserContext = runContext.parserContext else {
			runContext.record(error: HTMLParserError(message: "Failed to create HTML parser context"))
			return false
		}

		let result = htmlparser_parse(parserContext, options.rawValue)
		runContext.flushAccumulatedCharacters()

		if result != 0, runContext.parserError == nil, !runContext.isAborting {
			runContext.record(error: HTMLParserError(message: "HTML parsing failed"))
		}

		let success = result == 0 && !runContext.isAborting && runContext.parserError == nil
		lastParseSucceeded = success
		return success
	}
}

final class HTMLParserRunContext
{
	private let emitEvent: (HTMLParserEvent) -> Void

	/// 串行化对 `_parserContext` / `_isAborting` 的访问。
	/// parse 线程(SAX 回调、parse/free)与 abort 线程(abortParsing)都会触碰它们。
	/// 锁纪律:任何代码路径都不得同时持有本锁与 HTMLParser.runContextLock;
	/// 临界区只做 O(1) 操作(置标志、读写指针、xmlStopParser/纯读 getter),
	/// 绝不调用 emitEvent(可能触发 Swift 回调)。
	private let stateLock = NSLock()
	private var _parserContext: htmlparser_parser_t?
	private var _isAborting = false

	/// 仅 parse 线程访问(parse 回调与收尾路径),无需锁。
	var parserError: HTMLParserError?
	private var accumulateBuffer: String?

	init(emitEvent: @escaping (HTMLParserEvent) -> Void)
	{
		self.emitEvent = emitEvent
	}

	/// 锁内读写裸指针。指针从赋值到 detachParserContext 之间保持有效。
	var parserContext: htmlparser_parser_t? {
		get {
			stateLock.lock()
			defer { stateLock.unlock() }
			return _parserContext
		}
		set {
			stateLock.lock()
			defer { stateLock.unlock() }
			_parserContext = newValue
		}
	}

	var isAborting: Bool {
		stateLock.lock()
		defer { stateLock.unlock() }
		return _isAborting
	}

	/// 在持锁状态下使用裸指针执行 `body`(纯读 C getter),
	/// 保证取指针与调 C 函数在同一临界区,指针不会被 parse 线程并发释放。
	func withParserContext<T>(_ body: (htmlparser_parser_t) -> T) -> T?
	{
		stateLock.lock()
		defer { stateLock.unlock() }
		guard let context = _parserContext else { return nil }
		return body(context)
	}

	/// 收尾路径(仅 parse 线程):锁内摘出指针并置空,此后任何线程都无法再取得它;
	/// 调用方在锁外 htmlparser_free,与持锁的 abort/getter 互斥,无 use-after-free。
	func detachParserContext() -> htmlparser_parser_t?
	{
		stateLock.lock()
		defer { stateLock.unlock() }
		let context = _parserContext
		_parserContext = nil
		return context
	}

	func abort()
	{
		stateLock.lock()
		guard !_isAborting else {
			stateLock.unlock()
			return
		}

		_isAborting = true

		if let context = _parserContext {
			// 临界区保持极短:xmlStopParser 只翻转 libxml2 内部状态位,
			// 不会回调 Swift;持锁调用使其与 parse 线程的 detach/free 互斥。
			htmlparser_stop(context)
		}
		stateLock.unlock()
	}

	func abortIfCancelled() -> Bool
	{
		// 直接 abortParsing() 之后也必须立即停发事件,不能只依赖 Task 取消。
		if isAborting {
			return true
		}

		guard Task.isCancelled else {
			return false
		}

		abort()
		return true
	}

	func emit(_ event: HTMLParserEvent)
	{
		emitEvent(event)
	}

	func flushAccumulatedCharacters()
	{
		if let accumulateBuffer, !accumulateBuffer.isEmpty {
			emit(.characters(accumulateBuffer))
			self.accumulateBuffer = nil
		}
	}

	func accumulateCharacters(_ characters: UnsafePointer<UInt8>?, length: Int32)
	{
		guard let characters, length > 0 else {
			return
		}

		let buffer = UnsafeBufferPointer(start: characters, count: Int(length))
		// 绝不静默丢弃数据:非法 UTF-8 序列解码为 U+FFFD 替换字符。
		// characters 回调可能分多次到达;按回调边界逐段解码,跨边界的残缺
		// 序列在边界处各自产生 U+FFFD,可接受(不做跨回调缓冲的过度设计)。
		let string = String(decoding: buffer, as: UTF8.self)

		if accumulateBuffer == nil {
			accumulateBuffer = string
		} else {
			accumulateBuffer?.append(string)
		}
	}

	func record(error: HTMLParserError)
	{
		guard parserError == nil else {
			return
		}

		parserError = error
		emit(.parseError(error))
	}
}
