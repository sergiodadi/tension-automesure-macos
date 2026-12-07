// swift-tools-version:6.2
// Tension : version graphique macOS de tension.sh 1.6.0 (automesure de la tension, « règle des 3 »).
import PackageDescription

let package = Package(
    name: "Tension",
    platforms: [.macOS(.v26)],
    targets: [
        // Modèle, fichiers JSON (format de tension.py), règles, calculs : sans interface, testable.
        .target(name: "TensionCore", path: "Sources/TensionCore"),
        // Interface SwiftUI.
        .executableTarget(name: "Tension", dependencies: ["TensionCore"], path: "Sources/Tension"),
        .testTarget(name: "TensionCoreTests", dependencies: ["TensionCore"], path: "Tests/TensionCoreTests",
                    exclude: ["exemples", "croisement.json"]),   // données fictives lues par chemin
    ]
)
