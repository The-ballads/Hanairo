import Foundation

struct PixivSpotlightArticle: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let thumbnail: URL?
    let articleURL: URL
    let publishDate: String?

    enum CodingKeys: String, CodingKey {
        case id, title, thumbnail
        case articleURL = "article_url"
        case publishDate = "publish_date"
    }
}

struct SpotlightFeedResponse: Decodable {
    let page: PixivPage<PixivSpotlightArticle>

    enum CodingKeys: String, CodingKey {
        case articles = "spotlight_articles"
        case nextURL = "next_url"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        page = try PixivPage(
            items: container.decode([PixivSpotlightArticle].self, forKey: .articles),
            nextURL: container.decodeOptionalURL(forKey: .nextURL)
        )
    }
}
