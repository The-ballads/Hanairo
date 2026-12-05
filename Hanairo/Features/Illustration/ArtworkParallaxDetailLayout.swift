import SwiftUI

struct ArtworkRelatedFlowConfiguration: Equatable {
    let sidebarWidth: CGFloat
    let availableSidebarHeight: CGFloat
}

private struct ArtworkRelatedFlowConfigurationKey: EnvironmentKey {
    static let defaultValue: ArtworkRelatedFlowConfiguration? = nil
}

extension EnvironmentValues {
    var artworkRelatedFlowConfiguration: ArtworkRelatedFlowConfiguration? {
        get { self[ArtworkRelatedFlowConfigurationKey.self] }
        set { self[ArtworkRelatedFlowConfigurationKey.self] = newValue }
    }
}

struct ArtworkParallaxDetailLayout<Details: View, Footer: View>: View {
    let illustration: PixivIllustration
    let displayURLs: [URL?]
    let fullSizeURLs: [URL?]
    let isParallaxEnabled: Bool
    @ViewBuilder let details: Details
    @ViewBuilder let footer: Footer

    @State private var scrollOffset: CGFloat = 0
    // 旋转时页面高度跟着宽度变，绝对滚动偏移会指向另一页；
    // 用顶部可见页的序号锚定滚动位置，旋转后同一页还留在顶部。
    @State private var topVisiblePageIndex: Int?
    @State private var mediaState: ArtworkMediaState

    init(
        illustration: PixivIllustration,
        displayURLs: [URL?],
        fullSizeURLs: [URL?],
        isParallaxEnabled: Bool,
        @ViewBuilder details: () -> Details,
        @ViewBuilder footer: () -> Footer
    ) {
        self.illustration = illustration
        self.displayURLs = displayURLs
        self.fullSizeURLs = fullSizeURLs
        self.isParallaxEnabled = isParallaxEnabled
        self.details = details()
        self.footer = footer()
        _mediaState = State(initialValue: ArtworkMediaState(illustrationID: illustration.id))
    }

    @ViewBuilder
    var body: some View {
        GeometryReader { safeAreaProxy in
            let isParallaxMotionEnabled = isParallaxEnabled
                && !isLandscape(size: safeAreaProxy.size)

            if isParallaxEnabled {
                detailLayout(
                    topSafeAreaInset: safeAreaProxy.safeAreaInsets.top,
                    isParallaxMotionEnabled: isParallaxMotionEnabled
                )
#if os(iOS)
                    .ignoresSafeArea(edges: .top)
#endif
            } else {
                detailLayout(
                    topSafeAreaInset: safeAreaProxy.safeAreaInsets.top,
                    isParallaxMotionEnabled: false
                )
            }
        }
        .modifier(ArtworkMediaSession(
            state: mediaState,
            illustration: illustration,
            fullSizeURLs: fullSizeURLs
        ))
    }

    private func detailLayout(
        topSafeAreaInset: CGFloat,
        isParallaxMotionEnabled: Bool
    ) -> some View {
        GeometryReader { proxy in
            // scrollPosition 只负责记顶部那一页，旋转时布局变了它自己不会回锚；
            // 宽度一变（旋转），等新布局算好就主动滚回记下的那一页。
            ScrollViewReader { scrollProxy in
                Group {
                    if usesWideLayout(for: proxy.size.width) {
                        // 宽屏：左右两栏各自独立滚动，右边详情不再跟随左边作品滚动
                        wideDetailLayout(
                            proxy: proxy,
                            topSafeAreaInset: topSafeAreaInset,
                            isParallaxMotionEnabled: isParallaxMotionEnabled
                        )
                    } else {
                        ScrollView {
                            compactDetailLayout(
                                size: proxy.size,
                                isParallaxMotionEnabled: isParallaxMotionEnabled
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 24)
                        }
                        .scrollPosition(id: $topVisiblePageIndex, anchor: .top)
                        .onScrollGeometryChange(for: CGFloat.self) { geometry in
                            geometry.contentOffset.y + geometry.contentInsets.top
                        } action: { _, newOffset in
                            // 视差没开时 scrollOffset 没人用，不更新，避免滚动时每帧重算整个布局
                            guard isParallaxMotionEnabled else { return }
                            scrollOffset = newOffset
                        }
                        .scrollEdgeEffectHidden(true, for: .top)
                    }
                }
                .onChange(of: proxy.size.width) { _, _ in
                    guard let pageIndex = topVisiblePageIndex else { return }
                    DispatchQueue.main.async {
                        scrollProxy.scrollTo(pageIndex, anchor: .top)
                    }
                }
            }
        }
        .background {
            ArtworkDetailSurface()
                .ignoresSafeArea()
        }
        .scrollIndicators(.hidden)
    }

