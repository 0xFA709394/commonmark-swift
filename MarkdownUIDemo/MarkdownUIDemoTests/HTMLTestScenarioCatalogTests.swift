import XCTest
import UIKit
import CommonMark
@testable import MarkdownUIDemo

final class HTMLTestScenarioCatalogTests: XCTestCase {

    func testCatalogContains400Scenarios() {
        XCTAssertEqual(HTMLTestScenarioCatalog.all.count, 400)
        XCTAssertGreaterThanOrEqual(HTMLTestScenarioCatalog.all.count, 300)
    }

    func testScenarioIDsAreUnique() {
        let ids = HTMLTestScenarioCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testTenCategoriesEachContain40Scenarios() {
        let grouped = Dictionary(grouping: HTMLTestScenarioCatalog.all, by: \.category)
        XCTAssertEqual(grouped.count, 10)
        for (category, scenarios) in grouped {
            XCTAssertEqual(scenarios.count, 40, "分类 \(category) 的场景数不正确")
        }
    }

    func testEveryScenarioRendersExpectedVisibleText() {
        let failures = HTMLTestScenarioValidator.validate()
        XCTAssertTrue(failures.isEmpty, "失败场景:\n\(failures.joined(separator: "\n"))")
    }

    func testScenarioListExposesEveryScenario() {
        let controller = HTMLTestScenarioListViewController()
        controller.loadViewIfNeeded()
        let tableView = controller.tableView!
        let sections = controller.numberOfSections(in: tableView)
        let rowCount = (0..<sections).reduce(0) {
            $0 + controller.tableView(tableView, numberOfRowsInSection: $1)
        }

        XCTAssertEqual(sections, 10)
        XCTAssertEqual(rowCount, HTMLTestScenarioCatalog.all.count)
        for section in 0..<sections {
            let rows = controller.tableView(tableView, numberOfRowsInSection: section)
            for row in 0..<rows {
                let cell = controller.tableView(tableView, cellForRowAt: IndexPath(row: row, section: section))
                XCTAssertNotNil(cell.contentConfiguration)
            }
        }
    }
}
