// MiseEnPage.swift : petit moteur de mise en page PDF A4 (Core Graphics + Core Text), sur le modèle des
// éléments reportlab de tension.py (bandeau, encadrés, titres, tableaux avec en-tête répété, paragraphes).
// Coordonnées « vers le bas » : y = distance depuis le haut de la page ; converties au dessin.
import Foundation
import CoreGraphics
import CoreText

/// Couleurs des rapports (spécification § 5).
public enum Palette {
    public static func couleur(_ hex: String) -> CGColor {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt32(h, radix: 16) ?? 0
        return CGColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                       blue: CGFloat(v & 0xff) / 255, alpha: 1)
    }
    public static let bandeau = couleur("#2f5d8a")
    public static let blanc = couleur("#ffffff")
    public static let texte = couleur("#202124")
    public static let titreSection = couleur("#1f3a5f")
    public static let nomFond = couleur("#e8f0fe")
    public static let nomBord = couleur("#1a56b0")
    public static let enteteFond = couleur("#eef2f7")
    public static let enteteFilet = couleur("#c5d0de")
    public static let filet = couleur("#e0e0e0")
    public static let pied = couleur("#80868b")
    public static let legendeGraphique = couleur("#5f6368")

    public static func fond(_ n: Niveau) -> CGColor {
        switch n {
        case .vert: return couleur("#e6f4ea")
        case .jaune: return couleur("#fff8e1")
        case .rouge: return couleur("#fdecea")
        case .gris: return couleur("#f1f3f4")
        }
    }
    public static func texte(_ n: Niveau) -> CGColor {
        switch n {
        case .vert: return couleur("#1e7e34")
        case .jaune: return couleur("#8a6d00")
        case .rouge: return couleur("#b3261e")
        case .gris: return couleur("#5f6368")
        }
    }
}

/// Morceau de texte : police normale ou grasse, taille, couleur.
public struct Morceau {
    public var texte: String
    public var gras: Bool
    public var taille: CGFloat
    public var couleur: CGColor
    /// Autre police (nom PostScript), par exemple pour les carrés de la légende.
    public var police: String?

    public init(_ texte: String, gras: Bool = false, taille: CGFloat, couleur: CGColor = Palette.texte, police: String? = nil) {
        self.texte = texte; self.gras = gras; self.taille = taille; self.couleur = couleur; self.police = police
    }
}

public enum Alignement { case gauche, centre, droite }

public final class MiseEnPage {
    public static let mm: CGFloat = 72 / 25.4
    public let largeurPage: CGFloat = 210 * mm
    public let hauteurPage: CGFloat = 297 * mm
    public let gauche: CGFloat = 15 * mm
    public let haut: CGFloat = 14 * mm
    public let bas: CGFloat = 16 * mm
    /// Marge intérieure du cadre de page (Frame de reportlab : 6 pt) : titres et paragraphes en retrait de 6 pt,
    /// encadrés et tableaux de 180 mm calés sur la marge.
    public let retrait: CGFloat = 6
    /// Largeur utile (180 mm).
    public var largeur: CGFloat { largeurPage - 2 * gauche }
    /// Limite basse de la zone de texte (depuis le haut).
    public var limite: CGFloat { hauteurPage - bas - retrait }

    private let donnees = NSMutableData()
    private let ctx: CGContext
    private let piedGauche: String
    public private(set) var page = 0
    /// Position courante depuis le haut de la page.
    public var y: CGFloat = 0
    /// Rien n'a encore été placé sur la page (pas d'espace avant au haut de page, comme reportlab).
    public var hautDePage: Bool { y <= haut + retrait + 0.01 }

    /// Polices : Verdana (proche de la DejaVu Sans de tension.py), sinon Helvetica.
    static let normale = MiseEnPage.police(["Verdana", "Helvetica"])
    static let grasse = MiseEnPage.police(["Verdana-Bold", "Helvetica-Bold"])

