import SwiftUI

struct NovelRows: View {
    @Environment(PixivRepository.self) private var repository
    let novels: [PixivNovel]

    var body: some View {
        let visible = novels.filter(repository.isVisible)
        if !novels.isEmpty && visible.isEmpty {
            ContentUnavailableView("暂无可显示的小说", systemImage: "book")
        }
        ForEach(visible) { novel in
            NovelRow(novel: novel)
                .padding(.bottom, 8)
                .overlay(alignment: .bottom) { Divider() }
        }
    }
}

struct NovelRow: View {
    let novel: PixivNovel

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink(value: AppRoute.novel(id: novel.id)) {
                HStack(spacing: 12) {
                    RemoteImageView(url: novel.imageURLs.medium ?? novel.imageURLs.large)
                        .frame(width: 68, height: 88)
                        .clipShape(.rect(cornerRadius: 8))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(novel.title)
                            .font(.headline)
                            .lineLimit(2)
                        Text(novel.user.name)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(novel.textLength) 字")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            NovelBookmarkButton(novel: novel)
        }
    }
}

struct NovelBookmarkButton: View {
    @Environment(PixivRepository.self) private var repository
    @State private var busy = false
    @State private var error: String?
    let novel: PixivNovel

    var body: some View {
        let bookmarked = repository.bookmarkState(for: novel)
        Button {
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                do {
                    try await repository.toggleNovelBookmark(novel)
                } catch is CancellationError {
                    return
                } catch {
                    self.error = error.localizedDescription
                }
            }
        } label: {
            Label(bookmarked ? "取消收藏" : "收藏小说", systemImage: bookmarked ? "heart.fill" : "heart")
                .labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44)
        }
        .disabled(busy)
        .alert("收藏失败", isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }
}
