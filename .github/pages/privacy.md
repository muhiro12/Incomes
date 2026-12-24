# Privacy Policy

Effective December 24, 2026.

Incomes is a personal budget app provided by Hiromu Nakano. This policy
describes how Incomes handles your information.

## Information stored by Incomes

Budget records, tags, calculated balances, preferences, and app-maintenance
state are stored locally using SwiftData and UserDefaults. Incomes does not
operate an account system or app backend that receives this content.

## Optional private iCloud sync

Premium users can choose to enable iCloud sync. When enabled, the app syncs its
SwiftData database through a private CloudKit database associated with the
user's Apple Account. Incomes does not copy these records to a
developer-operated server. Apple processes iCloud data under the
[Apple Privacy Policy](https://www.apple.com/legal/privacy/).

## Receipt capture and on-device intelligence

When a user chooses the camera or a photo, Incomes uses Apple's VisionKit to
recognize text. On supported devices, the recognized text and budget data can
also be processed by Apple's on-device Foundation Models to suggest form values
or generate a monthly summary.

Incomes does not send receipt images, recognized text, budget records, prompts,
or generated summaries to a developer-operated AI service.

## Optional connections to other apps

When you run an Incomes action in Shortcuts, the shortcut can use the results
in later steps. Check the actions in a shortcut before running it with your
financial records.

Starting with Incomes 6.7, you can connect a Model Context Protocol (MCP)
client on your Mac. MCP is off by default. While Incomes is open, a local
client can list the available tools. Before it can use them, Incomes shows
the client's signing identifier and developer Team ID and asks for permission.

An approved client can read all your ledgers, including dates, descriptions,
amounts, categories and balances. It can also add, edit or delete entries and
rename ledgers without another prompt in Incomes, subject to your plan.
If iCloud sync is on, changes can reach your other devices.

The connection to Incomes is local. Depending on how the client works and
how you configure it, the client may send financial information to an external
service, including an AI provider. Check the client's settings and the
provider's privacy and retention terms before granting access.

You can grant access for 24 hours or until you revoke it. Incomes stores the
permission and any expiration time locally on your Mac. Quitting Incomes
ends the connection but keeps the permission. In **Settings → MCP**, remove
an individual client or turn off MCP to revoke all permissions. Revoking
access does not erase information a client has already received.

## Advertising and privacy messaging SDKs

Starting with version 6.7, the free iOS and Mac apps can show promotions
for the developer's apps. These promotions are bundled with Incomes.
Incomes does not use your financial records to select them or track views
or taps on them. The native Mac app shows only these local promotions.
Opening a link takes you to the App Store or to X for support. Sharing
an app link shares the App Store URL, without any financial records.

The iOS app integrates the Google Mobile Ads SDK and the Google User Messaging
Platform (UMP) SDK. When a premium subscription is inactive, the
app checks the UMP consent status and presents any required privacy message
before requesting ads. The advertising SDK starts only when UMP permits ad
requests. When UMP requires a privacy-options entry point, Incomes provides
one in Settings so users can review or change their choices.

Incomes 5.12 initializes the advertising SDK during app startup and presents
native ads when a premium subscription is inactive. That version does not
provide the consent-message workflow or in-app privacy-options entry point
described above.

According to Google's SDK documentation and the privacy manifests bundled with
the current SDKs, Google may process information such as IP-derived coarse
location, device identifiers, advertising data, product interactions, crash
data, performance data, and other diagnostics for advertising, analytics, and
SDK functionality. The information processed can vary by SDK version, device,
region, Google configuration, and the user's privacy choices.

Incomes does not provide budget records, receipt images, or recognized text to
the advertising SDKs. For details, review Google's
[Mobile Ads data disclosure](https://developers.google.com/admob/ios/privacy/data-disclosure),
[UMP documentation](https://developers.google.com/admob/ios/privacy),
and [Privacy Policy](https://policies.google.com/privacy).

## Purchases and subscriptions

Subscriptions are offered through Apple's StoreKit. Apple processes payments
and purchase history. Incomes receives the product identifiers and entitlement
state needed to determine whether premium features are active.

## Remote configuration and product website

At startup, Incomes downloads a configuration file from `raw.githubusercontent.com`
to check the minimum supported app version. Starting with Incomes 6.4, the app
also reads announcements from the same file. The app selects which announcements
to show on your device based on the date, app version, and language preferences.
The request does not include your ledgers, transactions, or other app content.
GitHub may receive standard network request information, such as an IP address,
under the
[GitHub General Privacy Statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement).

GitHub Pages also hosts this privacy policy and the Incomes product page.

## Diagnostics

Incomes keeps a bounded set of application log snapshots in local UserDefaults
for in-app diagnostics. The app does not transmit those snapshots to an
Incomes-operated analytics or crash-reporting service. Diagnostics handled by
the Google advertising SDKs are described in the advertising section above.

## Choices and retention

Users can delete budget records in the app, disable iCloud sync in Incomes,
manage camera access in system Settings, and purchase premium access to remove
ad presentation. Local and iCloud retention are otherwise controlled through
the app and Apple's device and iCloud settings.

## Children's privacy

Incomes is not directed to children under 13. The app does not knowingly ask
children to submit personal information to an Incomes-operated server.

## Security

Incomes relies on Apple's platform protections and encrypted HTTPS connections
for the external services described above. No method of electronic storage or
network transmission can be guaranteed to be completely secure.

## Changes to this policy

This policy may be updated when app features, SDKs, or data practices change.
The effective date at the top of this page will be updated with any revision.

## Contact

For privacy questions, contact
[@muhiro_12 on X](https://x.com/muhiro_12). Do not include private financial
information in a public message.
