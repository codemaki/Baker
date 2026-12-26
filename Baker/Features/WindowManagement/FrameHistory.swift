import CoreGraphics

/// 창별로 "Baker가 옮기기 전" 프레임을 기억한다.
///
/// 단축키를 연달아 눌러도 원래 프레임을 유지하고, 사용자가 창을 직접 움직였으면
/// 그 위치를 새 원본으로 삼는다. 닫힌 창의 기록이 쌓이지 않도록 개수를 제한한다.
struct FrameHistory<Key: Hashable> {

    private struct Entry {
        var original: CGRect
        /// Baker가 마지막으로 적용한 프레임 (요청값과, 앱이 실제로 받아들인 값).
        var applied: [CGRect] = []
    }

    private let limit: Int
    private var entries: [Key: Entry] = [:]
    /// 오래전에 사용한 창부터 정렬된 키.
    private var order: [Key] = []

    init(limit: Int = 50) {
        self.limit = limit
    }

    var count: Int { entries.count }

    /// 창을 옮기기 직전에 호출한다.
    mutating func willMove(_ key: Key, from current: CGRect) {
        let isWhereWeLeftIt = entries[key]?.applied.contains { Self.isClose($0, current) } ?? false
        if !isWhereWeLeftIt {
            entries[key] = Entry(original: current)
        }
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > limit {
            entries[order.removeFirst()] = nil
        }
    }

    /// 창을 옮긴 직후에 호출한다.
    mutating func didMove(_ key: Key, to frames: [CGRect]) {
        entries[key]?.applied = frames
    }

    /// 원래 프레임을 꺼내고 기록을 지운다.
    mutating func takeOriginal(for key: Key) -> CGRect? {
        order.removeAll { $0 == key }
        return entries.removeValue(forKey: key)?.original
    }

    /// 앱이 좌표를 반올림할 수 있어 약간의 오차를 허용한다.
    private static func isClose(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2
            && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }
}
