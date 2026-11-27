import Foundation

struct PixivNovel: Decodable, Identifiable, Sendable {
    let id: Int
    let title: String
    let user: PixivUser
    let imageURLs: PixivImageURLs
    let caption: String?
    let tags: [PixivTag]
    let textLength: Int
    let series: Series?
    let isBookmarked: Bool
    let xRestrict: Int
    let isMuted: Bool?
    let visible: Bool?
    let isXRestricted: Bool?
    let aiType: Int?

    struct Series: Decodable, Sendable {
        let id: Int?
        let title: String?
    }

    enum CodingKeys: String, CodingKey {
        case id, title, user, caption, tags, series, visible
        case imageURLs = "image_urls"
        case textLength = "text_length"
        case isBookmarked = "is_bookmarked"
        case xRestrict = "x_restrict"
        case isMuted = "is_muted"
        case isXRestricted = "is_x_restricted"
        case aiType = "novel_ai_type"
    }
}

struct NovelDetailResponse: Decodable {
    let novel: PixivNovel
}

struct NovelFeedResponse: Decodable {
    let page: PixivPage<PixivNovel>

    enum CodingKeys: String, CodingKey {
        case novels
        case nextURL = "next_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        page = try PixivPage(
            items: container.decode([PixivNovel].self, forKey: .novels),
            nextURL: container.decodeOptionalURL(forKey: .nextURL)
        )
    }
}

enum NovelFeed: Hashable {
    case recommended
    case latest
    case ranking(NovelRankingPeriod)
    case following
    case bookmarks(userID: Int, visibility: PixivVisibility)
    case author(Int)
    case series(Int)
    case search(String)
}

enum NovelRankingPeriod: String, CaseIterable {
    case daily = "day"
    case weekly = "week"

    var title: String { self == .daily ? "日榜" : "周榜" }
}
