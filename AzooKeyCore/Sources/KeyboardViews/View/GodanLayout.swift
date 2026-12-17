import CoreGraphics
import Foundation

enum GodanPage: Equatable {
    case kana, latin, numbers, symbols
}

struct GodanKey {
    let name: String
    let rect: CGRect
    let hints: [String]
    static let flicks: [String: [String]] = [
        // left, up, right, down
        "A":["","","","1"], "I":["","","","4"], "U":["","","","7"],
        "K":["","Q","G","2"], "H":["P","F","B","3"],
        "S":["","J","Z","5"], "M":["/","L","ー","6"],
        "T":["","C","D","8"], "Y":["(","X",")","9"],
        "N":["：","","・","0"], "R":["。","？","！","、"],
        "小":["゛","","゜",""], "W":["「","V","」",""]
    ]

    func resolve(_ dx: CGFloat, _ dy: CGFloat) -> String {
        guard !hints.isEmpty, max(abs(dx), abs(dy)) >= 14 else { return name }
        let index = abs(dx) > abs(dy) ? (dx < 0 ? 0 : 2) : (dy < 0 ? 1 : 3)
        return hints[index].isEmpty ? name : hints[index]
    }

    static func grid(_ page: GodanPage, _ size: CGSize) -> [Self] {
        var result = [Self]()
        func add(_ label: String, _ x: CGFloat, _ y: Int, _ w: CGFloat = 1, _ h: CGFloat = 1) {
            let unit: CGFloat = size.width / CGFloat(page == .kana ? 5 : 10)
            let row: CGFloat = size.height / CGFloat(page == .kana ? 5 : 4)
            let r = CGRect(x:x*unit, y:CGFloat(y)*row, width:w*unit, height:h*row)
            result.append(Self(name:label, rect:r, hints:page == .kana ? flicks[label] ?? [] : []))
        }
        if page == .kana {
            let rows = [["","A","K","H","⌫"],["◀","I","S","M","▶"],["?123","U","T","Y","空白"],
                        ["ABC","E","N","R","改行"],["","O","小","W",""]]
            for (y,row) in rows.enumerated() {
                for (x,label) in row.enumerated() where !label.isEmpty {
                    add(label,CGFloat(x),y,1,label == "改行" ? 2 : 1)
                }
            }
        } else {
            let rows: [String]
            switch page {
            case .latin: rows = ["qwertyuiop","asdfghjkl","zxcvbnm"]
            case .numbers: rows = ["1234567890","-/:;()$&@\"","・…?!'"]
            default: rows = ["[]{}#%^*+=","_\\|~<>€£¥•",".,?!'"]
            }
            for (y,row) in rows.enumerated() {
                let width: CGFloat = y == 2 ? 7 / CGFloat(row.count) : 1
                let offset: CGFloat = y == 2 ? 1.5 : (10 - CGFloat(row.count))/2
                for (i,c) in row.enumerated() { add(String(c),offset+CGFloat(i)*width,y,width) }
            }
            add(page == .latin ? "⇧" : (page == .numbers ? "#+=" : "123"),0,2,1.5)
            add("⌫",8.5,2,1.5)
            add("あ",0,3)
            add(page == .latin ? "123" : "A",1,3)
            add(",",2,3,1.1)
            add("space",3.1,3,4.3)
            add(".",7.4,3,1.1)
            add("↵",8.5,3,1.5)
        }
        return result
    }
}
