import SwiftUI
import WebKit

struct SpotlightArticleView: View {
    @Environment(AppNavigationCoordinator.self) private var navigation
    @Environment(\.openURL) private var openURL
    @State private var page: WebPage?
    @State private var error: String?

    let article: PixivSpotlightArticle

    var body: some View {
        ZStack {
            if let page {
                WebView(page)
                    .webViewBackForwardNavigationGestures(.enabled)
                if page.isLoading {
                    ProgressView(value: page.estimatedProgress)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            if let error {
                ErrorStateView(message: error) {
                    Task { await load() }
                }
                .background(.background)
            }
        }
        .navigationTitle(article.title)
        .toolbar {
            ShareLink(item: article.articleURL)
        }
        .task {
            if page == nil { await load() }
        }
    }

    private func load() async {
        error = nil
        let articlePage = page ?? WebPage(navigationDecider: ArticleLinks(navigate: navigation.push, openURL: openURL))
        page = articlePage
        do {
            for try await _ in articlePage.load(article.articleURL) {}
        } catch {
            guard !Task.isCancelled, (error as? URLError)?.code != .cancelled else { return }
            self.error = error.localizedDescription
        }
    }
}

private struct ArticleLinks: WebPage.NavigationDeciding {
    let navigate: (AppRoute) -> Void
    let openURL: OpenURLAction

    func decidePolicy(
        for action: WebPage.NavigationAction,
        preferences: inout WebPage.NavigationPreferences
    ) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if action.navigationType == .linkActivated {
            if let route = DeepLinkParser.route(for: url) {
                navigate(route)
                return .cancel
            }
            if action.target == nil, ["https", "http"].contains(url.scheme) {
                openURL(url)
                return .cancel
            }
        }
        return ["https", "http"].contains(url.scheme) ? .allow : .cancel
    }
}
