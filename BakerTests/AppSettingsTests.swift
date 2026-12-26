import AppKit
import XCTest

final class AppSettingsTests: XCTestCase {

    private let suiteName = "com.baker.BakerTests.AppSettings"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func test_baseURL_기본값은_비어있음() {
        XCTAssertEqual(AppSettings(defaults: defaults).baseURL, "")
    }

    func test_baseURL_저장값_트리밍() {
        defaults.set("  https://example.com/browse/ ", forKey: AppSettingsKeys.baseURL)
        XCTAssertEqual(AppSettings(defaults: defaults).baseURL, "https://example.com/browse/")
    }

    func test_projectKeys_구분자와_대소문자_정리() {
        XCTAssertEqual(AppSettings(defaults: defaults).projectKeys, [])
        defaults.set(" proj, ABC2 ;xyz,, ", forKey: AppSettingsKeys.projectKeys)
        XCTAssertEqual(AppSettings(defaults: defaults).projectKeys, ["PROJ", "ABC2", "XYZ"])
    }

    func test_ocrLanguages_한국어가_영어보다_먼저() {
        defaults.set(true, forKey: AppSettingsKeys.ocrLanguageEnglish)
        defaults.set(true, forKey: AppSettingsKeys.ocrLanguageKorean)
        XCTAssertEqual(AppSettings(defaults: defaults).ocrLanguages, ["ko-KR", "en-US"])
    }

    /// 실제 Vision으로 설정 → OCR → 키 추출을 잇는 회귀 테스트.
    func test_한영_혼합_이미지에서_키_추출() async throws {
        defaults.set(true, forKey: AppSettingsKeys.ocrLanguageEnglish)
        defaults.set(true, forKey: AppSettingsKeys.ocrLanguageKorean)
        let text = try await VisionTextRecognitionService().recognize(
            image: try Self.image(of: "PROJ-123을 확인해 주세요"),
            languages: AppSettings(defaults: defaults).ocrLanguages
        )
        XCTAssertEqual(IssueKeyExtractor().allMatches(in: text), ["PROJ-123"], text)
    }

    private static func image(of text: String) throws -> CGImage {
        let size = NSSize(width: 1000, height: 120)
        let rep = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        (text as NSString).draw(at: NSPoint(x: 20, y: 40), withAttributes: [
            .font: NSFont.systemFont(ofSize: 32), .foregroundColor: NSColor.black
        ])
        return try XCTUnwrap(rep.cgImage)
    }
}
