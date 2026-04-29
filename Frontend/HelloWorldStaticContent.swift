import AppKit
import QuartzCore

@MainActor
@objc public final class HelloWorldStaticContent: NSObject, OuterframeContentLibrary {
    @objc public static func start(
        socketFD: Int32,
        appConnection: OuterframeAppConnection
    ) -> Int32 {
        let outerframeHost = OuterframeHost(socketFD: socketFD)
        let handler = HelloWorldStaticHandler(outerframeHost: outerframeHost, appConnection: appConnection)
        outerframeHost.delegate = handler
        return 0
    }
}

@MainActor
private final class HelloWorldStaticHandler: NSObject, OuterframeHostDelegate {
    private let outerframeHost: OuterframeHost
    private let appConnection: OuterframeAppConnection
    private var retainedSelf: HelloWorldStaticHandler?

    private var appearance: NSAppearance?
    private let rootLayer = CALayer()
    private let titleLayer = CATextLayer()
    private let subtitleLayer = CATextLayer()
    private var didRegisterLayer = false
    private var currentSize = CGSize(width: 800, height: 600)
    private var currentHeaderHeight: CGFloat = 0

    init(outerframeHost: OuterframeHost, appConnection: OuterframeAppConnection) {
        self.outerframeHost = outerframeHost
        self.appConnection = appConnection
        super.init()
        retainedSelf = self
    }

    func outerframeHost(_ host: OuterframeHost, didReceiveMessage message: BrowserToContentMessage) {
        switch message {
        case .initializeContent(let arguments):
            outerframeHost.configure(url: arguments.url ?? "",
                                     bundleUrl: arguments.bundleUrl ?? "",
                                     proxyHost: arguments.proxy?.host,
                                     proxyPort: arguments.proxy?.port ?? 0,
                                     proxyUsername: arguments.proxy?.username,
                                     proxyPassword: arguments.proxy?.password)
            appearance = arguments.appearance ?? NSAppearance.currentDrawing()

            let metrics = Self.contentMetrics(from: arguments.contentShape)
            currentSize = metrics.size
            currentHeaderHeight = metrics.headerHeight
            configureLayersIfNeeded()
            updateLayout()
            updateColors()
            registerRootLayerIfNeeded()

            outerframeHost.updateStartPageMetadata(title: "Hello, world!",
                                                   iconPNGData: nil,
                                                   iconWidth: 0,
                                                   iconHeight: 0)
            outerframeHost.updatePageMetadata(title: "Hello, world!",
                                              iconPNGData: nil,
                                              iconWidth: 0,
                                              iconHeight: 0)

        case .resizeContent(let width, let height):
            currentSize = CGSize(width: width, height: height)
            updateLayout()

        case .systemAppearanceUpdate(let appearance):
            self.appearance = appearance
            updateColors()

        case .headerMetricsUpdate(let headerHeight):
            currentHeaderHeight = headerHeight
            updateLayout()

        case .shutdown:
            retainedSelf = nil

        default:
            break
        }
    }

    func outerframeHostDidDisconnect(_ host: OuterframeHost) {
        retainedSelf = nil
    }

    func outerframeHostAccessibilitySnapshot(_ host: OuterframeHost) -> OuterframeAccessibilitySnapshot? {
        let titleNode = OuterframeAccessibilityNode(identifier: 1,
                                                role: .staticText,
                                                frame: titleLayer.frame,
                                                label: titleLayer.string as? String ?? "Hello, world!")
        let subtitleNode = OuterframeAccessibilityNode(identifier: 2,
                                                   role: .staticText,
                                                   frame: subtitleLayer.frame,
                                                   label: subtitleLayer.string as? String ?? "")
        let rootNode = OuterframeAccessibilityNode(identifier: 0,
                                               role: .container,
                                               frame: rootLayer.frame,
                                               label: "Hello world outerframe app",
                                               children: [titleNode, subtitleNode])
        return OuterframeAccessibilitySnapshot(rootNodes: [rootNode])
    }

    private func configureLayersIfNeeded() {
        guard titleLayer.superlayer == nil else { return }

        titleLayer.string = "Hello, world!"
        titleLayer.font = NSFont.systemFont(ofSize: 34, weight: .semibold)
        titleLayer.fontSize = 34
        titleLayer.alignmentMode = .center
        titleLayer.contentsScale = 2.0
        titleLayer.isWrapped = true

        subtitleLayer.string = "This is an outerframe app."
        subtitleLayer.font = NSFont.systemFont(ofSize: 15, weight: .regular)
        subtitleLayer.fontSize = 15
        subtitleLayer.alignmentMode = .center
        subtitleLayer.contentsScale = 2.0
        subtitleLayer.isWrapped = true

        rootLayer.addSublayer(titleLayer)
        rootLayer.addSublayer(subtitleLayer)
    }

    private func updateLayout() {
        let width = max(currentSize.width, 1)
        let rootHeight = max(currentSize.height, 1)
        let contentHeight = max(rootHeight - currentHeaderHeight, 1)

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        rootLayer.frame = CGRect(x: 0, y: 0, width: width, height: rootHeight)

        let horizontalPadding = min(max(width * 0.1, 24), 80)
        titleLayer.frame = CGRect(x: horizontalPadding,
                                  y: contentHeight * 0.5,
                                  width: width - (horizontalPadding * 2),
                                  height: 44)
        subtitleLayer.frame = CGRect(x: horizontalPadding,
                                     y: max(titleLayer.frame.minY - 48, 24),
                                     width: width - (horizontalPadding * 2),
                                     height: 40)

        CATransaction.commit()
    }

    private func updateColors() {
        appearance?.performAsCurrentDrawingAppearance {
            rootLayer.backgroundColor = NSColor.windowBackgroundColor.cgColor
            titleLayer.foregroundColor = NSColor.labelColor.cgColor
            subtitleLayer.foregroundColor = NSColor.secondaryLabelColor.cgColor
        }
    }

    private func registerRootLayerIfNeeded() {
        guard !didRegisterLayer else { return }
        guard let registerLayer = appConnection.registerLayer else { return }
        registerLayer(rootLayer)
        didRegisterLayer = true
    }

    private static func contentMetrics(from shape: ContentShape?) -> (size: CGSize, headerHeight: CGFloat) {
        switch shape {
        case .rectangle(let width, let height):
            return (CGSize(width: width, height: height), 0)
        case .contentWithHeader(let totalWidth, let totalHeight, let headerHeight):
            return (CGSize(width: totalWidth, height: totalHeight), headerHeight)
        case nil:
            return (CGSize(width: 800, height: 600), 0)
        }
    }
}
