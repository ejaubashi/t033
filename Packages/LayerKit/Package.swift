// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "LayerKit",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "LayerCore", targets: ["LayerCore"]),
    .library(name: "LayerIntelligence", targets: ["LayerIntelligence"]),
    .library(name: "LayerPersistence", targets: ["LayerPersistence"]),
    .library(name: "LayerActions", targets: ["LayerActions"]),
    .library(name: "LayerIntegrations", targets: ["LayerIntegrations"]),
    .library(name: "LayerDesignSystem", targets: ["LayerDesignSystem"]),
  ],
  targets: [
    .systemLibrary(name: "CSQLite", pkgConfig: "sqlite3", providers: [.apt(["libsqlite3-dev"])]),
    .target(name: "LayerCore"),
    .target(name: "LayerIntelligence", dependencies: ["LayerCore"]),
    .target(name: "LayerPersistence", dependencies: ["LayerCore", "CSQLite"]),
    .target(name: "LayerActions", dependencies: ["LayerCore"]),
    .target(name: "LayerIntegrations", dependencies: ["LayerCore", "LayerActions"]),
    .target(name: "LayerDesignSystem"),
    .testTarget(
      name: "LayerKitTests",
      dependencies: [
        "LayerCore", "LayerIntelligence", "LayerPersistence", "LayerActions",
      ]),
  ]
)
