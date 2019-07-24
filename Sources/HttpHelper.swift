import Foundation
import RxSwift
import RxCocoa
import class Foundation.URLSession

class HttpHelper {

    static func doPost(url: String, token: String, requestBody: [String: Any]) -> Observable<[String: Any]> {

        var request = URLRequest(url: URL(string: url)!)
        request.addValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.httpMethod = "POST";

        request.httpBody = try! JSONSerialization.data(withJSONObject: requestBody)

        do {
            try print(String.init(data: JSONSerialization.data(withJSONObject: requestBody), encoding: .utf8))
        } catch {
        }


        return URLSession.shared.rx.json(request: request).map { any -> [String: Any] in
            any as! [String: Any]
        };
    }
}
