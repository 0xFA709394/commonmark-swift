/// `DefinitionMap` 的类型擦除视图,对应 Java `DefinitionMap<?>` 的异构使用场景
/// (如 `BlockParser.getDefinitions()` 的返回类型)。
public protocol AnyDefinitionMap {
    /// 值的类型(对应 Java `getType()` 返回的 `Class<D>`)
    var anyType: Any.Type { get }

    /// 类型擦除的查找;返回值可安全 downcast 为 `anyType`
    func getAny(_ label: String) -> Any?

    /// 类型擦除的合并;若 that 类型不匹配则不合并(调用方保证同类型)
    func addAllAny(_ that: AnyDefinitionMap)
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

    public func addAll(_ that: DefinitionMap<D>) {
        for key in that.insertionOrder {
            // Note that keys are already normalized, so we can add them directly
            if definitions[key] == nil {
                definitions[key] = that.definitions[key]
                insertionOrder.append(key)
            }
        }
    }

    /// Store a new definition unless one is already in the map. If there is no definition for
    /// that label yet, return nil. Otherwise, return the existing definition.
    ///
    /// The label is normalized by the definition map before storing.
    @discardableResult
    public func putIfAbsent(_ label: String, _ definition: D) -> D? {
        let normalizedLabel = Escaping.normalizeLabelContent(label)

        // spec: When there are multiple matching link reference definitions, the first is used
        if let existing = definitions[normalizedLabel] {
            return existing
        }
        definitions[normalizedLabel] = definition
        insertionOrder.append(normalizedLabel)
        return nil
    }

    /// Look up a definition by label. The label is normalized by the definition map before lookup.
    public func get(_ label: String) -> D? {
        let normalizedLabel = Escaping.normalizeLabelContent(label)
        return definitions[normalizedLabel]
    }

    /// 插入序的 key 集合(对应 Java LinkedHashMap.keySet 的迭代序)
    public func keySet() -> [String] {
        insertionOrder
    }

    /// 插入序的 value 集合
    public func values() -> [D] {
        insertionOrder.map { definitions[$0]! }
    }

    // MARK: - AnyDefinitionMap

    public var anyType: Any.Type { D.self }

    public func getAny(_ label: String) -> Any? {
        get(label)
    }

    public func addAllAny(_ that: AnyDefinitionMap) {
        guard let that = that as? DefinitionMap<D> else { return }
        addAll(that)
    }
}
