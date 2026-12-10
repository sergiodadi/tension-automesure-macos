// GrilleSerie.swift : grille 3 jours × matin/soir × 3 mesures, moyennes quand la série est complète.
import SwiftUI
import TensionCore

struct GrilleSerie: View {
    let serie: Serie?
    /// Dernière série terminée (archivée), affichée tant qu'aucune nouvelle série n'est commencée.
    let derniere: Serie?
    /// Créneau de la prochaine mesure dans cette série (encadré).
    let prochain: Creneau?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let serie = serie ?? derniere {
                let terminee = self.serie == nil
                HStack(alignment: .firstTextBaseline) {
                    Text(terminee ? "Dernière série, terminée le \(Formats.date(serie.date(jour: Tension.joursParSerie)))"
                                  : "Série commencée le \(Formats.date(serie.debut))")
                        .font(.title3.bold()).foregroundStyle(Color.titreSection)
                    if serie.simulation { Text("SIMULATION").font(.caption.bold()).foregroundStyle(Niveau.jaune.texte) }
                    Spacer()
                    Text("\(serie.mesures.count)/18 mesures").foregroundStyle(.secondary)
                }
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                    GridRow {
                        Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        ForEach(1...Tension.joursParSerie, id: \.self) { j in
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Jour \(j)").font(.headline)
                                Text(Formats.jourSemaine(serie.date(jour: j))).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    ForEach(Seance.allCases, id: \.self) { s in
                        GridRow(alignment: .center) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(s == .matin ? "Matin" : "Soir").font(.headline)
                                Text(Formats.fenetre(s).replacingOccurrences(of: "entre ", with: ""))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .fixedSize()
                            .frame(width: 92, alignment: .leading)
                            ForEach(1...Tension.joursParSerie, id: \.self) { j in
                                HStack(spacing: 4) {
                                    ForEach(1...Tension.mesuresParSeance, id: \.self) { n in
                                        let cr = Creneau(jour: j, seance: s, n: n)
                                        CaseMesure(mesure: serie.mesure(cr), prochaine: cr == prochain)
                                    }
                                }
                            }
                        }
                    }
                }
                .fixedSize()
                Text(terminee ? "Série complète, archivée (Archives, ⇧⌘A ; rapport PDF, ⌘R). La prochaine série commencera "
                                + "par une mesure du matin, \(Formats.fenetre(.matin))."
                              : Formats.reste(serie)).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if serie.complete { TableauMoyennes(serie: serie) }
            } else {
                Text("Aucune série en cours").font(.title3.bold()).foregroundStyle(Color.titreSection)
                Text("La série commence par une mesure du matin. Créneaux de l'application : matin \(Formats.fenetre(.matin)), "
                     + "soir \(Formats.fenetre(.soir)). Puis 3 mesures matin et soir pendant 3 jours (règle des 3). "
                     + "Une séance manquée fait recommencer la série.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Legende()
        }
    }
}

/// Une mesure : faite (couleur du niveau, heure) ou à faire (gris).
private struct CaseMesure: View {
    let mesure: Mesure?
    let prochaine: Bool

    var body: some View {
        let niveau = mesure.map { Niveau(sys: $0.sys, dia: $0.dia) } ?? .gris
        VStack(spacing: 1) {
            if let m = mesure {
                Text("\(m.sys)/\(m.dia)").font(.callout.monospacedDigit().bold()).lineLimit(1).minimumScaleFactor(0.8)
                Text(Formats.heure(m.date) + (m.pouls.map { " · \($0)" } ?? "")).font(.caption2.monospacedDigit()).lineLimit(1)
            } else {
                Text(prochaine ? "prochaine" : "à faire").font(.caption)
            }
        }
        .foregroundStyle(mesure == nil ? Color.secondary : niveau.texte)
        .frame(width: 64, height: 42)
        .background(mesure == nil ? Color.gray.opacity(0.12) : niveau.fond, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(prochaine ? Color.accentColor : .clear, lineWidth: 2))
        .help(mesure.map { "\(Formats.jourMoisHeure($0.date)) : \($0.sys)/\($0.dia)" + ($0.pouls.map { ", pouls \($0)" } ?? "") } ?? "")
    }
}

/// Moyennes d'une série complète : une ligne par jour, puis les 3 jours.
struct TableauMoyennes: View {
    let serie: Serie
    var body: some View {
        let m = MoyennesSerie(serie)
        VStack(alignment: .leading, spacing: 8) {
            Text("Moyennes").font(.title3.bold()).foregroundStyle(Color.titreSection)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    Text("")
                    Text("Matin").bold(); Text("Soir").bold(); Text("Journée").bold(); Text("Pouls").bold()
                }
                .foregroundStyle(Color.titreSection)
                ForEach(1...Tension.joursParSerie, id: \.self) { j in
                    GridRow {
                        Text("Jour \(j) (\(Formats.jourSemaine(serie.date(jour: j))))")
                        let ma = m.seance(jour: j, .matin), so = m.seance(jour: j, .soir), jo = m.jour(j)
                        CelluleTension(sys: ma.sys, dia: ma.dia)
                        CelluleTension(sys: so.sys, dia: so.dia)
                        CelluleTension(sys: jo.sys, dia: jo.dia)
                        Text(Formats.nombre(jo.pouls)).monospacedDigit()
                    }
                }
                GridRow {
                    Text("3 jours").bold()
                    CelluleTension(sys: m.matin.sys, dia: m.matin.dia, gras: true)
                    CelluleTension(sys: m.soir.sys, dia: m.soir.dia, gras: true)
                    CelluleTension(sys: m.total.sys, dia: m.total.dia, gras: true)
                    Text(Formats.nombre(m.total.pouls)).monospacedDigit().bold()
                }
            }
            let n = m.total.niveau
            Message(texte: "Moyenne totale \(Formats.tension(m.total.sys, m.total.dia)) mmHg (≈ \(Formats.cmHg(m.total.sys, m.total.dia))) : "
                         + "\(n.verdict) de 135/85 mmHg.",
                    niveau: n)
        }
    }
}

/// Légende des niveaux.
struct Legende: View {
    @Environment(AppModele.self) private var modele

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                pastille(.vert, "sous 130/80 (13/8)")
                pastille(.jaune, "130-134 / 80-84")
                pastille(.rouge, "135/85 et plus (13,5/8,5)")
            }
            Text("Seuil de l'automesure (HAS, SFHTA) : moyenne ≥ 135/85 mmHg (13,5/8,5). Valeurs en mmHg, comme sur le "
                 + "tensiomètre ; en France on dit souvent « 13/8 » pour 130/80. "
                 + (modele.simulation ? "Ceci est une SIMULATION : séries d'essai, à ne pas montrer au médecin."
                                      : "Ce relevé n'est pas un diagnostic : à montrer au médecin, avec toutes les mesures."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
    }

    private func pastille(_ n: Niveau, _ t: String) -> some View {
        Text(t).font(.caption).foregroundStyle(n.texte)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(n.fond, in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Bas de fenêtre : bouton « Fermer » à droite (même place dans toutes les fenêtres).
struct BarreFermer: View {
    let fermer: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                Spacer()
                Button("Fermer", action: fermer).keyboardShortcut(.cancelAction).help("Fermer la fenêtre (⌘W ou Échap)")
            }
            .padding(12)
        }
    }
}
