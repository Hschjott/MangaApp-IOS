## Required capabilities

In Xcode target settings -> Signing & Capabilities -> Background Modes:
- [x] Background fetch

Info.plist keys (add if not auto-generated):
- `BGTaskSchedulerPermittedIdentifiers` = ["com.mangaapp.refresh"]

No ATS exceptions are needed for https repos; if you test with http sources,
add `NSAppTransportSecurity > NSAllowsArbitraryLoads = YES` temporarily.
