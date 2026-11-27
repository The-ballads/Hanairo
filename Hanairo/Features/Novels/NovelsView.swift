import SwiftUI

enum NovelSection: String, CaseIterable {
    case recommended = "推荐"
    case latest = "新作"
    case ranking = "排行"
    case following = "关注"
    case bookmarks = "收藏"
}

struct NovelsView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @State private var section: NovelSection
    @State private var period: NovelRankingPeriod = .daily
    @State private var visibility: PixivVisibility

    init(initialSection: NovelSection = .recommended, initialVisibility: PixivVisibility = .public) {
        _section = State(initialValue: initialSection)
        _visibility = State(initialValue: initialVisibility)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("小说列表", selection: $section) {
                ForEach(NovelSection.allCases, id: \.self) { section in
                    Text(section.rawValue).tag(section)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if let source {
                NovelFeedView(source: source)
            }
        }
        .navigationTitle("小说")
        .toolbar {
            if section == .ranking {
                Picker("排行周期", selection: $period) {
                    ForEach(NovelRankingPeriod.allCases, id: \.self) { period in
                        Text(period.title).tag(period)
                    }
                }
                .pickerStyle(.menu)
            } else if section == .bookmarks {
                Picker("收藏范围", selection: $visibility) {
                    ForEach(PixivVisibility.allCases) { visibility in
                        Text(visibility.title).tag(visibility)
                    }
                }
                .pickerStyle(.menu)
            }
            NavigationLink(value: AppRoute.search(query: "", scope: .novels)) {
                Label("搜索小说", systemImage: "magnifyingglass")
            }
        }
    }

    private var source: NovelFeed? {
        switch section {
        case .recommended: .recommended
        case .latest: .latest
        case .ranking: .ranking(period)
        case .following: .following
        case .bookmarks: authentication.userID.map { .bookmarks(userID: $0, visibility: visibility) }
        }
    }
}

struct NovelFeedView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(AppSettings.self) private var settings
    @Environment(PixivRepository.self) private var repository
    @State private var feed = PaginatedStore<PixivNovel>(id: \.id)

    let source: NovelFeed

    var body: some View {
        PaginatedFeedView(
            store: feed,
            requestKey: requestKey,
            emptyTitle: "暂无小说",
            systemImage: "book",
            firstPage: { try await repository.novels(feed: source) },
            nextPage: repository.novels(nextURL:)
        ) { novels in
            NovelRows(novels: novels)
        }
    }

    private var requestKey: String {
        let key = "\(source)-\(authentication.userID ?? 0)-\(settings.showsMatureArtwork)-\(settings.showsAIArtwork)"
        if case .bookmarks = source { return "\(key)-\(repository.novelBookmarkRevision)" }
        return key
    }
}
