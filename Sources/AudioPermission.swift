import Foundation

/// macOS has no public way to ask whether audio capture is allowed, and a tap without
/// permission delivers silence instead of an error, which would mute the music. So ask TCC directly.
enum AudioPermission {
    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias Request = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void
    private static let tcc = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW)
    private static let service = "kTCCServiceAudioCapture" as CFString

    static var isGranted: Bool {
        guard let tcc, let symbol = dlsym(tcc, "TCCAccessPreflight") else { return false }
        return unsafeBitCast(symbol, to: Preflight.self)(service, nil) == 0
    }

    static func request(_ done: @escaping (Bool) -> Void) {
        guard let tcc, let symbol = dlsym(tcc, "TCCAccessRequest") else { return done(false) }
        unsafeBitCast(symbol, to: Request.self)(service, nil, done)
    }
}
