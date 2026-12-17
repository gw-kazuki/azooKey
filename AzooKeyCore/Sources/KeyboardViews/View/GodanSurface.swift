import CustardKit
import SwiftUI
import UIKit

struct GodanSurface: View {
    let initial: GodanPage
    @EnvironmentObject private var states: VariableStates
    @Environment(\.userActionManager) private var manager

    var body: some View {
        let design = TabDependentDesign(width: 5, height: 5, interfaceSize: states.interfaceSize, layoutContext: states.layoutContext)
        let composing = if case .complete = states.enterKeyState { true } else { false }
        GodanBridge(page: initial, composing: composing) { actions in
            manager.registerActions(actions, variableStates: states)
        }.frame(width: design.keysWidth, height: design.keysHeight)
    }
}

private struct GodanBridge: UIViewRepresentable {
    let page: GodanPage
    let composing: Bool
    let send: ([ActionType]) -> Void

    func makeUIView(context: Context) -> GodanPad { GodanPad(frame: .zero) }
    func updateUIView(_ pad: GodanPad, context: Context) {
        if pad.page != page { pad.reset(); pad.page = page }
        pad.composing = composing
        pad.send = send
        pad.setNeedsDisplay()
    }
}

@MainActor private final class GodanPad: UIView {
    var send: ([ActionType]) -> Void = { _ in }
    var page = GodanPage.kana
    var composing = false
    private var shifted = false
    private var trackingSpace = false
    private final class Press {
        let id: ObjectIdentifier
        let key: GodanKey
        let start: CGPoint
        var point: CGPoint
        var ended = false
        var consumed = false
        var timer: Task<Void, Never>?
        init(_ touch: UITouch, _ key: GodanKey, _ point: CGPoint) {
            id = ObjectIdentifier(touch)
            self.key = key
            start = point
            self.point = point
        }
    }
    private var pending = [Press]()
    private var keys: [GodanKey] { GodanKey.grid(page, bounds.size) }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        contentMode = .redraw
        backgroundColor = .init(white: 0.13, alpha: 1)
    }
    required init?(coder: NSCoder) { nil }

    func reset() {
        for p in pending { p.timer?.cancel() }
        pending.removeAll()
        trackingSpace = false
        shifted = false
        setNeedsDisplay()
    }
    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil { reset() }
        super.willMove(toWindow: newWindow)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let pos = touch.location(in: self)
            guard !trackingSpace, let key = keys.first(where: { $0.rect.contains(pos) }) else { continue }
            let p = Press(touch, key, pos)
            pending.append(p)
            if ["space","⌫","◀","▶"].contains(key.name) {
                p.timer = Task { @MainActor [weak self, weak p] in
                    do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                    guard let p, !p.ended, self?.pending.first === p else { return }
                    if key.name == "space" {
                        guard self?.pending.count == 1 else { return }
                        p.consumed = true
                        self?.trackingSpace = true
                        self?.setNeedsDisplay()
                    } else {
                        p.consumed = true
                        while !Task.isCancelled && !p.ended && self != nil {
                            self?.emit(key.name)
                            do { try await Task.sleep(for: .milliseconds(75)) } catch { return }
                        }
                    }
                }
            }
        }
        setNeedsDisplay()
    }

    private func update(_ touch: UITouch, end: Bool) {
        guard let p = pending.first(where: { !$0.ended && $0.id == ObjectIdentifier(touch) }) else { return }
        let point = touch.location(in: self)
        if trackingSpace && p.key.name == "space" {
            let steps = Int((point.x - p.point.x) / 9)
            if steps != 0 {
                send([.moveCursor(steps)])
                p.point.x += 9 * CGFloat(steps)
            }
        } else { p.point = point }
        if end { p.ended = true; p.timer?.cancel() }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { update(t, end:false) }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            if let p = pending.first(where: { !$0.ended && $0.id == ObjectIdentifier(t) }) {
                p.timer?.cancel()
                p.ended = true
                p.consumed = true
            }
        }
        drain()
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { update(t, end:true) }
        drain()
    }
    private func drain() {
        while let p = pending.first, p.ended {
            pending.removeFirst()
            if p.key.name == "space" { trackingSpace = false }
            if p.consumed { continue }
            let dx = p.point.x - p.start.x, dy = p.point.y - p.start.y
            if p.key.hints.isEmpty && !p.key.rect.insetBy(dx:-10, dy:-10).contains(p.point) { continue }
            emit(p.key.resolve(dx,dy))
        }
        setNeedsDisplay()
    }
    private func change(_ action: ActionType) {
        reset()
        send(composing ? [.enter, action] : [action])
    }
    private func emit(_ key: String) {
        switch key {
        case "あ": change(.moveTab(.system(.qwerty_japanese)))
        case "ABC": change(.moveTab(.system(.qwerty_english)))
        case "A" where page != .kana: change(.moveTab(.system(.qwerty_english)))
        case "?123","123": change(.moveTab(.system(.qwerty_numbers)))
        case "#+=": change(.moveTab(.system(.qwerty_symbols)))
        case "⇧": shifted.toggle()
        case "⌫": send([.delete(1)])
        case "◀": send([.moveCursor(-1)])
        case "▶": send([.moveCursor(1)])
        case "小": send([.changeCharacterType(.default)])
        case "゛": send([.changeCharacterType(.init(type:.dakuten))])
        case "゜": send([.changeCharacterType(.init(type:.handakuten))])
        case "空白" where composing: send([.selectCandidate(.offset(1))])
        case "空白","space": send([.input(" ", simplyInsert:true)])
        case "改行","↵": send([composing ? .enter : .input("\n")])
        default:
            if page == .kana { send([.input(key.lowercased())]) }
            else {
                send([.input(shifted ? key.uppercased() : key, simplyInsert:true)])
                shifted = false
            }
        }
    }

    override func draw(_ rect: CGRect) {
        func label(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
            let attrs: [NSAttributedString.Key:Any] = [.font:UIFont.systemFont(ofSize:size), .foregroundColor:UIColor.white]
            let box = (s as NSString).size(withAttributes:attrs)
            (s as NSString).draw(at: CGPoint(x:x-box.width/2,y:y-box.height/2),withAttributes:attrs)
        }
        for k in keys {
            let r = k.rect, jp = page == .kana
            let lit = pending.contains { !$0.ended && $0.key.rect == r } || (k.name == "⇧" && shifted)
            UIColor(white:lit ? 0.45 : (jp ? 0.175 : 0.26),alpha:1).setFill()
            UIBezierPath(roundedRect:r.insetBy(dx:jp ? 0.3 : 2,dy:jp ? 0.3 : 4),cornerRadius:jp ? 0 : 6).fill()
            if trackingSpace { continue }
            var s = k.name
            if composing && s == "改行" { s = "確定" }
            if composing && s == "空白" { s = "変換" }
            if shifted { s = s.uppercased() }
            label(s,r.midX,r.midY,min(s.count > 1 ? 15 : 20, r.width * 1.48 / CGFloat(s.count),r.height*0.48))
            let offsets: [(CGFloat,CGFloat)] = [(-0.24,0),(0,-0.33),(0.24,0),(0,0.33)]
            for (i,h) in k.hints.enumerated() where !h.isEmpty {
                label(h,r.midX+offsets[i].0*r.width,r.midY+offsets[i].1*r.height,min(9,r.height*0.19))
            }
        }
    }
}
