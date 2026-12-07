# Trulioo iOS SDK Guide

## Quick Summary

The Trulioo iOS SDK initializes a shortcode-backed session and exposes base verification capabilities for iOS applications.

Customer applications can expect the SDK to:

- resolve session configuration and authorization from the active shortcode
- support configured Device Intelligence capabilities
- return iOS-native results, identifiers, errors, and diagnostic trace data for host routing and support

A standard iOS integration looks like this:

1. add the `Trulioo` Swift package
2. initialize with a shortcode
3. initialize the Device Intelligence runtime when required by the journey
4. submit Device Intelligence
5. use the result to continue, retry, or route the journey for review

## Package And Compatibility

- public-facing product name: `Trulioo`
- Swift package product: `Trulioo`
- package name: `Trulioo`
- minimum iOS version: `15.0`

## Installation

Add the package:

```swift
dependencies: [
    .package(url: "https://github.com/Trulioo/trulioo-ios.git", from: "X.Y.Z")
]
```

For beta builds, depend on the prerelease tag explicitly:

```swift
dependencies: [
    .package(url: "https://github.com/Trulioo/trulioo-ios.git", exact: "X.Y.Z-beta.N")
]
```

Then link the product:

```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "Trulioo", package: "Trulioo")
    ]
)
```

## Before You Start

Before using the SDK, make sure the host application:

- has a valid shortcode generated through the Trulioo customer handoff flow using the [Customer API 3.0 handoff operation](https://developer.trulioo.com/reference/posthandoff)
- uses a shortcode configured for Device Intelligence when required by the journey
- initializes a new SDK session for each verification journey

## Initialization

iOS initialization is callback-based over async work:

```swift
Trulioo.initialize(
    shortcode: shortcode,
    onComplete: { result in
        // Persist the result for later collection
    },
    onError: { error in
        // Initialization failed
    }
)
```

### What Initialization Does

Initialization:

1. resolves the service host from the shortcode
2. establishes an authorized SDK session
3. retrieves the session configuration
4. retains Device Intelligence configuration for later native collection when enabled
5. returns the initialization result for the current verification journey

### Initialization Result

The `onComplete` callback receives the current `Trulioo.InitializationResult`.

| Field | Type | Meaning |
|---|---|---|
| `transactionId` | `String` | Identifier for the verification journey. |
| `debugTrace` | `[DebugTraceEntry]` | SDK diagnostic entries for support and troubleshooting. |

The SDK retains the session configuration, resolved service host, and authorization token internally for the active session. Call `reset()` to clear that session before starting another journey.

## Verification Capabilities

Beta - changes are possible.

### Threading Requirement

The following APIs are annotated `@MainActor`. Call them from a main-actor context, or use `await` to cross actor boundaries for async calls:

- `Trulioo.reset()`
- `Trulioo.submitDeviceIntelligence(...)`

The examples that call `submitDeviceIntelligence(...)` from a task use `Task { @MainActor in ... }`.

### Device Intelligence

Use Device Intelligence when your iOS flow needs device-risk telemetry from the current app session.

#### Required Runtime Initialization

After `Trulioo.initialize(...)` invokes `onComplete`, call and await `initializeDeviceIntelligence()` from a task before either submit API. It returns when the managed DI runtime is initialized and throws on failure.

A submission consumes that initialization, so initialize again before every later, separate submission. You can initialize early, such as during an interstitial, to keep submit latency low.

#### Choose An Integration Mode

| API | Use when | Returns |
|---|---|---|
| `submitDeviceIntelligence(...)` | The application needs to wait for the device-event lifecycle status. | A lifecycle-only `deviceEvent` and `debugTrace`. |
| `submitDeviceIntelligenceEvent()` | DI should be submitted in the background without waiting for lifecycle processing. | An accepted or failed submission receipt. |

Neither DI integration mode returns the detailed device result. Use the returned transaction ID with [Retrieve the Detailed Result](#retrieve-the-detailed-result) after processing completes.

#### Recommended: `submitDeviceIntelligence(...)`

For most integrations, use `submitDeviceIntelligence(...)`. It performs collection, submission, and polling in one async call. It returns a terminal event when processing completes or fails; if the configured polling limit is reached first, it returns the latest non-terminal lifecycle event and records the timeout in `debugTrace`.

If polling exhausts, `debugTrace` contains a `device_event_terminal` timeout entry. Wait and retrieve the detailed result only after the status is `.completed`. If the event fails, use `deviceEvent.failureReason` for the failure detail.

Explicit collection example:

```swift
Trulioo.initialize(
    shortcode: shortcode,
    onComplete: { initialized in
        Task { @MainActor in
            try await Trulioo.initializeDeviceIntelligence()
            let result = try await Trulioo.submitDeviceIntelligence()

            print("device event", result.deviceEvent)

            if result.deviceEvent?.status == .completed {
                let eventId = result.deviceEvent?.eventId
                let transactionId = result.deviceEvent?.transactionId
            }
        }
    },
    onError: { error in
        print(error)
    }
)
```

`submitDeviceIntelligence(...)` returns an enriched `Trulioo.InitializationResult` for the same session.

| Field | Type | Meaning |
|---|---|---|
| `deviceEvent` | `DeviceEventResult?` | Device-event lifecycle result, when Device Intelligence was collected. |
| `deviceEvent.eventId` | `String` | Identifier for the submitted device event. |
| `deviceEvent.transactionId` | `String` | Identifier used to retrieve the detailed device result after processing completes. |
| `deviceEvent.status` | `DeviceEventStatus` | Current device-event state: `.queued`, `.running`, `.completed`, or `.failed`. |
| `deviceEvent.failureReason` | `String?` | Failure explanation when the device event fails. |
| `debugTrace` | `[DebugTraceEntry]` | SDK diagnostic entries for troubleshooting. |

When `deviceEvent.status` is `.completed`, use `deviceEvent.transactionId` to [retrieve the detailed result](#retrieve-the-detailed-result).

#### Background Submission: `submitDeviceIntelligenceEvent()`

Use `submitDeviceIntelligenceEvent()` when the application should submit DI without waiting for server evaluation or a final risk result. Call it from a task after `onComplete`:

```swift
Task {
    do {
        try await Trulioo.initializeDeviceIntelligence()
        let submission = try await Trulioo.submitDeviceIntelligenceEvent()

        switch submission {
        case let .accepted(receipt):
            print(receipt.transactionId, receipt.eventId)
        case let .failed(failure):
            print(failure.code, failure.message)
        }
    } catch {
        print(error)
    }
}
```

It returns after Trulioo accepts the event, rather than waiting for a terminal DI outcome.

The submission result is one of two cases.

##### Accepted Response Fields

| Field | Type | Meaning |
|---|---|---|
| case | `.accepted` | Trulioo accepted the device-event submission. Evaluation may still be processing. |
| `transactionId` | `String` | Transaction identifier for the submitted device event. |
| `eventId` | `String` | Device-event identifier for the submitted device event. |
| `debugTrace` | `[DebugTraceEntry]` | SDK diagnostic entries captured while collecting and submitting the payload. |

##### Failed Response Fields

| Field | Type | Meaning |
|---|---|---|
| case | `.failed` | The SDK could not use an initialized runtime, collect the payload, or submit the device event. |
| `code` | `SendDeviceInformationFailureCode` | Stable failure code. |
| `stage` | `String` | SDK stage at which the failure occurred. |
| `message` | `String` | Failure detail. |
| `transactionId` | `String?` | Transaction identifier, when one was available before the failure. |
| `eventId` | `String?` | Device-event identifier, when one was available before the failure. |
| `debugTrace` | `[DebugTraceEntry]` | SDK diagnostic entries captured before the failure. |

#### Retrieve the Detailed Result

Both integration modes provide `transactionId` after submission. Call `GET /transactions/{transactionId}/devices` with that value after device processing is complete to retrieve the detailed device result.

- `submitDeviceIntelligence(...)` normally returns after reaching `.completed` or `.failed`. If its configured polling limit is reached first, it returns the latest non-terminal lifecycle state and records the timeout in `debugTrace`.
- `submitDeviceIntelligenceEvent()` returns after Trulioo accepts the event, before evaluation completes.

Retrieve details after the event is `.completed`. If `submitDeviceIntelligence(...)` returns a non-terminal status, wait and retry the endpoint until processing completes.

See [Get transaction devices](https://developer.trulioo.com/reference/gettransactiondevices) for authentication, request requirements, and the detailed result fields.

#### Device Intelligence Options

Device Intelligence options customize explicit DI collection. They are optional; initialize the device runtime separately before submitting.

`submitDeviceIntelligence(...)` accepts optional polling controls:

| Option | Type | Use |
|---|---|---|
| `polling` | `DeviceIntelligencePollingOptions` | Controls how long explicit collection waits for a terminal result. Defaults to 32 attempts, 1,250 ms apart. If the event remains non-terminal after the limit, the result contains the last lifecycle-only `deviceEvent` and records the timeout in `debugTrace`. |

Example of DI runtime initialization and submission with custom polling options, from a main-actor task after session initialization completes:

```swift
try await Trulioo.initializeDeviceIntelligence()
let polling = DeviceIntelligencePollingOptions(
    maxAttempts: 10,
    intervalMilliseconds: 1000
)
let result = try await Trulioo.submitDeviceIntelligence(polling: polling)

print("device event", result.deviceEvent)
```

## Resetting State

Call `Trulioo.reset()` to clear all internal session state. Use this for logout flows or before re-initializing with a new shortcode:

```swift
Trulioo.reset()
// Can now call Trulioo.initialize(...) again
```

`reset()` clears the internally stored session. Reinitialize before starting another session, and do not reuse a previous initialization result after reset.

## Error Handling

Not-initialized errors:

- `NotInitializedError` is thrown when calling any method before `initialize()` completes or after `reset()`
- Affected methods: `initializeDeviceIntelligence`, `submitDeviceIntelligence`, and `submitDeviceIntelligenceEvent`

Session initialization errors are delivered through the `onError` callback.

Runtime initialization errors:

- `initializeDeviceIntelligence()` returns only after runtime initialization succeeds and throws on failure
- await successful initialization before either submission and repeat it before every later submission

Send errors:

- return `SendDeviceInformationResult.failed`
- include a stable failure code, failed stage, message, identifiers when known, and `debugTrace`
- include `SendDeviceInformationFailureCode.deviceRuntimeNotInitialized` (`device_runtime_not_initialized`) when a fresh runtime initialization is missing

`submitDeviceIntelligence(...)` throws on failure, including when the runtime has not been initialized for the next submission. When troubleshooting, inspect:

- the thrown error
- `deviceEvent?.failureReason`
- `debugTrace`

## Troubleshooting

If Device Intelligence does not appear:

1. Confirm initialization completed successfully.
2. Confirm Device Intelligence is enabled for the account and verification journey.
3. Confirm you called and awaited `initializeDeviceIntelligence()` before `submitDeviceIntelligence(...)` or `submitDeviceIntelligenceEvent()`.
4. Inspect `debugTrace`.

If results are incomplete:

1. Inspect `deviceEvent?.failureReason`.
2. Inspect `debugTrace` for a polling timeout or failed stage.
3. After the event completes, retrieve the detailed result with `GET /transactions/{transactionId}/devices`.