    private func compactDetailLayout(
        size: CGSize,
        isParallaxMotionEnabled: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            parallaxAdjustedPages(
                width: size.width,
                viewportHeight: size.height,
                startsParallaxImmediately: false,
                isParallaxMotionEnabled: isParallaxMotionEnabled
            )
            .zIndex(0)

            VStack(alignment: .leading, spacing: 20) {
                details
                footer
            }
            .padding(.horizontal)
            .padding(.top, isParallaxEnabled ? -32 : 20)
            .zIndex(1)
        }
    }

    @ViewBuilder
    private func wideDetailLayout(
        proxy: GeometryProxy,
        topSafeAreaInset: CGFloat,
        isParallaxMotionEnabled: Bool
    ) -> some View {
        let metrics = ArtworkWideDetailMetrics(availableWidth: proxy.size.width)
        let detailTopPadding = isParallaxEnabled ? topSafeAreaInset + 20 : 20
        let detailWidth = metrics.detailWidth
        let mediaWidth = isParallaxEnabled
            ? metrics.parallaxMediaWidth
            : metrics.mediaWidth
        let mediaHeight = ArtworkMediaMetrics.height(
            illustration: illustration,
            pageCount: displayURLs.count,
            width: mediaWidth
        )
        let pageHeight = ArtworkMediaMetrics.pageHeight(
            illustration: illustration,
            width: mediaWidth
        )
        let parallaxOverflow = isParallaxMotionEnabled
            ? ArtworkParallaxMetrics.offset(
                activeScrollOffset: max(scrollOffset, 0),
                viewportHeight: proxy.size.height
            )
            : 0
        let visualMediaHeight = mediaHeight + parallaxOverflow

        if isParallaxEnabled {
            // 视差模式：左边整幅作品自己滚动（含右侧边缘填充），
            // 右边详情面板叠在上面自己滚动，不跟左边走。
            ZStack(alignment: .topTrailing) {
                ScrollView {
                    ZStack(alignment: .topTrailing) {
                        parallaxAdjustedPages(
                            width: mediaWidth,
                            viewportHeight: proxy.size.height,
                            startsParallaxImmediately: true,
                            isParallaxMotionEnabled: isParallaxMotionEnabled,
                            showsOuterEdgeBlur: true
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)

                        ArtworkWideParallaxEdgeFill(
                            displayURLs: displayURLs,
                            pageHeight: pageHeight,
                            mediaHeight: mediaHeight,
                            viewportHeight: proxy.size.height,
                            parallaxOffset: parallaxOverflow
                        )
                        .frame(
                            width: metrics.parallaxDetailWidth,
                            height: visualMediaHeight
                        )
                        .allowsHitTesting(false)
                    }
                    .frame(width: proxy.size.width, height: visualMediaHeight)
                    .padding(.bottom, 24)
                }
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    geometry.contentOffset.y + geometry.contentInsets.top
                } action: { _, newOffset in
                    guard isParallaxMotionEnabled else { return }
                    scrollOffset = newOffset
                }
                .scrollPosition(id: $topVisiblePageIndex, anchor: .top)
                .scrollEdgeEffectHidden(true, for: .top)
                .scrollIndicators(.hidden)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                wideDetailsScroll(
                    detailWidth: detailWidth,
                    detailTopPadding: detailTopPadding,
                    showsBackdrop: true
                )
            }
        } else {
            // 非视差：左右并排，各自滚动，中间 1pt 分隔线。
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    parallaxAdjustedPages(
                        width: mediaWidth,
                        viewportHeight: proxy.size.height,
                        startsParallaxImmediately: false,
                        isParallaxMotionEnabled: false,
                        showsOutwardBlur: true
                    )
                    .frame(width: metrics.mediaWidth, alignment: .topLeading)
                    .padding(.bottom, 24)
                }
                .scrollPosition(id: $topVisiblePageIndex, anchor: .top)
                .scrollEdgeEffectHidden(true, for: .top)
                .scrollIndicators(.hidden)
                .frame(width: metrics.mediaWidth)

                Color.secondary.opacity(0.18)
                    .frame(width: 1)
                    .frame(maxHeight: .infinity)
                    .allowsHitTesting(false)

                wideDetailsScroll(
                    detailWidth: detailWidth,
                    detailTopPadding: detailTopPadding,
                    showsBackdrop: false
                )
            }
        }
    }

    // 右边详情面板：作品信息 + 相关作品，自己独立滚动。
    // 不再把相关作品分栏塞进左边作品的高度里（以前那个分栏 + 占位就是跳页的来源之一），
    // 相关作品直接在面板里按标准两列网格往下排。
    private func wideDetailsScroll(
        detailWidth: CGFloat,
        detailTopPadding: CGFloat,
        showsBackdrop: Bool
    ) -> some View {
        ScrollView {
            VStack(alignment: .trailing, spacing: 20) {
                details
                    .environment(\.horizontalSizeClass, .compact)
                    .padding(.horizontal)
                    .frame(width: detailWidth, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)

                footer
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(.top, detailTopPadding)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .topTrailing)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectHidden(true, for: .top)
        .frame(width: detailWidth)
        .frame(maxHeight: .infinity)
        .background {
            if showsBackdrop {
                ArtworkProgressiveDetailBackdrop()
            } else {
                ArtworkDetailSurface()
            }
        }
    }

    private func artworkPages(
        width: CGFloat,
        showsOutwardBlur: Bool = false,
        showsOuterEdgeBlur: Bool = false
    ) -> some View {
        ArtworkDetailPagesLayout(
            illustration: illustration,
            displayURLs: displayURLs,
            availableWidth: width,
            showsOutwardBlur: showsOutwardBlur,
            showsOuterEdgeBlur: showsOuterEdgeBlur
        )
    }

    // 视差偏移和底部渐隐只以修饰符的形式套在页面列表外面，
    // 不再作为参数传进 ArtworkDetailPagesLayout：
    // 滚动时 scrollOffset 每帧都变，传进去会让整个页面懒加载列表每帧重算，
    // iPad 宽屏下就会把滚动位置往回拽。套在外面，列表本身的输入不变，滚动时就不会重算。
    // 偏移量、渐隐透明度和高度的算式和原来完全一样，视觉效果不变。
    @ViewBuilder
    private func parallaxAdjustedPages(
        width: CGFloat,
        viewportHeight: CGFloat,
        startsParallaxImmediately: Bool,
        isParallaxMotionEnabled: Bool,
        showsOutwardBlur: Bool = false,
        showsOuterEdgeBlur: Bool = false
    ) -> some View {
        if isParallaxEnabled {
            let mediaHeight = ArtworkMediaMetrics.height(
                illustration: illustration,
                pageCount: displayURLs.count,
                width: width
            )
            let parallax = parallaxValues(
                mediaHeight: mediaHeight,
                viewportHeight: viewportHeight,
                startsParallaxImmediately: startsParallaxImmediately,
                isParallaxMotionEnabled: isParallaxMotionEnabled
            )
            artworkPages(
                width: width,
                showsOutwardBlur: showsOutwardBlur,
                showsOuterEdgeBlur: showsOuterEdgeBlur
            )
            .overlay(alignment: .bottom) {
                ArtworkImageTransition()
                    .frame(height: parallax.transitionHeight)
                    .opacity(parallax.transitionOpacity)
                    .allowsHitTesting(false)
            }
            .offset(y: parallax.offset)
        } else {
            artworkPages(
                width: width,
                showsOutwardBlur: showsOutwardBlur,
                showsOuterEdgeBlur: showsOuterEdgeBlur
            )
        }
    }

    private func parallaxValues(
        mediaHeight: CGFloat,
        viewportHeight: CGFloat,
        startsParallaxImmediately: Bool,
        isParallaxMotionEnabled: Bool
    ) -> (offset: CGFloat, transitionOpacity: CGFloat, transitionHeight: CGFloat) {
        let parallaxStartOffset = startsParallaxImmediately
            ? 0
            : max(mediaHeight - max(viewportHeight, 1) - 32, 0)
        let activeScrollOffset = isParallaxMotionEnabled
            ? max(scrollOffset - parallaxStartOffset, 0)
            : 0
        let offset = isParallaxMotionEnabled
            ? ArtworkParallaxMetrics.offset(
                activeScrollOffset: activeScrollOffset,
                viewportHeight: viewportHeight
            )
            : 0
        let transitionHeight = min(
            min(max(viewportHeight * 0.28, 180), 280),
            max(mediaHeight * 0.3, 100)
        )
        let transitionOpacity = startsParallaxImmediately
            ? 1
            : min(activeScrollOffset / max(transitionHeight * 0.7, 1), 1)
        return (offset, transitionOpacity, transitionHeight)
    }

    private func usesWideLayout(for width: CGFloat) -> Bool {
        width >= ArtworkWideDetailMetrics.minimumLayoutWidth
    }

    private func isLandscape(size: CGSize) -> Bool {
        size.width > size.height
    }
}

