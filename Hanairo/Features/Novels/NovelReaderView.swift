import SwiftUI

struct NovelReaderView: View {
    @Environment(PixivRepository.self) private var repository
    @State private var state: LoadState<(PixivNovel, NovelDocument)> = .idle

    let novelID: Int

    var body: some View {
        Group {
            switch state {
            case .idle, .loading:
                ProgressView("正在加载正文…")
            case let .failed(message):
                ErrorStateView(message: message) { Task { await load() } }
            case let .loaded((novel, document)):
                if repository.isVisible(novel) {
                    NovelReaderContent(novel: novel, document: document)
                        .toolbar {
                            NovelBookmarkButton(novel: novel)
                            ShareLink(item: PixivWebLinks.novel(id: novel.id))
                        }
                } else {
                    ContentUnavailableView("作品已隐藏", systemImage: "eye.slash")
                }
            }
        }
        .navigationTitle("小说阅读")
        .task {
            if case .idle = state { await load() }
        }
    }

    private func load() async {
        state = .loading
        do {
            let result = try await repository.readNovel(id: novelID)
            try Task.checkCancellation()
            state = .loaded(result)
        } catch is CancellationError {
            state = .idle
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}

private struct NovelReaderContent: View {
    @Environment(AppNavigationCoordinator.self) private var navigation
    let novel: PixivNovel
    let document: NovelDocument
    @State private var page = 0

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Text(novel.title)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                if page == 0 { information }
                Divider()
                ForEach(Array(document.pages[page].enumerated()), id: \.offset) { _, block in
                    readerBlock(block)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .id(page)
        .safeAreaInset(edge: .bottom) {
            if document.pages.count > 1 { pageControls }
        }
        .environment(\.openURL, OpenURLAction { url in
            if let route = DeepLinkParser.route(for: url) {
                navigation.push(route)
                return .handled
            }
            return .systemAction
        })
    }

    @ViewBuilder
    private var information: some View {
        NavigationLink(value: AppRoute.user(id: novel.user.id, preview: novel.user)) {
            Label(novel.user.name, systemImage: "person")
        }
        if let id = novel.series?.id {
            NavigationLink(value: AppRoute.novelSeries(id: id)) {
                Label(novel.series?.title ?? "查看系列", systemImage: "books.vertical")
            }
        }
        if let caption = novel.caption, !caption.isEmpty {
            DisclosureGroup("简介") {
                Text(TextSanitizer.plainText(from: caption))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        if !novel.tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(novel.tags) { tag in
                        NavigationLink("#\(tag.displayName)", value: AppRoute.search(query: tag.name, scope: .novels))
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func readerBlock(_ block: NovelDocument.Block) -> some View {
        switch block {
        case let .text(text):
            Text(text)
                .lineSpacing(6)
                .textSelection(.enabled)
        case let .chapter(title):
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
        case let .jump(number):
            Button("跳到第 \(number) 页") { page = number - 1 }
                .disabled(!document.pages.indices.contains(number - 1))
        case let .image(url, artworkID):
            if let url {
                RemoteImageView(url: url, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .accessibilityLabel("小说插图")
            }
            if let artworkID {
                NavigationLink("查看插画", value: AppRoute.illustration(id: artworkID))
            } else if url == nil {
                Label("插图暂不可用", systemImage: "photo")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var pageControls: some View {
        HStack {
            Button("上一页", systemImage: "chevron.left") { page -= 1 }
                .disabled(page == 0)
            Spacer()
            Picker("页码", selection: $page) {
                ForEach(document.pages.indices, id: \.self) { index in
                    Text("第 \(index + 1) 页").tag(index)
                }
            }
            .pickerStyle(.menu)
            Spacer()
            Button("下一页", systemImage: "chevron.right") { page += 1 }
                .disabled(page == document.pages.count - 1)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.regularMaterial)
    }
}
