import MHPlatformCore

/// Builds the shared deep-link codec used by Incomes routes.
public enum IncomesDeepLinkCodec {
    /// Codec for the published Incomes URL contract.
    public static let shared = make()

    #if DEBUG
    /// Development links stay within the separately installed app.
    public static let app = MHDeepLinkCodec<IncomesRoute>(
        configuration: .init(
            customScheme: "incomes-debug",
            preferredUniversalLinkHost: "",
            allowedUniversalLinkHosts: [],
            universalLinkPathPrefix: "",
            preferredTransport: .customScheme
        )
    )
    #else
    /// The released app accepts both published transports.
    public static let app = shared
    #endif

    /// Creates a codec configured for Incomes deep-link transports.
    public static func make(
        host: String = IncomesRouteURLDefaults.universalLinkHost,
        appPathPrefix: String = IncomesRouteURLDefaults.universalLinkPathPrefix,
        preferredTransport: MHDeepLinkTransport = .universalLink
    ) -> MHDeepLinkCodec<IncomesRoute> {
        make(
            host: host,
            allowedUniversalLinkHosts: [host],
            appPathPrefix: appPathPrefix,
            preferredTransport: preferredTransport
        )
    }

    /// Creates a codec configured for specific accepted universal-link hosts.
    public static func make(
        host: String,
        allowedUniversalLinkHosts: Set<String>,
        appPathPrefix: String = IncomesRouteURLDefaults.universalLinkPathPrefix,
        preferredTransport: MHDeepLinkTransport = .universalLink
    ) -> MHDeepLinkCodec<IncomesRoute> {
        .init(
            configuration: .init(
                customScheme: IncomesRouteURLDefaults.customScheme,
                preferredUniversalLinkHost: host,
                allowedUniversalLinkHosts: allowedUniversalLinkHosts,
                universalLinkPathPrefix: appPathPrefix,
                preferredTransport: preferredTransport
            )
        )
    }

    /// Creates a codec using the default preferred host with specific accepted hosts.
    public static func make(
        allowedUniversalLinkHosts: Set<String>,
        appPathPrefix: String = IncomesRouteURLDefaults.universalLinkPathPrefix,
        preferredTransport: MHDeepLinkTransport = .universalLink
    ) -> MHDeepLinkCodec<IncomesRoute> {
        make(
            host: IncomesRouteURLDefaults.universalLinkHost,
            allowedUniversalLinkHosts: allowedUniversalLinkHosts,
            appPathPrefix: appPathPrefix,
            preferredTransport: preferredTransport
        )
    }
}
