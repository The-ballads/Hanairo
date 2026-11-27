import SwiftUI

struct LatestArtworksView: View {
    @Environment(AuthenticationStore.self) private var authentication
    @Environment(PixivRepository.self) private var repository
    @Environment(AppSettings.self) private var settings

    @State private var type: PixivArtworkType = .illustration
    @State private var feed = PaginatedStore<PixivIllustration>(id: \.id)
    @State private var bookmarkError: String?

    var body: some View {
        VStack(spacing: 0) {
            Picker("作品类型", selection: $type) {
                ForEach(PixivArtworkType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            PaginatedFeedView(
                store: feed,
                requestKey: "\(authentication.userID ?? 0)-\(type.rawValue)-\(settings.showsMatureArtwork)-\(settings.showsAIArtwork)",
                emptyTitle: "暂无新作",
                systemImage: "photo.on.rectangle",
                firstPage: { try await repository.latestArtworks(type: type) },
                nextPage: repository.illustrations(nextURL:)
            ) { artworks in
                ArtworkMasonryGrid(illustrations: artworks) { id in
                    guard let artwork = artworks.first(where: { $0.id == id }) else { return }
                    do {
                        _ = try await repository.toggleBookmark(artwork)
                    } catch is CancellationError {
                        return
                    } catch {
                        bookmarkError = error.localizedDescription
                    }
                }
            }
        }
        .navigationTitle("全站新作")
        .alert("收藏失败", isPresented: Binding(
            get: { bookmarkError != nil },
            set: { if !$0 { bookmarkError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(bookmarkError ?? "")
        }
    }
}
