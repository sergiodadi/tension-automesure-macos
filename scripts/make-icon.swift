// make-icon.swift : dessine l'icône de Tension (cœur blanc traversé d'un tracé de pouls, sur fond bleu) en PNG 1024×1024.
// Usage : swift scripts/make-icon.swift <sortie.png>   (lancé par build-app.sh)
import AppKit

let taille: CGFloat = 1024
let sortie = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png"
let espace = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(taille), height: Int(taille), bitsPerComponent: 8, bytesPerRow: 0,
                    space: espace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
func couleur(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

// Gabarit des icônes macOS : corps de 824 px centré, coins arrondis, ombre légère.
let corps = CGRect(x: 100, y: 100, width: 824, height: 824)
let forme = CGPath(roundedRect: corps, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: couleur(0, 0.35))
ctx.addPath(forme); ctx.setFillColor(couleur(0x2f5d8a)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(forme); ctx.clip()
let fond = CGGradient(colorsSpace: espace, colors: [couleur(0x4a7fb5), couleur(0x1f3a5f)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(fond, start: CGPoint(x: 0, y: corps.maxY), end: CGPoint(x: 0, y: corps.minY), options: [])
ctx.restoreGState()

// Cœur (courbe paramétrique classique), centré.
let coeur = CGMutablePath()
let cx: CGFloat = 512, cy: CGFloat = 530, k: CGFloat = 19.5
for i in 0...720 {
    let t = Double(i) / 720 * 2 * .pi
    let x = 16 * pow(sin(t), 3)
    let y = 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
    let p = CGPoint(x: cx + CGFloat(x) * k, y: cy + CGFloat(y) * k)
    if i == 0 { coeur.move(to: p) } else { coeur.addLine(to: p) }
}
coeur.closeSubpath()
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: couleur(0, 0.25))
ctx.addPath(coeur); ctx.setFillColor(couleur(0xffffff)); ctx.fillPath()
ctx.restoreGState()

// Tracé de pouls rouge traversant le cœur.
let y0: CGFloat = 520
let pts: [(CGFloat, CGFloat)] = [(150, y0), (330, y0), (380, y0 + 40), (430, y0 - 40), (480, y0 + 210),
                                 (545, y0 - 190), (600, y0 + 60), (640, y0), (874, y0)]
let pouls = CGMutablePath()
pouls.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
for p in pts.dropFirst() { pouls.addLine(to: CGPoint(x: p.0, y: p.1)) }
ctx.saveGState()
ctx.addPath(forme); ctx.clip()
ctx.addPath(pouls)
ctx.setLineWidth(34); ctx.setLineJoin(.round); ctx.setLineCap(.round)
ctx.setStrokeColor(couleur(0xd93025))
ctx.strokePath()
ctx.restoreGState()

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: sortie))
print("icône : \(sortie)")
