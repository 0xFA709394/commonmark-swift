/// 移植自 org.commonmark.internal.Definitions
final class Definitions {

    private var definitionsByType: [ObjectIdentifier: AnyDefinitionMap] = [:]

    func addDefinitions(_ definitionMap: AnyDefinitionMap) {
        let key = ObjectIdentifier(definitionMap.anyType)
        if let existingMap = definitionsByType[key] {
            existingMap.merge(definitionMap)
        } else {
            definitionsByType[key] = definitionMap
        }
    }

    func definition<V>(of type: V.Type, for label: String) -> V? {
        guard let definitionMap = definitionsByType[ObjectIdentifier(type)] else {
            return nil
        }
        return definitionMap.definition(for: label) as? V
    }
}
