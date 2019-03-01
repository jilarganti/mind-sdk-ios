import Foundation

public struct Message {
    let conference: Conference;
    let id: String;
    let sentTo: String;
    let text: String;
    let persistent: Bool;
}
