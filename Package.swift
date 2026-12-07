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
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0-beta.0/Trulioo.xcframework.zip",
            checksum: "c5b5aabff9f6d7f95c57bac66a54febf4df6621589013d24aa588dcf8538cfdd"
        ),
        .binaryTarget(
            name: "TruliooCore",
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0-beta.0/TruliooCore.xcframework.zip",
            checksum: "06ef15dba20f976ec935434e8e1822a907a184cfc5a3c2672ca21d9eae567082"
        ),
        .binaryTarget(
            name: "bureau_id_fraud_sdk",
            url: "https://github.com/Trulioo/trulioo-ios/releases/download/4.2.0-beta.0/bureau_id_fraud_sdk.xcframework.zip",
            checksum: "acdf11246190792ef57e5f32e9524fe1711e1845e4138c1cc104c03217aeff47"
        ),
    ]
)
