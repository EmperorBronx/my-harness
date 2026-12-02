import Foundation
import Testing
@testable import HubDesign

@Suite("Conventions du package et de l'app")
struct PackageConventionTests {
    private struct ColorSet: Decodable {
        struct Entry: Decodable {
            struct Appearance: Decodable { let appearance: String; let value: String }
            struct Value: Decodable {
                let colorSpace: String
                let components: [String: String]
                enum CodingKeys: String, CodingKey { case colorSpace = "color-space", components }
            }
            let appearances: [Appearance]?
            let color: Value
        }
        let colors: [Entry]
    }

    private func rgba(_ value: ColorSet.Entry.Value) throws -> HubRGBA {
        #expect(value.colorSpace == "srgb")
        func channel(_ name: String) throws -> UInt32 {
            let text = try #require(value.components[name])
            return try #require(UInt32(text.replacing("0x", with: ""), radix: 16))
        }
        let alpha = try #require(value.components["alpha"].flatMap(Double.init))
        return HubRGBA(try channel("red") << 16 | channel("green") << 8 | channel("blue"), alpha)
    }

    @Test("L'accent des jetons est celui de l'AccentColor de l'app (selections et controles systeme)")
    func accentMatchesAppAssetCatalog() throws {
        let data = try Data(contentsOf: RepositoryFiles.appAccentColor)
        let set = try JSONDecoder().decode(ColorSet.self, from: data)
        let light = try #require(set.colors.first { $0.appearances == nil })
        let dark = try #require(set.colors.first { $0.appearances?.contains { $0.appearance == "luminosity" && $0.value == "dark" } == true })
        #expect(set.colors.count == 2)
        #expect(try rgba(light.color) == HubColor.Raw.accent.light)
        #expect(try rgba(dark.color) == HubColor.Raw.accent.dark)
    }

    @Test("Aucune dependance : ni HubCore, ni HubShared, ni tierce ; uniquement des frameworks Apple de presentation")
    func noDependency() throws {
        let manifest = try RepositoryFiles.text(RepositoryFiles.package.appending(path: "Package.swift"))
        #expect(!manifest.contains(".package("))
        #expect(!manifest.contains(".product("))

        let sources = RepositoryFiles.package.appending(path: "Sources")
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        let files = enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(!files.isEmpty)
        let allowed: Set<String> = ["AppKit", "CoreGraphics", "CoreText", "Foundation", "SwiftUI", "os"]
        for file in files {
            for line in try RepositoryFiles.text(file).split(separator: "\n") {
                let words = line.split(separator: " ")
                guard let index = words.firstIndex(of: "import"), index <= 1, words.count > index + 1,
                      words.first?.hasPrefix("//") == false else { continue }
                #expect(allowed.contains(String(words[index + 1])), "\(file.lastPathComponent) : \(line)")
            }
        }
    }
}
