/// 有序字符串映射,对应 Java 的 `LinkedHashMap<String, String>`(键保首次插入序)。
/// HTML 属性顺序影响输出字节,因此不能用 Swift 字典。
/// 值为可空字符串(Java 版 HtmlWriter 对 null value 只输出键名)。
/// 引用语义(class),与 Java Map 的可变共享行为一致。
public final class OrderedMap {

    public private(set) var entries: [(key: String, value: String?)] = []
    private var indexByKey: [String: Int] = [:]

    public init() {}

    public var isEmpty: Bool {
        entries.isEmpty
    }

    /// Java `Map.get`:键不存在或值为 null 时都返回 nil
    public func get(_ key: String) -> String? {
        guard let index = indexByKey[key] else { return nil }
        return entries[index].value
    }

    /// Java `Map.put`:替换值保持原位置;新键追加到末尾
    public func put(_ key: String, _ value: String?) {
        if let index = indexByKey[key] {
            entries[index].value = value
        } else {
            indexByKey[key] = entries.count
            entries.append((key, value))
        }
    }

    public func remove(_ key: String) {
        guard let index = indexByKey.removeValue(forKey: key) else { return }
        entries.remove(at: index)
        indexByKey = [:]
        for (i, entry) in entries.enumerated() {
            indexByKey[entry.key] = i
        }
    }

    public func copy() -> OrderedMap {
        let copy = OrderedMap()
        for entry in entries {
            copy.put(entry.key, entry.value)
        }
        return copy
    }
}
