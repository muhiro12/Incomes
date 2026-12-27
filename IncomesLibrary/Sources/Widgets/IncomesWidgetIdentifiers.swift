/// Widget kinds used both for system registration and targeted timeline reloads.
public enum IncomesWidgetIdentifiers {
    #if DEBUG
    private static let prefix = "com.muhiro12.Incomes.Debug.Widgets"
    #else
    private static let prefix = "com.muhiro12.Incomes.Widgets"
    #endif

    /// Existing month-list widget registration.
    public static let month = "\(prefix).Month"
    /// Existing monthly net-income widget registration.
    public static let monthNetIncome = "\(prefix).MonthNetIncome"
    /// Existing upcoming-items widget registration.
    public static let upcoming = "\(prefix).Upcoming"
}