    static func police(_ noms: [String]) -> String {
        for n in noms {
            let f = CTFontCreateWithName(n as CFString, 10, nil)
            if (CTFontCopyPostScriptName(f) as String) == n { return n }
        }
        return noms.last!
    }

    public static func font(gras: Bool, taille: CGFloat) -> CTFont {
        CTFontCreateWithName((gras ? grasse : normale) as CFString, taille, nil)
    }

    /// `pied` : texte en bas à gauche de chaque page (« page N » à droite).
    public init(titre: String, createur: String, pied: String) {
        piedGauche = pied
        var boite = CGRect(x: 0, y: 0, width: largeurPage, height: hauteurPage)
        let info: [CFString: Any] = [kCGPDFContextTitle: titre, kCGPDFContextCreator: createur]
        ctx = CGContext(consumer: CGDataConsumer(data: donnees as CFMutableData)!, mediaBox: &boite, info as CFDictionary)!
        nouvellePage()
    }

    public func nouvellePage() {
        if page > 0 { ctx.endPDFPage() }
        ctx.beginPDFPage(nil)
        page += 1
        y = haut + retrait
        let base = hauteurPage - 10 * MiseEnPage.mm
        // Pied : texte puis lien (cliquable) vers le dépôt de l'application.
        let texte = [Morceau(piedGauche + " · ", taille: 7, couleur: Palette.pied)]
        let lien = [Morceau(Tension.depotCourt, taille: 7, couleur: Palette.pied)]
        let largeurTexte = MiseEnPage.largeurLigne(texte), largeurLien = MiseEnPage.largeurLigne(lien)
        ligne(texte, x: gauche, base: base)
        ligne(lien, x: gauche + largeurTexte, base: base)
        ctx.setURL(Tension.depot as CFURL, for: cg(CGRect(x: gauche + largeurTexte, y: base - 7, width: largeurLien, height: 9)))
        ligne([Morceau("page \(page)", taille: 7, couleur: Palette.pied)], x: largeurPage - gauche, base: base, alignement: .droite)
    }

    /// Termine le document et renvoie le PDF.
    public func terminer() -> Data {
        ctx.endPDFPage()
        ctx.closePDF()
        return donnees as Data
    }

    /// Passe à la page suivante si `hauteur` ne tient pas.
    public func reserver(_ hauteur: CGFloat) {
        if y + hauteur > limite && !hautDePage { nouvellePage() }
    }

    // MARK: primitives

