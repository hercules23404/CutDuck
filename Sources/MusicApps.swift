import Foundation

/// Decides which apps count as music: the browsers below, any app that tells macOS it is a
/// music app, and known players that don't. Add your own app's bundle ID to `browsers`,
/// or its name to `players`.
enum MusicApps {
    /// Bundle ID prefixes, so beta versions and installed web apps are covered too.
    static let browsers = ["com.google.Chrome", "com.apple.Safari", "com.operasoftware.", "company.thebrowser.dia"]

    static let players: Set<String> = [
        "spotify", "music", "itunes", "tidal", "deezer", "amazon music", "qobuz", "youtube music", "soundcloud",
        "pandora", "plexamp", "roon", "cider", "swinsian", "vox", "audirvana", "foobar2000", "jiosaavn", "gaana",
    ]

    static func matches(bundleID: String, name: String, category: String?) -> Bool {
        if bundleID == "com.lemon.lvoverseas" || bundleID == "local.cutduck" { return false }
        return category == "public.app-category.music"
            || players.contains(name.lowercased())
            || browsers.contains { bundleID.hasPrefix($0) }
    }
}
