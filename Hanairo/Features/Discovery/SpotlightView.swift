import SwiftUI

struct SpotlightView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(PixivRepository.self) private var repository
    @State private var feed = PaginatedStore<PixivSpotlightArticle>(id: \.id)

    var body: some View {
        PaginatedFeedView(
            store: feed,
            requestKey: "spotlight-\(authentication.userID ?? 0)",
            emptyTitle: "暂无特辑",
            systemImage: "magazine",
            firstPage: repository.spotlightArticles,
            nextPage: repository.spotlightArticles(nextURL:)
        ) { articles in
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 16)], spacing: 20) {
                ForEach(articles) { article in
                    NavigationLink(value: AppRoute.spotlightArticle(article)) {
                        VStack(alignment: .leading, spacing: 8) {
                            RemoteImageView(url: article.thumbnail)
                                .aspectRatio(16.0 / 9, contentMode: .fit)
                                .clipShape(.rect(cornerRadius: 14))
                                .accessibilityHidden(true)
                            Text(article.title)
                                .font(.headline)
                            if let date = article.publishDate {
                                Text(String(date.prefix(10)))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("Pixivision 特辑")
    }
}
