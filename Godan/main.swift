import CoreGraphics
import Foundation
let size = CGSize(width:390,height:215)
for page in [GodanPage.kana,.latin,.numbers,.symbols] {
    let keys = GodanKey.grid(page,size)
    for (i,k) in keys.enumerated() {
        precondition(k.rect.maxX <= size.width+0.01 && k.rect.maxY <= size.height+0.01)
        for other in keys.dropFirst(i+1) {
            let r = other.rect.intersection(k.rect)
            precondition(r.width * r.height < 0.01 || r.isNull)
        }
    }
    if page != .kana { precondition(keys.contains { $0.name == "space" && $0.rect.width > 160 }) }
}
let grid = GodanKey.grid(.kana,size)
precondition(grid.count == 22)
for y in [20,190] { precondition(!grid.contains { $0.rect.contains(CGPoint(x:30,y:y)) }) }
func key(_ name:String) -> GodanKey { grid.first { $0.name == name }! }
precondition(key("K").resolve(21,2) == "G")
precondition(key("H").resolve(-21,2) == "P")
precondition(key("R").resolve(0,18) == "、")
precondition(key("W").resolve(1,-18) == "V")
precondition(key("N").resolve(4,1) == "N")
print("Godan layout OK")
