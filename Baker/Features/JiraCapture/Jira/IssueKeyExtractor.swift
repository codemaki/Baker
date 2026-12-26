import Foundation

// MARK: - 프로토콜
/// 텍스트에서 Jira 이슈 키(`PROJ-1234` 형태)를 추출한다.
protocol IssueKeyExtracting {
    /// 중복을 제거한 모든 키 (등장 순서). Step 8의 다중 매치 선택 UI에서 사용.
    /// - Parameter allowedProjects: 인식할 프로젝트 키. 비어 있으면 흔한 기술 용어만 제외하고 모두 인식.
    func allMatches(in text: String, allowedProjects: Set<String>) -> [String]
}

extension IssueKeyExtracting {
    func allMatches(in text: String) -> [String] {
        allMatches(in: text, allowedProjects: [])
    }

    /// 첫 번째 매치를 반환. 없으면 nil.
    func firstMatch(in text: String) -> String? {
        allMatches(in: text).first
    }
}

// MARK: - 구현
/// 정규식 `(?<![A-Za-z0-9_])[A-Z][A-Z0-9]+-\d+(?![A-Za-z0-9_])` 기반 추출기.
///
/// 패턴 의도:
/// - 첫 글자: 대문자 알파벳 (소문자/숫자로 시작 차단)
/// - 두 번째 이후 1+자: 대문자 알파벳/숫자 (Jira 프로젝트 키는 보통 2자 이상)
/// - 하이픈 + 숫자 1자 이상
/// - 양 끝에 영문/숫자/밑줄이 붙으면 제외해 부분 매치 방지 (예: `xPROJ-12`, `PROJ-12a`)
/// - `\b`는 한글도 단어 문자로 취급해 `PROJ-123을`을 놓치므로 사용하지 않는다
final class IssueKeyExtractor: IssueKeyExtracting {

    private let regex: NSRegularExpression

    init() {
        // 패턴은 컴파일 타임에 검증된 상수.
        // try!: 잘못된 패턴이면 즉시 크래시가 정상 동작 (런타임 추출 시 silent fail보다 낫다).
        self.regex = try! NSRegularExpression(pattern: #"(?<![A-Za-z0-9_])[A-Z][A-Z0-9]+-\d+(?![A-Za-z0-9_])"#)
    }

    func allMatches(in text: String, allowedProjects: Set<String>) -> [String] {
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<String>()
        return regex.matches(in: text, range: range).compactMap {
            guard let range = Range($0.range, in: text) else { return nil }
            let key = String(text[range])
            let project = String(key.prefix { $0 != "-" })
            let isAllowed = allowedProjects.isEmpty
                ? !Self.commonNonProjects.contains(project)
                : allowedProjects.contains(project)
            guard isAllowed else { return nil }
            return seen.insert(key).inserted ? key : nil
        }
    }

    /// 이슈 키와 모양이 같은 흔한 표준/기술 용어 (`UTF-8`, `SHA-256` 등).
    /// 실제 프로젝트 키와 겹치면 설정에서 프로젝트 키를 지정해 인식시킬 수 있다.
    private static let commonNonProjects: Set<String> = [
        "UTF", "UCS", "ISO", "IEEE", "RFC", "CVE", "SHA", "MD", "AES", "RSA",
        "CRC", "HMAC", "TLS", "SSL", "COVID", "GPT"
    ]
}
