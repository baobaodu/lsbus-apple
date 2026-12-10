import CryptoKit
import Foundation

enum BusCrypto {
    static let fetchKey = "f7b2914081174a55bf563056fb25d3ae"

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMddHHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return formatter
    }()

    struct SignPart: Sendable {
        let timestamp: String
        let random: Int
        let signKey: String
    }

    /// Generates `timestamp` (`yyyyMMddHHmmss`), 3-digit `random` (`100...999`),
    /// and HMAC-SHA256 `signKey` over `timestamp + random`.
    static func makeSignPart(date: Date = Date(), random: Int? = nil) -> SignPart {
        let timestamp = formatTimestamp(date)
        let rnd = random ?? Int.random(in: 100...999)
        let signKey = hmacSHA256Hex(key: fetchKey, message: "\(timestamp)\(rnd)")
        return SignPart(timestamp: timestamp, random: rnd, signKey: signKey)
    }

    static func formatTimestamp(_ date: Date) -> String {
        timestampFormatter.string(from: date)
    }

    static func hmacSHA256Hex(key: String, message: String) -> String {
        let symmetricKey = SymmetricKey(data: Data(key.utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: symmetricKey)
        return mac.map { String(format: "%02x", $0) }.joined()
    }

    /// Mirrors `encryptCode(code)` in the web version:
    /// `num = d - w` (where `w` is 0=Sunday..6=Saturday, `d` is day of month),
    /// if `num <= 10` then `num += 7`, then shift each UTF-16 code unit by `num`.
    static func encryptCode(
        _ code: String,
        date: Date = Date(),
        calendar: Calendar = {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            return cal
        }()
    ) -> String {
        let weekday = calendar.component(.weekday, from: date) - 1 // 0 = Sunday .. 6 = Saturday
        let day = calendar.component(.day, from: date)
        var offset = day - weekday
        if offset <= 10 {
            offset += 7
        }

        let shiftedUnits = code.utf16.map { unit -> UInt16 in
            UInt16(Int(unit) + offset)
        }
        return String(utf16CodeUnits: shiftedUnits, count: shiftedUnits.count)
    }
}