private struct ArtworkWideDetailMetrics {
    static let minimumMediaWidth: CGFloat = 300
    static let minimumDetailWidth: CGFloat = 300
    static let minimumLayoutWidth = minimumMediaWidth + minimumDetailWidth + 1

    let availableWidth: CGFloat

    var detailWidth: CGFloat {
        let preferredWidth = min(max(availableWidth * 0.34, 360), 480)
        return min(preferredWidth, availableWidth - Self.minimumMediaWidth - 1)
    }

    var mediaWidth: CGFloat {
        max(availableWidth - detailWidth - 1, 1)
    }

    var parallaxDetailWidth: CGFloat {
        availableWidth * 0.25
    }

    var parallaxMediaWidth: CGFloat {
        max(availableWidth - parallaxDetailWidth, 1)
    }
}

private enum ArtworkMediaMetrics {
    static func pageHeight(
        illustration: PixivIllustration,
        width: CGFloat
    ) -> CGFloat {
        let aspectRatio = min(max(illustration.aspectRatio, 0.42), 1.6)
        return width / aspectRatio
    }

    static func height(
        illustration: PixivIllustration,
        pageCount: Int,
        width: CGFloat
    ) -> CGFloat {
        let pageCount = max(pageCount, 1)
        let pageHeight = pageHeight(illustration: illustration, width: width)
        return pageHeight * CGFloat(pageCount) + CGFloat(max(pageCount - 1, 0)) * 2
    }
}

