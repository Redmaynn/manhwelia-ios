import Foundation
import Security

struct NativeSessionCookie: Codable {
    let token: String
    let expires: Date
    var valid: Bool { token.range(of: "^[a-f0-9]{64}$",options:.regularExpression) != nil && expires > Date() }
}

enum SessionVault {
    private static let service = "com.manhwelia.reader.session"
    private static var query: [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"web-session"]
    }
    static func load() -> NativeSessionCookie? {
        var q=query;q[kSecReturnData as String]=true;q[kSecMatchLimit as String]=kSecMatchLimitOne
        var result:CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&result)==errSecSuccess,let data=result as? Data,
              let cookie=try? JSONDecoder().decode(NativeSessionCookie.self,from:data),cookie.valid else{return nil}
        return cookie
    }
    static func save(_ cookie:NativeSessionCookie) {
        guard cookie.valid,let data=try? JSONEncoder().encode(cookie) else{return}
        let attrs:[String:Any]=[kSecValueData as String:data,kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let status=SecItemUpdate(query as CFDictionary,attrs as CFDictionary)
        if status==errSecItemNotFound {var q=query;attrs.forEach{q[$0.key]=$0.value};SecItemAdd(q as CFDictionary,nil)}
    }
    static func clear(){SecItemDelete(query as CFDictionary)}
}
