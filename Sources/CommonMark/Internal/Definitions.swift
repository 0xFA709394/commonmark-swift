/// 移植自 org.commonmark.internal.Definitions
final class Definitions {

    private var definitionsByType: [ObjectIdentifier: AnyDefinitionMap] = [:]

    func addDefinitions(_ definitionMap: AnyDefinitionMap) {
        let key = ObjectIdentifier(definitionMap.anyType)
        if let existingMap = definitionsByType[key] {
            existingMap.addAllAny(definitionMap)
        } else {
            definitionsByType[key] = definitionMap
        }
    }

    func getDefinition<V>(_ type: V.Type, _ label: String) -> V? {
        guard let definitionMap = definitionsByType[ObjectIdentifier(type)] else {
            return nil
        }
        return definitionMap.getAny(label) as? V
    }
}
