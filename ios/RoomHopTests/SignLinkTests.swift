import XCTest
@testable import RoomHop

final class SignLinkTests: XCTestCase {
    private func page(_ text: String) -> String? { SignLink(text)?.pageURL.absoluteString }

    func testRoomLinkOpensTheBundledPageAtThatRoom() {
        XCTAssertEqual(page("https://example.org/roomhop/#here-wb"), "roomhop://app/index.html?admin#here-wb")
    }

    func testFeedLinkKeepsItsParametersStillEncoded() {
        XCTAssertEqual(
            page("https://example.org/?feed=https%3A%2F%2Fa.example%2Fs.json%3Fx%3D1%26y%3D2&tz=Europe%2FParis#here-Main%20Hall"),
            "roomhop://app/index.html?admin&feed=https%3A%2F%2Fa.example%2Fs.json%3Fx%3D1%26y%3D2&tz=Europe%2FParis#here-Main%20Hall"
        )
    }

    func testUndocumentedParametersAndFragmentsAreDropped() {
        XCTAssertEqual(page("https://example.org/?feed=f&evil=1#other"), "roomhop://app/index.html?admin&feed=f")
    }

    func testSurroundingWhitespaceIsIgnored() {
        XCTAssertNotNil(page("  https://example.org/#here-wb\n"))
    }

    func testOtherTextIsRejected() {
        for text in ["", "Workshop B", "https://example.org/", "https://example.org/?venue=v", "javascript:alert(1)#here-wb", "roomhop://app/#here-wb"] {
            XCTAssertNil(page(text), text)
        }
    }
}