private enum ArtworkParallaxMetrics {
    static func offset(
        activeScrollOffset: CGFloat,
        viewportHeight: CGFloat
    ) -> CGFloat {
        min(activeScrollOffset * 0.55, max(viewportHeight, 1) * 0.55)
    }
}

private struct ArtworkDetailPagesLayout: View {
    let illustration: PixivIllustration
    let displayURLs: [URL?]
    let availableWidth: CGFloat
    let showsOutwardBlur: Bool
    let showsOuterEdgeBlur: Bool

    var body: some View {
        pages
    }

    private var pages: some View {
        ZStack(alignment: .top) {
            if showsOutwardBlur {
                pageContent
                    .scaleEffect(x: 1.02, y: 1.012)
                    .blur(radius: 24, opaque: false)
                    .opacity(0.72)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            pageContent
        }
        .frame(width: availableWidth, height: mediaHeight, alignment: .top)
        .overlay {
            if showsOuterEdgeBlur {
                ArtworkImageOuterEdgeBlur()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private var pageContent: some View {
        ArtworkPagesView(
            illustration: illustration,
            displayURLs: displayURLs
        )
        .frame(width: availableWidth, height: mediaHeight, alignment: .top)
    }

    private var mediaHeight: CGFloat {
        ArtworkMediaMetrics.height(
            illustration: illustration,
            pageCount: displayURLs.count,
            width: availableWidth
        )
    }
}

private struct ArtworkProgressiveDetailBackdrop: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black.opacity(0.28), location: 0.03),
                            .init(color: .black, location: 0.18)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }

            Rectangle()
                .fill(.thinMaterial)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .clear, location: 0.08),
                            .init(color: .black.opacity(0.68), location: 0.26),
                            .init(color: .black, location: 0.48)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
        }
        .accessibilityHidden(true)
    }
}

