import SwiftUI

struct PaginatedFeedView<Item: Sendable, Content: View>: View {
    let store: PaginatedStore<Item>
    let requestKey: String
    let emptyTitle: String
    let systemImage: String
    let firstPage: () async throws -> PixivPage<Item>
    let nextPage: (URL) async throws -> PixivPage<Item>
    @ViewBuilder let content: ([Item]) -> Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                PaginatedFeedContent(
                    store: store, emptyTitle: emptyTitle, systemImage: systemImage,
                    reload: reload, loadMore: loadMore, content: content
                )
            }
            .padding()
        }
        .task(id: requestKey) {
            await store.loadIfNeeded(requestKey: requestKey, loader: firstPage)
        }
        .refreshable { await reload() }
        .alert("刷新失败", isPresented: Binding(
            get: { store.refreshError != nil },
            set: { if !$0 { store.clearRefreshError() } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(store.refreshError ?? "")
        }
    }

    private func reload() async {
        await store.reload(requestKey: requestKey, showsInitialLoading: false, loader: firstPage)
    }

    private func loadMore() async {
        await store.loadMore(requestKey: requestKey, loader: nextPage)
    }
}

struct PaginatedFeedContent<Item: Sendable, Content: View>: View {
    let store: PaginatedStore<Item>
    let emptyTitle: String
    let systemImage: String
    let reload: () async -> Void
    let loadMore: () async -> Void
    @ViewBuilder let content: ([Item]) -> Content

    var body: some View {
        switch store.phase {
        case .idle, .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 240)
        case let .failed(message):
            ErrorStateView(message: message) { Task { await reload() } }
        case .loaded:
            if store.items.isEmpty && store.nextURL == nil {
                ContentUnavailableView(emptyTitle, systemImage: systemImage)
            } else {
                content(store.items)
            }
            if let url = store.nextURL {
                Color.clear.frame(height: 1)
                    .task(id: url) { await loadMore() }
                PaginationStatusView(
                    isLoading: store.isLoadingMore,
                    errorMessage: store.loadMoreError,
                    onRetry: loadMore
                )
            }
        }
    }
}
