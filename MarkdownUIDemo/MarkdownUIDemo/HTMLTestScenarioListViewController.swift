import UIKit
import CommonMark

final class HTMLTestScenarioListViewController: UITableViewController, UISearchResultsUpdating {
    private let automaticallyValidates: Bool
    private var didAutomaticallyValidate = false
    private var filteredScenarios = HTMLTestScenarioCatalog.all
    private let searchController = UISearchController(searchResultsController: nil)

    init(automaticallyValidates: Bool = false) {
        self.automaticallyValidates = automaticallyValidates
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HTML 场景 (\(HTMLTestScenarioCatalog.all.count))"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "scenario")
        tableView.accessibilityIdentifier = "htmlScenarioList"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "自检", style: .plain, target: self, action: #selector(runValidation))
        navigationItem.rightBarButtonItem?.accessibilityIdentifier = "htmlScenarioSelfTest"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchResultsUpdater = self
        searchController.searchBar.placeholder = "搜索 ID、标签、分类或 HTML"
        definesPresentationContext = true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if automaticallyValidates && !didAutomaticallyValidate {
            didAutomaticallyValidate = true
            runValidation()
        }
    }

    func updateSearchResults(for searchController: UISearchController) {
        let query = searchController.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        filteredScenarios = query.isEmpty ? HTMLTestScenarioCatalog.all : HTMLTestScenarioCatalog.all.filter {
            $0.id.localizedCaseInsensitiveContains(query)
                || $0.title.localizedCaseInsensitiveContains(query)
                || $0.category.localizedCaseInsensitiveContains(query)
                || $0.html.localizedCaseInsensitiveContains(query)
        }
        title = query.isEmpty
            ? "HTML 场景 (\(HTMLTestScenarioCatalog.all.count))"
            : "HTML 场景 (\(filteredScenarios.count)/\(HTMLTestScenarioCatalog.all.count))"
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        categories.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let category = categories[section]
        return "\(category) (\(filteredScenarios.filter { $0.category == category }.count))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredScenarios.filter { $0.category == categories[section] }.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "scenario", for: indexPath)
        let scenario = scenario(at: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = "\(scenario.id) · \(scenario.title)"
        content.secondaryText = scenario.html
        content.secondaryTextProperties.numberOfLines = 2
        content.secondaryTextProperties.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        cell.accessibilityIdentifier = "htmlScenario.\(scenario.id)"
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(
            HTMLTestScenarioDetailViewController(scenario: scenario(at: indexPath)), animated: true)
    }

    private var categories: [String] {
        var seen: Set<String> = []
        return filteredScenarios.compactMap { seen.insert($0.category).inserted ? $0.category : nil }
    }

    private func scenario(at indexPath: IndexPath) -> HTMLTestScenario {
        filteredScenarios.filter { $0.category == categories[indexPath.section] }[indexPath.row]
    }

    @objc private func runValidation() {
        let failures = HTMLTestScenarioValidator.validate()
        let total = HTMLTestScenarioCatalog.all.count
        print("HTML_SCENARIO_VALIDATION total=\(total) passed=\(total - failures.count) failed=\(failures.count)")
        for failure in failures {
            print("HTML_SCENARIO_FAILURE \(failure)")
        }
        if automaticallyValidates {
            exit(failures.isEmpty ? 0 : 1)
        }
        let alert = UIAlertController(
            title: failures.isEmpty ? "全部通过" : "发现 \(failures.count) 个问题",
            message: failures.isEmpty
                ? "\(total) 个 HTML 场景均渲染出预期内容。"
                : failures.prefix(8).joined(separator: "\n"),
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
    }
}

final class HTMLTestScenarioDetailViewController: UIViewController {
    private let scenario: HTMLTestScenario
    private let sourceView = UITextView()
    private let expectedLabel = UILabel()
    private let renderedView = MarkdownView(frame: .zero, textContainer: nil)

    init(scenario: HTMLTestScenario) {
        self.scenario = scenario
        super.init(nibName: nil, bundle: nil)
        title = scenario.id
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        sourceView.isEditable = false
        sourceView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        sourceView.text = scenario.html
        sourceView.backgroundColor = .secondarySystemBackground
        sourceView.layer.cornerRadius = 8
        sourceView.accessibilityIdentifier = "htmlScenarioSource"
        expectedLabel.font = .preferredFont(forTextStyle: .footnote)
        expectedLabel.textColor = .secondaryLabel
        expectedLabel.numberOfLines = 0
        expectedLabel.text = "\(scenario.category) · \(scenario.title)\n应包含: \(scenario.expectedText.joined(separator: "、"))"
        renderedView.html = scenario.html
        renderedView.accessibilityIdentifier = "htmlScenarioRendering"

        for item in [sourceView, expectedLabel, renderedView] {
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }
        NSLayoutConstraint.activate([
            sourceView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            sourceView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            sourceView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            sourceView.heightAnchor.constraint(equalTo: view.safeAreaLayoutGuide.heightAnchor, multiplier: 0.3),
            expectedLabel.topAnchor.constraint(equalTo: sourceView.bottomAnchor, constant: 12),
            expectedLabel.leadingAnchor.constraint(equalTo: sourceView.leadingAnchor),
            expectedLabel.trailingAnchor.constraint(equalTo: sourceView.trailingAnchor),
            renderedView.topAnchor.constraint(equalTo: expectedLabel.bottomAnchor, constant: 8),
            renderedView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            renderedView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            renderedView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }
}
