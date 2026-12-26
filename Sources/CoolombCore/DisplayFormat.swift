import Foundation

/// Numbers as the person reads them, in their own locale.
public enum DisplayFormat {
    public static func number(_ value: Double, fractionDigits: Int = 0) -> String {
        value.formatted(.number.precision(.fractionLength(fractionDigits)))
    }

    /// - Parameter value: 0 to 100.
    public static func percent(_ value: Double, fractionDigits: Int = 0) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(fractionDigits)))
    }

    public static func celsius(_ value: Double, fractionDigits: Int = 1) -> String {
        number(value, fractionDigits: fractionDigits) + "°C"
    }
}
