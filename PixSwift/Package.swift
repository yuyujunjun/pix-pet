// swift-tools-version:6.0
import PackageDescription
// 皮克斯的原生版：iPhone、Mac 共用一份。PixCore 世界和大脑，不碰屏幕；PixBody 骨架和动作；PixCat 把两边接起来；PixArt 画房间；PixRoom 是整间屋子：镜头、手指、声音、存档
let package = Package(name: "Pix", platforms: [.iOS(.v17), .macOS(.v14)], products: [.library(name: "Pix", targets: ["PixRoom"])],
    targets: [.target(name: "PixCore"), .target(name: "PixBody"), .target(name: "PixCat", dependencies: ["PixCore", "PixBody"]), .target(name: "PixArt", dependencies: ["PixCore"]), .target(name: "PixRoom", dependencies: ["PixCore", "PixBody", "PixCat", "PixArt"]), .executableTarget(name: "desk", dependencies: ["PixRoom"])], swiftLanguageModes: [.v5])

