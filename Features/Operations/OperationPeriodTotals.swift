import Foundation

struct OperationPeriodTotals {
    let debit: Decimal
    let credit: Decimal
    let savings: Decimal

    init(operations: [Operation]) {
        let regular = operations.filter { $0.isSavings == false }
        debit = regular.reduce(0) { $0 + ($1.debit ?? 0) }
        credit = regular.reduce(0) { $0 + ($1.credit ?? 0) }
        savings = operations.filter(\.isSavings).reduce(0) { $0 - $1.amount }
    }
}
