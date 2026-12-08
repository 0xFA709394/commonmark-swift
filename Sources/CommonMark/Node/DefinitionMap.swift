/// `DefinitionMap` 的类型擦除视图,对应 Java `DefinitionMap<?>` 的异构使用场景
/// (如 `BlockParser.definitions` 的返回类型)。
public protocol AnyDefinitionMap {
    /// 值的类型(对应 Java `getType()` 返回的 `Class<D>`)
    var anyType: Any.Type { get }

    /// 类型擦除的查找;返回值可安全 downcast 为 `anyType`
    func definition(for label: String) -> Any?

    @available(*, deprecated, renamed: "definition(for:)")
    func getAny(_ label: String) -> Any?

    /// 类型擦除的合并;若 other 类型不匹配则不合并(调用方保证同类型)
    func merge(_ other: AnyDefinitionMap)

    @available(*, deprecated, renamed: "merge(_:)")
    func addAllAny(_ that: AnyDefinitionMap)
}

extension AnyDefinitionMap {
    public func definition(for label: String) -> Any? {
        getAny(label)
    }

    @available(*, deprecated, renamed: "definition(for:)")
    public func getAny(_ label: String) -> Any? {
        definition(for: label)
    }

    public func merge(_ other: AnyDefinitionMap) {
        addAllAny(other)
    }

    @available(*, deprecated, renamed: "merge(_:)")
    public func addAllAny(_ that: AnyDefinitionMap) {
        merge(that)
    }
}

/// A map that can be used to store and look up reference definitions by a label. The labels are
/// case-insensitive and normalized, the same way as for `LinkReferenceDefinition` nodes.
///
/// 移植自 org.commonmark.node.DefinitionMap(LinkedHashMap → 字典 + 顺序数组保持插入序)
public final class DefinitionMap<D>: AnyDefinitionMap {

    public let type: D.Type

    // 保序:definitions 字典 + insertionOrder 顺序数组(对应 Java LinkedHashMap)
    private var definitions: [String: D] = [:]
    private var insertionOrder: [String] = []

    public init(_ type: D.Type) {
        self.type = type
    }

    /// Merge definitions from another map, keeping existing definitions unchanged.
    public func merge(_ other: DefinitionMap<D>) {
        for key in other.insertionOrder {
            // Note that keys are already normalized, so we can add them directly
            if definitions[key] == nil {
                definitions[key] = other.definitions[key]
                insertionOrder.append(key)
            }
        }
    }

    @available(*, deprecated, renamed: "merge(_:)")
    public func addAll(_ that: DefinitionMap<D>) {
        merge(that)
    }

    /// Store a new definition unless one is already in the map. If there is no definition for
    /// that label yet, return nil. Otherwise, return the existing definition.
    ///
    /// The label is normalized by the definition map before storing.
    @discardableResult
    public func insertIfAbsent(_ definition: D, for label: String) -> D? {
        let normalizedLabel = Escaping.normalizeLabelContent(label)

        // spec: When there are multiple matching link reference definitions, the first is used
        if let existing = definitions[normalizedLabel] {
            return existing
        }
        definitions[normalizedLabel] = definition
        insertionOrder.append(normalizedLabel)
        return nil
    }

    @available(*, deprecated, renamed: "insertIfAbsent(_:for:)")
    @discardableResult
    public func putIfAbsent(_ label: String, _ definition: D) -> D? {
        insertIfAbsent(definition, for: label)
    }

    /// Look up a definition by label. The label is normalized before lookup.
    public subscript(label: String) -> D? {
        let normalizedLabel = Escaping.normalizeLabelContent(label)
        return definitions[normalizedLabel]
    }

    @available(*, deprecated, renamed: "subscript(_:)")
    public func get(_ label: String) -> D? {
        self[label]
    }

    /// Keys in insertion order.
    public var keys: [String] {
        insertionOrder
    }

    @available(*, deprecated, renamed: "keys")
    public func keySet() -> [String] {
        keys
    }

    /// Values in insertion order.
    public var orderedValues: [D] {
        insertionOrder.map { definitions[$0]! }
    }

    @available(*, deprecated, renamed: "orderedValues")
    public func values() -> [D] {
        orderedValues
    }

    // MARK: - AnyDefinitionMap

    public var anyType: Any.Type { D.self }

    public func definition(for label: String) -> Any? {
        self[label]
    }

    @available(*, deprecated, renamed: "definition(for:)")
    public func getAny(_ label: String) -> Any? {
        definition(for: label)
    }

    public func merge(_ other: AnyDefinitionMap) {
        guard let other = other as? DefinitionMap<D> else { return }
        merge(other)
    }

    @available(*, deprecated, renamed: "merge(_:)")
    public func addAllAny(_ that: AnyDefinitionMap) {
        merge(that)
    }
}
