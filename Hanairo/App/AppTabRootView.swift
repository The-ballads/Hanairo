import SwiftUI

struct AppTabRootView: View {
    let tab: AppTab
    @Environment(AppNavigationCoordinator.self) private var navigation
    @Namespace private var navigationTransitionNamespace

    var body: some View {
        NavigationStack(path: pathBinding) {
            tab.rootView
                .toolbarBackground(.visible, for: .navigationBar)
                .navigationDestination(for: AppRoute.self) { route in
                    destination(for: route)
                        .toolbarBackground(.visible, for: .navigationBar)
                        .appNavigationTransitionDestination(
                            for: route,
                            in: navigationTransitionNamespace
                        )
                }
        }
        .appNavigationTransitionNamespace(navigationTransitionNamespace)
    }

    private var pathBinding: Binding<[AppRoute]> {
        Binding(
            get: { navigation.path(for: tab) },
            set: { navigation.setPath($0, for: tab) }
        )
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case let .illustration(id, preview):
            IllustrationDetailView(
                illustrationID: id,
                initialIllustration: preview
            )
        case let .illustrationSeries(id):
            IllustrationSeriesView(seriesID: id)
        case .mangaWatchlist:
            MangaWatchlistView()
        case .recommendedUsers:
            RecommendedUsersView()
        case .latestArtworks:
            LatestArtworksView()
        case .spotlight:
            SpotlightView()
        case let .spotlightArticle(article):
            SpotlightArticleView(article: article)
        case .novels:
            NovelsView()
        case let .novel(id):
            NovelReaderView(novelID: id)
                .id(id)
        case let .novelSeries(id):
            NovelFeedView(source: .series(id))
                .navigationTitle("小说系列")
        case let .userNovels(id):
            NovelFeedView(source: .author(id))
                .navigationTitle("作者的小说")
        case let .novelBookmarks(visibility):
            NovelsView(initialSection: .bookmarks, initialVisibility: visibility)
        case .browsingHistory:
            BrowsingHistoryView()
        case .downloads:
            DownloadsView()
        case let .downloadRecord(id):
            DownloadedArtworkDetailView(recordID: id)
        case let .user(id, preview):
            UserDetailView(userID: id, initialUser: preview)
        case let .userConnections(userID, kind):
            UserConnectionsView(userID: userID, kind: kind)
        case let .search(query, scope):
            SearchView(initialQuery: query, initialScope: scope)
        case .reverseImageSearch:
            ReverseImageSearchView()
        case .settings:
            SettingsView()
        case .localDataSettings:
            LocalDataSettingsView()
        case .about:
            AboutView()
        }
    }
}
