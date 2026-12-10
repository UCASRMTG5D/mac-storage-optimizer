import Foundation
import CryptoKit

enum MD5Hex {
    static func digest(_ data: Data) -> String {
        Insecure.MD5.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
