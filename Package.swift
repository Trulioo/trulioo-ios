// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Trulioo",
    platforms: [
        .iOS(.v15),
    ],
    products: [
        .library(
            name: "Trulioo",
            targets: ["Trulioo", "TruliooCore", "bureau_id_fraud_sdk"]
        ),
    ],
    targets: [
        .binaryTarget(
            name: "Trulioo",
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0/Trulioo.xcframework.zip",
            checksum: "87dcd51b64e59fb36d28cb5af3a77201202e6f71b509a8425283106188b5b94a"
        ),
        .binaryTarget(
            name: "TruliooCore",
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0/TruliooCore.xcframework.zip",
            checksum: "c1d57a16d0a3356c8f1139bf102c6f69d0d10f15073057a759956959ba2c3e9a"
        ),
        .binaryTarget(
            name: "bureau_id_fraud_sdk",
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0/bureau_id_fraud_sdk.xcframework.zip",
            checksum: "acdf11246190792ef57e5f32e9524fe1711e1845e4138c1cc104c03217aeff47"
        ),
    ]
)
