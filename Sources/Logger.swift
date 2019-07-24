import Foundation
import RxSwift
import RxCocoa
import class Foundation.URLSession

class Logger {
    public static func log(_ tag: String, _ text: String){
        print("[" + tag + "] " + text);
    }
}
