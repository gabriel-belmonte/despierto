import AppKit
import CryptoKit

/// Actualizaciones desde las releases de GitHub.
///
/// Cada release lleva `Despierto.zip` y `Despierto.zip.sig` (firma Ed25519 del zip, en base64).
/// Solo se instala un zip cuya firma corresponde a `publicKeyBase64`; la clave privada
/// está en el Llavero de quien publica (ver tools/keygen.sh y release.sh), nunca en GitHub.
enum Updater {
    static let publicKeyBase64 = "3h7E3SlpZA6/r4FN0ic3NqFo0Xmpd2kPj8Cm7+/dpHU="
    static let repo = "gabriel-belmonte/despierto"

    struct Release {
        let version: String
        let notes: String
        let zipURL: URL
        let signatureURL: URL
    }

    enum UpdateError: LocalizedError {
        case badResponse(Int)
        case badSignature
        case badBundle
        case cannotReplace(String)

        var errorDescription: String? {
            switch self {
            case .badResponse(let code): return "The update server answered with an error (\(code))."
            case .badSignature: return "The download isn't signed with Despierto's key, so it wasn't installed."
            case .badBundle: return "The downloaded file isn't a valid Despierto update."
            case .cannotReplace(let why): return why
            }
        }
    }

    /// DESPIERTO_FEED permite probar con un servidor local; la firma se comprueba igual.
    static var feedURL: URL {
        if let custom = ProcessInfo.processInfo.environment["DESPIERTO_FEED"], let url = URL(string: custom) {
            return url
        }
        return URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
    }

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Compara versiones numéricas: "1.10" > "1.9".
    static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0, y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private static func request(_ url: URL) -> URLRequest {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        req.setValue("Despierto/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        return req
    }

    private static func checkStatus(_ response: URLResponse) throws {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw UpdateError.badResponse(code) }
    }

    /// La última release publicada, o nil si no trae los archivos de actualización.
    static func fetchLatest() async throws -> Release? {
        var req = request(feedURL)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: req)
        try checkStatus(response)

        struct GitHubRelease: Decodable {
            struct Asset: Decodable { let name: String; let browser_download_url: URL }
            let tag_name: String
            let body: String?
            let assets: [Asset]
        }
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard let zip = release.assets.first(where: { $0.name == "Despierto.zip" }),
              let sig = release.assets.first(where: { $0.name == "Despierto.zip.sig" })
        else { return nil }
        let tag = release.tag_name
        return Release(
            version: tag.hasPrefix("v") ? String(tag.dropFirst()) : tag,
            notes: release.body ?? "",
            zipURL: zip.browser_download_url,
            signatureURL: sig.browser_download_url)
    }

    /// Descarga, comprueba la firma y descomprime junto a `target`. Devuelve la app nueva.
    static func download(_ release: Release, for target: URL) async throws -> URL {
        let (zipData, zipResponse) = try await URLSession.shared.data(for: request(release.zipURL))
        try checkStatus(zipResponse)
        let (sigData, sigResponse) = try await URLSession.shared.data(for: request(release.signatureURL))
        try checkStatus(sigResponse)

        let sigText = String(decoding: sigData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let signature = Data(base64Encoded: sigText),
              let keyData = Data(base64Encoded: publicKeyBase64),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              key.isValidSignature(signature, for: zipData)
        else { throw UpdateError.badSignature }

        // En el mismo volumen que la app instalada, para poder sustituirla de golpe.
        let fm = FileManager.default
        let dir = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask,
                             appropriateFor: target, create: true)
        let zipFile = dir.appendingPathComponent("Despierto.zip")
        try zipData.write(to: zipFile)
        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", zipFile.path, dir.path]
        try unzip.run()
        unzip.waitUntilExit()

        let app = dir.appendingPathComponent("Despierto.app")
        guard unzip.terminationStatus == 0,
              let bundle = Bundle(url: app),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              bundle.infoDictionary?["CFBundleShortVersionString"] as? String == release.version
        else { throw UpdateError.badBundle }
        return app
    }

    /// Sustituye la app instalada por la nueva.
    static func install(_ newApp: URL, replacing target: URL) throws {
        if target.path.contains("/AppTranslocation/") {
            throw UpdateError.cannotReplace("Move Despierto to the Applications folder, open it from there and try again.")
        }
        guard FileManager.default.isWritableFile(atPath: target.deletingLastPathComponent().path) else {
            throw UpdateError.cannotReplace("Despierto can't write to \(target.deletingLastPathComponent().path).")
        }
        _ = try FileManager.default.replaceItemAt(target, withItemAt: newApp)
    }

    /// Abre la app (ya actualizada) en cuanto este proceso termine, y sale.
    static func relaunch(_ app: URL) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = ["-c", "while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", app.path]
        try? helper.run()
        NSApp.terminate(nil)
    }
}
