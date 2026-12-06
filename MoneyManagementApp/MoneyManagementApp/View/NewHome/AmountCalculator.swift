
// MARK: - 電卓キー
enum CalcOperator {
    case plus, minus, multiply, divide
}

/// 電卓の途中経過。金額(priceText)には、いま見せたい数を常に反映する。
struct AmountCalculator {
    var base = 0
    var op: CalcOperator?
    var operand = 0
    
    static let maxValue = 999_999_999
    
    /// 入力の途中(数か演算子)があるか
    var hasInput: Bool { operand != 0 || op != nil }
    
    /// 「＝」を押していない計算(演算子を押したまま)があるか
    var isPending: Bool { op != nil }
    
    /// いま金額に出す数。演算子を押した直後は元の数、数を入力し始めたらその数
    var shown: Int {
        if op != nil && operand == 0 { return base }
        return operand
    }
    
    /// ＝を押したときの結果(マイナスにはならず、0で止める)
    var result: Int {
        switch op {
        case .plus: return min(base + operand, Self.maxValue)
        case .minus: return max(base - operand, 0)
        case .multiply:
            // 数を入力していない(0のまま)ときは、元の数のまま
            return operand == 0 ? base : min(base * operand, Self.maxValue)
        case .divide:
            // 0では割れないので、元の数のまま。割り切れないときは小数点以下を切り捨てる
            return operand == 0 ? base : base / operand
        case nil: return operand
        }
    }
    
    mutating func tapDigit(_ digit: Int) {
        let next = operand * 10 + digit
        guard next <= Self.maxValue else { return }
        operand = next
    }
    
    mutating func tapDoubleZero() {
        let next = operand * 100
        guard next <= Self.maxValue else { return }
        operand = next
    }
    
    /// currentAmount: いま金額に表示されている数
    mutating func tapOperator(_ target: CalcOperator, currentAmount: Int) {
        if op != nil && operand == 0 {
            if op == target {
                // 同じ演算子を押し直したら、キャンセルして元の数に戻る
                operand = base
                base = 0
                op = nil
            } else {
                op = target                  // 別の演算子なら切り替える
            }
            return
        }
        if op != nil {
            base = result                    // 100 + 50 のあとに − を押したら、先に150にする
        } else if operand != 0 {
            base = operand
        } else {
            base = currentAmount             // 何も入力していなければ、いまの金額から続ける
        }
        op = target
        operand = 0
    }
    
    /// 金額に出ている数を1文字消す
    mutating func tapBackspace(currentAmount: Int) {
        if op != nil && operand == 0 {
            // 演算子を取り消して、元の数に戻る(消すのは次に押したとき)
            operand = base
            base = 0
            op = nil
        } else if op == nil && operand == 0 {
            // 入力の途中でなければ、いまの金額を1文字消す
            operand = currentAmount / 10
        } else {
            operand /= 10
        }
    }
}