    private func cg(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: hauteurPage - r.maxY, width: r.width, height: r.height) }

    public func remplir(_ r: CGRect, _ c: CGColor) {
        ctx.setFillColor(c)
        ctx.fill(cg(r))
    }

    public func cadre(_ r: CGRect, _ c: CGColor, epaisseur: CGFloat) {
        ctx.setStrokeColor(c)
        ctx.setLineWidth(epaisseur)
        ctx.stroke(cg(r))
    }

    public func trait(de x1: CGFloat, a x2: CGFloat, y yy: CGFloat, _ c: CGColor, epaisseur: CGFloat, pointilles: [CGFloat] = []) {
        ctx.saveGState()
        ctx.setStrokeColor(c)
        ctx.setLineWidth(epaisseur)
        ctx.setLineDash(phase: 0, lengths: pointilles)
        ctx.move(to: CGPoint(x: x1, y: hauteurPage - yy))
        ctx.addLine(to: CGPoint(x: x2, y: hauteurPage - yy))
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// Trait quelconque (graphiques), coordonnées depuis le haut.
    public func chemin(_ points: [CGPoint], _ c: CGColor, epaisseur: CGFloat, pointilles: [CGFloat] = []) {
        guard points.count > 1 else { return }
        ctx.saveGState()
        ctx.setStrokeColor(c)
        ctx.setLineWidth(epaisseur)
        ctx.setLineDash(phase: 0, lengths: pointilles)
        ctx.addLines(between: points.map { CGPoint(x: $0.x, y: hauteurPage - $0.y) })
        ctx.strokePath()
        ctx.restoreGState()
    }

    public func disque(_ centre: CGPoint, rayon: CGFloat, _ c: CGColor) {
        ctx.setFillColor(c)
        ctx.fillEllipse(in: cg(CGRect(x: centre.x - rayon, y: centre.y - rayon, width: 2 * rayon, height: 2 * rayon)))
    }

    static func attribue(_ ms: [Morceau]) -> NSAttributedString {
        let s = NSMutableAttributedString()
        for m in ms {
            s.append(NSAttributedString(string: m.texte, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String):
                    m.police.map { CTFontCreateWithName($0 as CFString, m.taille, nil) } ?? font(gras: m.gras, taille: m.taille),
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): m.couleur,
            ]))
        }
        return s
    }

    public static func largeurTexte(_ ms: [Morceau]) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attribue(ms)), nil, nil, nil))
    }

    /// Une ligne de texte, ligne de base à `base` (depuis le haut) ; `x` = bord gauche, centre ou droit.
    public func ligne(_ ms: [Morceau], x: CGFloat, base: CGFloat, alignement: Alignement = .gauche) {
        let l = CTLineCreateWithAttributedString(MiseEnPage.attribue(ms))
        let w = CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil))
        let x0: CGFloat
        switch alignement {
        case .gauche: x0 = x
        case .centre: x0 = x - w / 2
        case .droite: x0 = x - w
        }
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: x0, y: hauteurPage - base)
        CTLineDraw(l, ctx)
    }

    static func largeurLigne(_ ms: [Morceau]) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attribue(ms)), nil, nil, nil))
    }

    /// Coupe un texte en lignes de largeur `largeur` au plus ; « \n » force un retour à la ligne.
    static func lignes(_ ms: [Morceau], largeur: CGFloat) -> [CTLine] {
        let s = attribue(ms)
        let ts = CTTypesetterCreateWithAttributedString(s)
        let ns = s.string as NSString
        var res: [CTLine] = []
        var debut = 0
        while debut < s.length {
            var n = CTTypesetterSuggestLineBreak(ts, debut, Double(largeur))
            if n <= 0 { n = 1 }
            var r = NSRange(location: debut, length: n)
            // Retour à la ligne forcé : ne pas dessiner le « \n ».
            let sousChaine = ns.substring(with: r)
            if sousChaine.hasSuffix("\n") { r.length -= 1 }
            res.append(CTTypesetterCreateLine(ts, CFRange(location: r.location, length: r.length)))
            debut += n
        }
        return res
    }

    /// Paragraphe à `x`, en haut à `haut` : renvoie sa hauteur (lignes × interligne). Ligne de base de la première
    /// ligne à haut + taille, comme les Paragraph de reportlab.
    @discardableResult
    public func paragraphe(_ ms: [Morceau], x: CGFloat, haut h: CGFloat, largeur: CGFloat, interligne: CGFloat,
                           alignement: Alignement = .gauche, dessiner: Bool = true) -> CGFloat {
        let ls = MiseEnPage.lignes(ms, largeur: largeur)
        let taille = ms.map(\.taille).max() ?? 10
        if dessiner {
            ctx.textMatrix = .identity
            for (k, l) in ls.enumerated() {
                let w = CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil))
                let x0 = alignement == .gauche ? x : (alignement == .centre ? x + (largeur - w) / 2 : x + largeur - w)
                ctx.textPosition = CGPoint(x: x0, y: hauteurPage - (h + taille + CGFloat(k) * interligne))
                CTLineDraw(l, ctx)
            }
        }
        return CGFloat(ls.count) * interligne
    }

    // MARK: éléments des rapports (équivalents des fonctions _pdf_* de tension.py)

    /// Ligne d'un encadré : morceaux et interligne.
    public struct LigneEncadre {
        public var morceaux: [Morceau]
        public var interligne: CGFloat
        public init(_ morceaux: [Morceau], interligne: CGFloat) { self.morceaux = morceaux; self.interligne = interligne }
    }

    /// Encadré pleine largeur : une rangée par ligne (marges intérieures 10 à gauche, `marge` en haut et en bas
    /// de chaque rangée ; `margeHaut`/`margeBas` remplacent celles de la première et de la dernière).
    public func encadre(_ ls: [LigneEncadre], fond: CGColor, bord: CGColor?, marge: CGFloat,
                        margeHaut: CGFloat? = nil, margeBas: CGFloat? = nil) {
        let w = largeur - 20
        var hauteurs: [CGFloat] = []
        for (k, l) in ls.enumerated() {
            let t = k == 0 ? (margeHaut ?? marge) : marge
            let b = k == ls.count - 1 ? (margeBas ?? marge) : marge
            hauteurs.append(t + paragraphe(l.morceaux, x: 0, haut: 0, largeur: w, interligne: l.interligne, dessiner: false) + b)
        }
        let total = hauteurs.reduce(0, +)
        reserver(total)
        let r = CGRect(x: gauche, y: y, width: largeur, height: total)
        remplir(r, fond)
        if let bord { cadre(r, bord, epaisseur: 0.8) }
        var yy = y
        for (k, l) in ls.enumerated() {
            let t = k == 0 ? (margeHaut ?? marge) : marge
            paragraphe(l.morceaux, x: gauche + 10, haut: yy + t, largeur: w, interligne: l.interligne)
            yy += hauteurs[k]
        }
        y += total
    }

    /// Bandeau titre (fond #2f5d8a, titre 17 pt gras, sous-titre 9 pt).
    public func bandeau(_ titre: String, _ sousTitre: String) {
        encadre([LigneEncadre([Morceau(titre, gras: true, taille: 17, couleur: Palette.blanc)], interligne: 21),
                 LigneEncadre([Morceau(sousTitre, taille: 9, couleur: Palette.blanc)], interligne: 12)],
                fond: Palette.bandeau, bord: nil, marge: 3, margeHaut: 9, margeBas: 9)
    }

    /// Encadré du nom : « Nom : NOM PRÉNOM » 13 pt gras, puis la date de naissance et l'âge 10 pt.
    public func encadreNom(_ nom: String, naissance: String, tensiometre: String = "") {
        var ls = [LigneEncadre([Morceau("Nom : \(nom)", gras: true, taille: 13, couleur: Palette.nomBord)], interligne: 17)]
        if !naissance.isEmpty { ls.append(LigneEncadre([Morceau(naissance, taille: 10, couleur: Palette.nomBord)], interligne: 13)) }
        if !tensiometre.isEmpty {
            ls.append(LigneEncadre([Morceau("Tensiomètre : \(tensiometre)", taille: 10, couleur: Palette.nomBord)], interligne: 13))
        }
        encadre(ls, fond: Palette.nomFond, bord: Palette.nomBord, marge: 6)
    }

    /// Encadré de niveau : première ligne 15 pt gras, puis lignes 9 pt, couleurs du niveau.
    public func encadreNiveau(_ n: Niveau, titre: String, lignes: [[Morceau]]) {
        let c = Palette.texte(n)
        var ls = [LigneEncadre([Morceau(titre, gras: true, taille: 15, couleur: c)], interligne: 19)]
        ls += lignes.map { LigneEncadre($0.map { var m = $0; m.couleur = c; return m }, interligne: 12) }
        encadre(ls, fond: Palette.fond(n), bord: c, marge: 4)
    }

    /// Titre de section (12 pt gras #1f3a5f ; 8 avant, 4 après).
    public func titreSection(_ t: String) {
        let h: CGFloat = 14.4
        reserver(8 + h + 4 + 40)            // ne pas laisser un titre seul en bas de page
        if !hautDePage { y += 8 }
        paragraphe([Morceau(t, gras: true, taille: 12, couleur: Palette.titreSection)], x: gauche + retrait, haut: y,
                   largeur: largeur - 2 * retrait, interligne: h)
        y += h + 4
    }

    public func espace(_ h: CGFloat) { if !hautDePage { y += h } }

    /// Paragraphe pleine largeur (9 pt, interligne 12).
    public func texte(_ ms: [Morceau], interligne: CGFloat = 12) {
        let w = largeur - 2 * retrait
        let h = paragraphe(ms, x: 0, haut: 0, largeur: w, interligne: interligne, dessiner: false)
        reserver(h)
        paragraphe(ms, x: gauche + retrait, haut: y, largeur: w, interligne: interligne)
        y += h
    }

    /// Cellule de tableau colorée selon un niveau.
    public struct Couleur {
        public let ligne: Int
        public let colonne: Int
        public let niveau: Niveau
        public init(_ ligne: Int, _ colonne: Int, _ niveau: Niveau) { self.ligne = ligne; self.colonne = colonne; self.niveau = niveau }
    }

    /// Tableau centré (_pdf_tableau) : en-tête gras sur fond #eef2f7, répété en haut de page ; 8,5 pt ; rangées de
    /// 18 pt ; 1re colonne à gauche, les autres centrées ; `grasDerniere` : dernière ligne en gras, filet au-dessus.
    public func tableau(entete: [String], lignes: [[String]], largeursMM: [CGFloat], couleurs: [Couleur] = [],
                        grasDerniere: Bool = false) {
        let largeurs = largeursMM.map { $0 * MiseEnPage.mm }
        let total = largeurs.reduce(0, +)
        let x0 = gauche + (largeur - total) / 2
        let h: CGFloat = 18
        let taille: CGFloat = 8.5
        let cap = CTFontGetCapHeight(MiseEnPage.font(gras: false, taille: taille))
        var niveaux: [Int: [Int: Niveau]] = [:]
        for c in couleurs { niveaux[c.ligne, default: [:]][c.colonne] = c.niveau }

        func rangee(_ cellules: [String], index: Int?) {
            let entete = index == nil
            let gras = entete || (grasDerniere && index == lignes.count - 1)
            var x = x0
            for (k, t) in cellules.enumerated() {
                let r = CGRect(x: x, y: y, width: largeurs[k], height: h)
                var couleur = entete ? Palette.titreSection : Palette.texte
                if entete { remplir(r, Palette.enteteFond) }
                if let i = index, let n = niveaux[i]?[k] {
                    remplir(r, Palette.fond(n))
                    couleur = Palette.texte(n)
                }
                let m = [Morceau(t, gras: gras, taille: taille, couleur: couleur)]
                let base = y + h / 2 + cap / 2
                if k == 0 { ligne(m, x: x + 6, base: base) } else { ligne(m, x: x + largeurs[k] / 2, base: base, alignement: .centre) }
                x += largeurs[k]
            }
            if entete {
                trait(de: x0, a: x0 + total, y: y + h, Palette.enteteFilet, epaisseur: 1)
            } else if grasDerniere && index == lignes.count - 1 {
                trait(de: x0, a: x0 + total, y: y, Palette.enteteFilet, epaisseur: 1)
                trait(de: x0, a: x0 + total, y: y + h, Palette.filet, epaisseur: 0.3)
            } else {
                trait(de: x0, a: x0 + total, y: y + h, Palette.filet, epaisseur: 0.3)
            }
            y += h
        }

        reserver(2 * h)
        rangee(entete, index: nil)
        for (i, l) in lignes.enumerated() {
            if y + h > limite {
                nouvellePage()
                rangee(entete, index: nil)
            }
            rangee(l, index: i)
        }
    }
}
