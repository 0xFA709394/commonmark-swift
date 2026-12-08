import XCTest
@testable import CommonMark

final class DefinitionMapTests: XCTestCase {

    private struct Definition: Equatable {
        let value: String
    }

    func testSubscriptNormalizesLabels() {
        let map = DefinitionMap<Definition>(Definition.self)
        let definition = Definition(value: "first")

        XCTAssertNil(map.insertIfAbsent(definition, for: " First "))
        XCTAssertEqual(map["first"], definition)
        XCTAssertEqual(map[" FIRST "], definition)
        XCTAssertNil(map["missing"])
    }

    func testInsertIfAbsentKeepsFirstDefinition() {
        let map = DefinitionMap<Definition>(Definition.self)
        let first = Definition(value: "first")
        let duplicate = Definition(value: "duplicate")

        XCTAssertNil(map.insertIfAbsent(first, for: "label"))
        XCTAssertEqual(map.insertIfAbsent(duplicate, for: "LABEL"), first)
        XCTAssertEqual(map["label"], first)
    }

    func testKeysAndOrderedValuesPreserveInsertionOrder() {
        let map = DefinitionMap<Definition>(Definition.self)
        map.insertIfAbsent(Definition(value: "one"), for: "first")
        map.insertIfAbsent(Definition(value: "two"), for: "second")

        XCTAssertEqual(map.keys, ["FIRST", "SECOND"])
        XCTAssertEqual(map.orderedValues, [Definition(value: "one"), Definition(value: "two")])
    }

    func testMergeKeepsExistingDefinitionsAndAppendsNewOnes() {
        let map = DefinitionMap<Definition>(Definition.self)
        map.insertIfAbsent(Definition(value: "original"), for: "first")
        map.insertIfAbsent(Definition(value: "second"), for: "second")

        let other = DefinitionMap<Definition>(Definition.self)
        other.insertIfAbsent(Definition(value: "replacement"), for: "FIRST")
        other.insertIfAbsent(Definition(value: "third"), for: "third")
        map.merge(other)

        XCTAssertEqual(map.keys, ["FIRST", "SECOND", "THIRD"])
        XCTAssertEqual(map["first"], Definition(value: "original"))
        XCTAssertEqual(
            map.orderedValues,
            [Definition(value: "original"), Definition(value: "second"), Definition(value: "third")])
    }

    func testTypeErasedDefinitionLookupAndMerge() {
        let map = DefinitionMap<Definition>(Definition.self)
        map.insertIfAbsent(Definition(value: "first"), for: "first")
        let other = DefinitionMap<Definition>(Definition.self)
        other.insertIfAbsent(Definition(value: "second"), for: "second")

        let erased: any AnyDefinitionMap = map
        erased.merge(other)

        XCTAssertEqual(erased.definition(for: "FIRST") as? Definition, Definition(value: "first"))
        XCTAssertEqual(erased.definition(for: "second") as? Definition, Definition(value: "second"))
        XCTAssertEqual(map.keys, ["FIRST", "SECOND"])
    }
}
