import Foundation

final class UsageAPI {
    static let shared = UsageAPI()

    private let baseURL: URL
    private let session: URLSession

    init(baseURL: URL = URL(string: ProcessInfo.processInfo.environment["CLAUDE_USAGE_API"]
                           ?? "http://127.0.0.1:7424")!) {
        self.baseURL = baseURL
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func fetchUsage() async -> Result<Usage, Error> {
        await request(path: "/usage", method: "GET")
    }

    func refreshUsage() async -> Result<Usage, Error> {
        await request(path: "/refresh", method: "POST")
    }

    private func request(path: String, method: String) async -> Result<Usage, Error> {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = method
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                return .failure(APIError.badResponse)
            }
            if !(200..<300).contains(http.statusCode) {
                return .failure(APIError.http(http.statusCode))
            }
            let usage = try JSONDecoder().decode(Usage.self, from: data)
            return .success(usage)
        } catch {
            return .failure(error)
        }
    }
}

enum APIError: LocalizedError {
    case badResponse
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .badResponse: return "Bad response from local API"
        case .http(let code): return "API responded with HTTP \(code)"
        }
    }
}
