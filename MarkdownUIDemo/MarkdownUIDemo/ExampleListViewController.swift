import UIKit

/// 示例列表:点击 cell 进入对应 markdown 渲染详情;最后一行为 OC 调用示例。
final class ExampleListViewController: UITableViewController {

    private let objcRowTitle = "Objective-C 调用示例"
    private let htmlSnippetsRowTitle = "CMKCoreText HTML 示例"
    private let htmlTestScenariosRowTitle = "HTML 测试场景 (\(HTMLTestScenarioCatalog.all.count))"

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "MarkdownView 示例"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if CommandLine.arguments.contains("--validate-html-scenarios"),
            navigationController?.topViewController === self
        {
            navigationController?.pushViewController(
                HTMLTestScenarioListViewController(automaticallyValidates: true), animated: false)
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {        Examples.all.count + 3
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        if indexPath.row < Examples.all.count {
            content.text = Examples.all[indexPath.row].title
        } else {
            switch indexPath.row - Examples.all.count {
            case 0: content.text = htmlSnippetsRowTitle
            case 1: content.text = htmlTestScenariosRowTitle
            default: content.text = objcRowTitle
            }
        }
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.row < Examples.all.count {
            let example = Examples.all[indexPath.row]
            navigationController?.pushViewController(
                ExampleDetailViewController(title: example.title, markdown: example.markdown),
                animated: true)
        } else {
            switch indexPath.row - Examples.all.count {
            case 0:
                navigationController?.pushViewController(HtmlSnippetsViewController(), animated: true)
            case 1:
                navigationController?.pushViewController(HTMLTestScenarioListViewController(), animated: true)
            default:
                navigationController?.pushViewController(ObjcExampleViewController(), animated: true)
            }
        }
    }
}
