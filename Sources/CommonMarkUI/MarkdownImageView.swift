#if canImport(UIKit)
import UIKit

/// 内置图片视图:占位 → 加载 → 成功显示 / 失败重试。
/// 高度规则:{width=/height=} 属性 > 宽高比自适应 > 占位高度,受 style.maxImageHeight 封顶。
@objc public final class MarkdownImageView: UIView {

    private enum State {
        case placeholder
        case loading
        case loaded(UIImage)
        case failed
    }

    private let model: MarkdownImageModel
    private let style: MarkdownStyle
    private let loader: any MarkdownImageLoader
    private var state: State = .placeholder

    private let imageView = UIImageView()
    private let placeholderIconView = UIImageView(image: UIImage(systemName: "photo"))
    private let failureLabel = UILabel()

    /// 加载成功后的点击回调。
    public var onTap: (() -> Void)?
    /// 高度变化回调(EmbeddedViewSizing)。
    public var onSizeChange: (() -> Void)?

    @objc public init(model: MarkdownImageModel, style: MarkdownStyle, loader: any MarkdownImageLoader) {
        self.model = model
        self.style = style
        self.loader = loader
        super.init(frame: .zero)
        commonInit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func commonInit() {
        clipsToBounds = true
        layer.cornerRadius = style.imageCornerRadius
        backgroundColor = style.imagePlaceholderColor

        imageView.contentMode = .scaleAspectFit
        imageView.isHidden = true
        addSubview(imageView)

        placeholderIconView.tintColor = style.secondaryTextColor
        placeholderIconView.contentMode = .center
        addSubview(placeholderIconView)

        failureLabel.text = model.altText.isEmpty
            ? "图片加载失败,点击重试"
            : "\(model.altText)\n加载失败,点击重试"
        failureLabel.font = style.bodyFont
        failureLabel.textColor = style.secondaryTextColor
        failureLabel.textAlignment = .center
        failureLabel.numberOfLines = 0
        failureLabel.isHidden = true
        addSubview(failureLabel)

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTapGesture)))
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        placeholderIconView.frame = bounds
        failureLabel.frame = bounds.insetBy(dx: 8, dy: 8)
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { load() }
    }

    /// 开始/重新加载(内部;测试可直接调用)。
    func load() {
        switch state {
        case .placeholder, .failed:
            break
        case .loading, .loaded:
            return
        }
        guard let url = model.url else {
            showFailed()
            return
        }
        state = .loading
        loader.loadImage(for: url) { [weak self] image in
            guard let self else { return }
            if let image {
                self.state = .loaded(image)
                self.imageView.image = image
                self.imageView.isHidden = false
                self.placeholderIconView.isHidden = true
                self.failureLabel.isHidden = true
                self.onSizeChange?()
            } else {
                self.showFailed()
            }
        }
    }

    private func showFailed() {
        state = .failed
        placeholderIconView.isHidden = true
        failureLabel.isHidden = false
    }

    /// 点击分发(内部;测试可直接调用):成功 → onTap;失败 → 重试。
    func handleTap() {
        switch state {
        case .loaded:
            onTap?()
        case .failed:
            load()
        case .placeholder, .loading:
            break
        }
    }

    @objc private func handleTapGesture() {
        handleTap()
    }

    // MARK: - 尺寸规则(纯函数)

    /// 显示尺寸:属性尺寸优先,其次宽高比自适应,未加载用占位高度;宽度不超容器,高度封顶 maxHeight。
    static func displaySize(
        attributeWidth: CGFloat?, attributeHeight: CGFloat?,
        loadedImageSize: CGSize?, containerWidth: CGFloat,
        placeholderHeight: CGFloat, maxHeight: CGFloat
    ) -> CGSize {
        let width = min(attributeWidth ?? containerWidth, containerWidth)
        let height: CGFloat
        if let attributeHeight {
            height = attributeHeight
        } else if let loadedImageSize, loadedImageSize.width > 0 {
            height = width * loadedImageSize.height / loadedImageSize.width
        } else {
            height = placeholderHeight
        }
        return CGSize(width: width, height: min(height, maxHeight))
    }

    // MARK: - 测试钩子

    var imageViewForTesting: UIImageView { imageView }
    var failureLabelForTesting: UILabel { failureLabel }
}

extension MarkdownImageView: EmbeddedViewSizing {
    public func preferredHeight(forWidth width: CGFloat) -> CGFloat {
        let loadedSize: CGSize?
        if case .loaded(let image) = state {
            loadedSize = image.size
        } else {
            loadedSize = nil
        }
        return Self.displaySize(
            attributeWidth: model.width.map { CGFloat($0.doubleValue) },
            attributeHeight: model.height.map { CGFloat($0.doubleValue) },
            loadedImageSize: loadedSize, containerWidth: width,
            placeholderHeight: style.imagePlaceholderHeight, maxHeight: style.maxImageHeight
        ).height
    }
}
#endif
