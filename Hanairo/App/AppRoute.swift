import Foundation

enum AppRoute: Hashable {
    case illustration(id: Int, preview: PixivIllustration? = nil)
    case illustrationSeries(id: Int)
    case mangaWatchlist
    case recommendedUsers
    case latestArtworks
    case spotlight
    case spotlightArticle(PixivSpotlightArticle)
    case novels
    case novel(id: Int)
    case novelSeries(id: Int)
    case userNovels(id: Int)
    case novelBookmarks(PixivVisibility)
    case browsingHistory
    case downloads
    case downloadRecord(id: String)
    case user(id: Int, preview: PixivUser? = nil)
    case userConnections(userID: Int, kind: UserConnectionKind)
    case search(query: String, scope: SearchScope = .illustrations)
    case reverseImageSearch
    case settings
    case localDataSettings
    case about
}
