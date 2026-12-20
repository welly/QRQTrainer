#if !os(WASI)
import Foundation // not on Wasm: the web build stays Foundation-free (see Text.swift)
#endif

/// One position in the alignment between what was sent and what was typed.
public enum AlignedChar: Equatable, Sendable {
    case match(Character)
    case substitution(sent: Character, received: Character)
    /// Sent but not typed.
    case missing(Character)
    /// Typed but not sent.
    case extra(Character)
}

public enum Scoring {
    /// Levenshtein distance between two strings.
    public static func editDistance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var prev = Array(0...b.count)
        var cur = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            cur[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &cur)
        }
        return prev[b.count]
    }

    /// Character alignment of `received` against `sent` (minimal edits), for highlighting mistakes.
    public static func align(sent: String, received: String) -> [AlignedChar] {
        let a = Array(sent), b = Array(received)
        let n = a.count, m = b.count
        var d = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
        for i in 0...n { d[i][0] = i }
        for j in 0...m { d[0][j] = j }
        if n > 0 && m > 0 {
            for i in 1...n {
                for j in 1...m {
                    let cost = a[i - 1] == b[j - 1] ? 0 : 1
                    d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                }
            }
        }
        var out: [AlignedChar] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            if i > 0, j > 0, d[i][j] == d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1) {
                out.append(a[i - 1] == b[j - 1] ? .match(a[i - 1]) : .substitution(sent: a[i - 1], received: b[j - 1]))
                i -= 1; j -= 1
            } else if i > 0, d[i][j] == d[i - 1][j] + 1 {
                out.append(.missing(a[i - 1]))
                i -= 1
            } else {
                out.append(.extra(b[j - 1]))
                j -= 1
            }
        }
        return out.reversed()
    }

    /// Share of the points lost per second of response time.
    public static let responsePenaltyPerSecond = 0.03
    /// However slow the response, a correct copy keeps at least this share of its points.
    public static let minimumResponseFactor = 0.5

    /// Points a perfect, instant copy would earn. Grows with the item's Morse length (in dit units) and with speed,
    /// so long, dense items copied fast are worth the most.
    public static func maxPoints(sent: String, cpm: Double) -> Int {
        Int((Double(Morse.units(of: sent)) * cpm / 100).rounded())
    }

    /// Share of an item's points each repeat takes away: one repeat keeps 75%, two 50%, three 25%, four none.
    public static let repeatPenalty = 0.25

    public static func repeatFactor(_ repeats: Int) -> Double {
        max(0, 1 - repeatPenalty * Double(max(0, repeats)))
    }

    /// Typing time allowed for each character of the item before it counts as thinking time.
    public static let typingAllowancePerCharacter = 0.4

    /// The seconds that count against the score: the reaction (from the end of the sound to the first key) plus any
    /// typing beyond `typingAllowancePerCharacter` for each character, so a long item isn't penalised for taking longer
    /// to type, but pressing one key quickly and then thinking doesn't help. Times are seconds from the start of the
    /// first tone. Without a first-key time (older attempts) it's the time from the end of the sound to Return.
    /// Nil when the answer wasn't timed.
    public static func slowSeconds(length: Int, soundDuration: Double, firstKeyTime: Double?, responseTime: Double?) -> Double? {
        guard let responseTime else { return nil }
        guard let firstKeyTime else { return max(0, responseTime - soundDuration) }
        let reaction = max(0, firstKeyTime - soundDuration)
        let typing = max(0, responseTime - max(firstKeyTime, soundDuration))
        return reaction + max(0, typing - typingAllowancePerCharacter * Double(length))
    }

    /// Multiplier for the slow seconds (`slowSeconds`): 3% less per second, never below half.
    public static func responseFactor(seconds: Double?) -> Double {
        guard let seconds else { return 1 }
        return max(minimumResponseFactor, 1 - responsePenaltyPerSecond * max(0, seconds))
    }

    /// Points for one item.
    ///
    /// Each wrong character costs its share of the maximum (1 / length: a five-character group keeps 80% with one
    /// error, 60% with two), each repeat a quarter (`repeatFactor`), and slowness a little more (`responseFactor` of
    /// `slowSeconds`, nil when untimed). Any error still counts as a miss for the speed and the correct count
    /// (`CallResult.isCorrect`).
    ///
    /// Points are stored when an item is answered, so older attempts keep the points they scored under the rules of
    /// the time: until 2026-11-24 each error cost 2 / length; until 2026-12-20 a repeated item scored nothing and the
    /// time penalty counted all the time from the end of the sound to Return.
    public static func points(sent: String, received: String, cpm: Double, repeats: Int = 0, slowSeconds: Double? = nil) -> Int {
        let errors = editDistance(sent, received)
        let accuracy = max(0, 1 - Double(errors) / Double(max(sent.count, 1)))
        let base = Double(Morse.units(of: sent)) * cpm / 100
        return Int((base * accuracy * repeatFactor(repeats) * responseFactor(seconds: slowSeconds)).rounded())
    }
}
