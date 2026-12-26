import XCTest

final class IssueKeyExtractorTests: XCTestCase {

    private let sut = IssueKeyExtractor()

    // MARK: 오탐 방지

    func test_흔한_기술용어_제외() {
        XCTAssertEqual(sut.allMatches(in: "UTF-8 SHA-256 ISO-8601 CVE-2024-1234 PROJ-123"), ["PROJ-123"])
        XCTAssertNil(sut.firstMatch(in: "UTF-8"))
    }

    func test_지정한_프로젝트만_인식() {
        XCTAssertEqual(sut.allMatches(in: "ABC-1 PROJ-2 XYZ-3", allowedProjects: ["PROJ"]), ["PROJ-2"])
    }

    func test_지정한_프로젝트는_기술용어와_같아도_인식() {
        XCTAssertEqual(sut.allMatches(in: "UTF-8 SHA-256", allowedProjects: ["SHA"]), ["SHA-256"])
    }

    // MARK: 한글 인접

    func test_한글이_붙은_키_매치() {
        for text in ["PROJ-123을 확인", "PROJ-123에서", "이슈PROJ-123", "이슈PROJ-123을"] {
            XCTAssertEqual(sut.firstMatch(in: text), "PROJ-123", text)
            XCTAssertEqual(sut.allMatches(in: text), ["PROJ-123"], text)
        }
    }

    func test_영숫자나_밑줄이_붙은_키_무시() {
        for text in ["xPROJ-12", "_PROJ-12", "PROJ-12a", "PROJ-12_"] {
            XCTAssertEqual(sut.allMatches(in: text), [], text)
        }
    }

    // MARK: firstMatch

    func test_firstMatch_정상_매치() {
        XCTAssertEqual(sut.firstMatch(in: "버그 리포트 PROJ-123 확인 부탁"), "PROJ-123")
    }

    func test_firstMatch_다중매치_첫번째() {
        XCTAssertEqual(sut.firstMatch(in: "PROJ-1 ABC-22 XYZ-333"), "PROJ-1")
    }

    func test_firstMatch_매치_없음() {
        XCTAssertNil(sut.firstMatch(in: "hello world"))
    }

    func test_firstMatch_소문자_무시() {
        XCTAssertNil(sut.firstMatch(in: "proj-123"))
    }

    func test_firstMatch_숫자시작_프로젝트키_무시() {
        XCTAssertNil(sut.firstMatch(in: "123-456"))
    }

    func test_firstMatch_빈_문자열() {
        XCTAssertNil(sut.firstMatch(in: ""))
    }

    func test_firstMatch_단일문자_프로젝트키_무시() {
        // 정규식이 [A-Z][A-Z0-9]+를 요구하므로 최소 2자 필요.
        XCTAssertNil(sut.firstMatch(in: "A-1"))
    }

    func test_firstMatch_프로젝트키에_숫자포함() {
        // 두 번째 글자 이후엔 숫자도 허용.
        XCTAssertEqual(sut.firstMatch(in: "ABC2-99"), "ABC2-99")
    }

    func test_firstMatch_단어경계_보호() {
        // 단어 경계 \b 덕분에 부분 매치되지 않음.
        XCTAssertEqual(sut.firstMatch(in: "MYPROJ-12 같은 텍스트"), "MYPROJ-12")
    }

    // MARK: allMatches

    func test_allMatches_여러개() {
        XCTAssertEqual(
            sut.allMatches(in: "PROJ-1 ABC-22 XYZ-333"),
            ["PROJ-1", "ABC-22", "XYZ-333"]
        )
    }

    func test_allMatches_없음() {
        XCTAssertEqual(sut.allMatches(in: "no match here"), [])
    }

    func test_allMatches_혼재() {
        // 잘못된 형식(소문자/숫자시작)은 제외.
        XCTAssertEqual(
            sut.allMatches(in: "PROJ-1 proj-2 123-4 XYZ-5"),
            ["PROJ-1", "XYZ-5"]
        )
    }
    func test_allMatches_deduplicatesInFirstAppearanceOrder() {
        XCTAssertEqual(sut.allMatches(in: "XYZ-2 PROJ-1 XYZ-2 PROJ-1 ABC-3"), ["XYZ-2", "PROJ-1", "ABC-3"])
    }

    func test_repeatedKeysDoNotCrowdOutOtherPickerChoices() {
        let text = Array(repeating: "PROJ-1", count: 8).joined(separator: " ") + " PROJ-2"
        XCTAssertEqual(sut.allMatches(in: text), ["PROJ-1", "PROJ-2"])
    }
}
