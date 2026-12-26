import Foundation

// MARK: - 에러
enum URLBuilderError: Error, Equatable {
    case emptyBaseURL
    case invalidBaseURL
    case emptyIssueKey
}

extension URLBuilderError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .emptyBaseURL: return "Jira Base URL이 비어 있습니다. 설정에서 입력해주세요."
        case .invalidBaseURL: return "Jira Base URL이 올바르지 않습니다. http:// 또는 https://로 시작하는 주소인지 설정에서 확인해주세요."
        case .emptyIssueKey: return "이슈 키가 비어 있습니다."
        }
    }
}

// MARK: - 프로토콜
/// Jira 이슈 페이지 URL을 생성한다.
///
/// 경로 구성 방침: 라이브러리는 경로 세그먼트를 임의로 추가하지 않는다.
/// 사용자가 baseURL에 원하는 전체 prefix를 적고(예: `https://your-jira.example.com/browse/`),
/// 빌더는 거기에 issueKey만 이어 붙인다. 끝 슬래시는 자동 정규화하여 중복을 방지.
///
/// 예시:
/// - `"https://x.com/browse/"` + `"PROJ-1"` → `"https://x.com/browse/PROJ-1"`
/// - `"https://x.com/browse"`  + `"PROJ-1"` → `"https://x.com/browse/PROJ-1"`
/// - `"https://x.com/"`        + `"PROJ-1"` → `"https://x.com/PROJ-1"`
protocol URLBuilding {
    /// 위 규칙으로 합성된 URL을 반환.
    /// - Throws: `URLBuilderError` (빈 입력, 잘못된 baseURL).
    func issueURL(baseURL: String, issueKey: String) throws -> URL
}

// MARK: - 구현
final class URLBuilder: URLBuilding {

    func issueURL(baseURL: String, issueKey: String) throws -> URL {

        // 공백 트리밍 후 빈 값 차단.
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw URLBuilderError.emptyBaseURL }

        guard !issueKey.isEmpty else { throw URLBuilderError.emptyIssueKey }

        guard var components = URLComponents(string: trimmed),
              let scheme = components.scheme, ["http", "https"].contains(scheme.lowercased()),
              let host = components.host, !host.isEmpty else {
            throw URLBuilderError.invalidBaseURL
        }

        // Append to the path, preserving any query and fragment from the base URL.
        var path = components.percentEncodedPath
        while path.hasSuffix("/") { path.removeLast() }
        var keyComponent = URLComponents()
        keyComponent.path = issueKey
        components.percentEncodedPath = "\(path)/\(keyComponent.percentEncodedPath)"

        guard let url = components.url else { throw URLBuilderError.invalidBaseURL }
        return url
    }
}
