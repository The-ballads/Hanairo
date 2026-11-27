import Foundation

enum AppRoute: Hashable {
    case illustration(id: Int, preview: PixivIllustration? = nil)
    case illustrationSeries(id: Int)
    case mangaWatchlist
    case recommendedUsers
    case latestArtworks
    case spotlight
    case spotlightArticle(PixivSpotlightArticle)
    case browsingHistory
    case downloads
    case downloadRecord(id: String)
    case user(id: Int, preview: PixivUser? = nil)
    case userConnections(userID: Int, kind: UserConnectionKind)
    case search(query: String)
    case reverseImageSearch
    case settings
    case localDataSettings
    case about
}
