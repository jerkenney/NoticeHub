// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "NoticeHubApp", platforms: [.macOS(.v13), .iOS(.v16)], products: [
    .library(name: "AlertCore", targets: ["AlertCore"]),
    .executable(name: "noticehub-app", targets: ["NoticeHubApp"]),
    .executable(name: "noticehub-cli", targets: ["AlertCLI"])
], targets: [.target(name: "AlertCore"), .target(name: "OrganizationBranding"), .target(name: "BrandingSupport", dependencies: ["OrganizationBranding", "AlertTransport"]), .target(name: "AlertTransport", dependencies: ["AlertCore"]), .executableTarget(name: "NoticeHubApp", dependencies: ["AlertCore", "AlertTransport", "OrganizationBranding", "BrandingSupport"]),
.executableTarget(name: "AlertCLI", dependencies: ["AlertCore", "AlertTransport"]), .testTarget(name: "NoticeHubAppTests", dependencies: ["NoticeHubApp"]), .testTarget(name: "AlertCoreTests", dependencies: ["AlertCore"]), .testTarget(name: "AlertTransportTests", dependencies: ["AlertTransport"]), .testTarget(name: "OrganizationBrandingTests", dependencies: ["OrganizationBranding"]), .testTarget(name: "BrandingSupportTests", dependencies: ["BrandingSupport"])])
