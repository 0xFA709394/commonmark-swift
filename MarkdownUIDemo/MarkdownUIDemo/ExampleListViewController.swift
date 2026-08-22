import UIKit

/// 示例列表:点击 cell 进入对应 markdown 渲染详情;最后一行为 OC 调用示例。
final class ExampleListViewController: UITableViewController {

    private let objcRowTitle = "Objective-C 调用示例"
    private let htmlSnippetsRowTitle = "CMKCoreText HTML 示例"

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "MarkdownView 示例"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        Examples.all.count + 2
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = cell.defaultContentConfiguration()
        if indexPath.row < Examples.all.count {
            content.text = Examples.all[indexPath.row].title
        } else {
            content.text = indexPath.row == Examples.all.count ? htmlSnippetsRowTitle : objcRowTitle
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
        } else if indexPath.row == Examples.all.count {
            navigationController?.pushViewController(HtmlSnippetsViewController(), animated: true)
        } else {
            navigationController?.pushViewController(ObjcExampleViewController(), animated: true)
        }
    }
}