private struct ArtworkImageOuterEdgeBlur: View {
    var body: some View {
        GeometryReader { proxy in
            let horizontalEdgeWidth = min(max(proxy.size.width * 0.025, 16), 28)
            let verticalEdgeHeight = min(max(proxy.size.height * 0.018, 18), 32)

            ZStack {
                HStack(spacing: 0) {
                    edgeMaterial(
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: horizontalEdgeWidth)

                    Spacer(minLength: 0)

                    edgeMaterial(
                        startPoint: .trailing,
                        endPoint: .leading
                    )
                    .frame(width: horizontalEdgeWidth)
                }

                VStack(spacing: 0) {
                    edgeMaterial(
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: verticalEdgeHeight)

                    Spacer(minLength: 0)

                    edgeMaterial(
                        startPoint: .bottom,
                        endPoint: .top
                    )
                    .frame(height: verticalEdgeHeight)
                }
            }
        }
    }

    private func edgeMaterial(
        startPoint: UnitPoint,
        endPoint: UnitPoint
    ) -> some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .mask {
                LinearGradient(
                    colors: [.black.opacity(0.72), .clear],
                    startPoint: startPoint,
                    endPoint: endPoint
                )
            }
    }
}

private struct ArtworkWideParallaxEdgeFill: View {
    let displayURLs: [URL?]
    let pageHeight: CGFloat
    let mediaHeight: CGFloat
    let viewportHeight: CGFloat
    let parallaxOffset: CGFloat

    var body: some View {
        ZStack(alignment: .top) {
            ArtworkDetailSurface()

            VStack(spacing: 2) {
                ForEach(pageURLs.indices, id: \.self) { index in
                    ArtworkPageRightEdgeFill(url: pageURLs[index])
                        .frame(height: pageHeight)
                }
            }
            .frame(height: mediaHeight, alignment: .top)
            .overlay(alignment: .bottom) {
                ArtworkImageTransition()
                    .frame(height: transitionHeight)
            }
            .offset(y: parallaxOffset)
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var pageURLs: [URL?] {
        displayURLs.isEmpty ? [nil] : displayURLs
    }

    private var transitionHeight: CGFloat {
        let viewportTransition = min(max(viewportHeight * 0.28, 180), 280)
        return min(viewportTransition, max(mediaHeight * 0.3, 100))
    }
}

private struct ArtworkPageRightEdgeFill: View {
    @Environment(ImageRepository.self) private var imageRepository

    let url: URL?

    @State private var edgeImage: CGImage?
    @State private var loadedURL: URL?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ArtworkDetailSurface()

                if let edgeImage {
                    Image(decorative: edgeImage, scale: 1)
                        .resizable(resizingMode: .stretch)
                        .interpolation(.high)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .task(id: url) {
            await loadEdgeImage()
        }
    }

    private func loadEdgeImage() async {
        if let url, loadedURL == url, edgeImage != nil {
            return
        }

        edgeImage = nil
        loadedURL = nil
        guard let url else { return }

        do {
            let image = try await imageRepository.image(for: url)
            guard !Task.isCancelled, self.url == url else { return }
            edgeImage = Self.rightEdgeStrip(from: image)
            loadedURL = url
        } catch is CancellationError {
            return
        } catch {
            return
        }
    }

    private static func rightEdgeStrip(from image: CGImage) -> CGImage? {
        guard image.width > 0, image.height > 0 else { return nil }

        let cropRect = CGRect(
            x: image.width - 1,
            y: 0,
            width: 1,
            height: image.height
        )
        return image.cropping(to: cropRect)
    }
}

private struct ArtworkImageTransition: View {
    var body: some View {
        ArtworkDetailSurface()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black.opacity(0.12), location: 0.2),
                        .init(color: .black.opacity(0.55), location: 0.65),
                        .init(color: .black, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
    }
}

private struct ArtworkDetailSurface: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.background)
            Color.secondary.opacity(0.04)
            Color.accentColor.opacity(0.08)
        }
    }
}
