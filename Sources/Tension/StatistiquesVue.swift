// StatistiquesVue.swift : fenêtre « Statistiques » : séries complètes, évolution, par année,
// par mois, par série ; bouton PDF.
import SwiftUI
import Charts
import TensionCore

struct StatistiquesVue: View {
    @Environment(AppModele.self) private var modele
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        VStack(spacing: 0) {
          Group {
            if let st = modele.statistiques {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Resume(st: st)
                        if st.series.count > 1 { Evolution(st: st) }
                        TableauGroupes(titre: "Par année", lignes: st.parAn.map { ("\($0.cle)", $0.nombreSeries, $0.agregat) })
                        TableauGroupes(titre: "Par mois",
                                       lignes: st.parMois.map { (Formats.moisAnnee($0.cle), $0.nombreSeries, $0.agregat) })
                        TableauSeries(st: st)
                        Legende()
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                }
            } else if let e = modele.erreurStatistiques {
                ContentUnavailableView("Lecture impossible", systemImage: "exclamationmark.triangle", description: Text(e))
            } else {
                ContentUnavailableView("Aucune série complète", systemImage: "chart.xyaxis.line",
                                       description: Text("Les statistiques portent sur les séries terminées de 18 mesures."))
            }
          }
          .frame(maxHeight: .infinity)
          BarreFermer { dismissWindow(id: "statistiques") }
        }
        .navigationTitle(modele.simulation ? "Statistiques (simulation)" : "Statistiques")
        .toolbar {
            Button {
                if modele.preparerRapportStatistiques() { openWindow(id: "rapport") }
            } label: { Label("Rapport PDF", systemImage: "doc.richtext") }
                .disabled(modele.statistiquesIndisponibles != nil)
                .help(modele.statistiquesIndisponibles ?? "PDF des statistiques : aperçu, enregistrement, impression")
        }
        .frame(minWidth: 760, minHeight: 600)
        .onAppear { modele.rafraichir() }
    }
}

/// Bandeau de synthèse : séries, période, nom, moyenne générale.
private struct Resume: View {
    @Environment(AppModele.self) private var modele
    let st: Statistiques

    var body: some View {
        let g = st.global
        let n = st.series.count
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Statistiques").font(.title.bold())
                Text("\(n) série(s) complète(s) de 18 mesures · \(g.n) mesures · du \(Formats.date(st.series[0].debut)) "
                     + "au \(Formats.date(st.series[n - 1].date(jour: Tension.joursParSerie)))")
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color.bandeau, in: RoundedRectangle(cornerRadius: 8))
            if let i = modele.identiteAffichee {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nom : \(i.nomAffiche)").font(.headline)
                    if !modele.naissanceAffichee.isEmpty { Text(modele.naissanceAffichee).font(.callout) }
                }
                .foregroundStyle(Color.nomTexte)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Color.nomFond, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.nomTexte, lineWidth: 1))
            }
            let d = st.derniere!.agregat
            VStack(alignment: .leading, spacing: 4) {
                Text("Moyenne générale : \(Formats.tension(g.sys, g.dia)) mmHg (≈ \(Formats.cmHg(g.sys, g.dia)))").font(.title2.bold())
                Text("Dernière série \(Formats.tension(d.sys, d.dia, separateur: "/")) · séries ≥ 135/85 : \(st.auDessus)/\(n) · "
                     + "pouls moyen \(Formats.nombre(g.pouls)) · matins \(Formats.tension(g.matin.sys, g.matin.dia, separateur: "/")) · "
                     + "soirs \(Formats.tension(g.soir.sys, g.soir.dia, separateur: "/"))")
                    .font(.callout)
            }
            .foregroundStyle(g.niveau.texte)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(g.niveau.fond, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(g.niveau.texte, lineWidth: 1))
            .textSelection(.enabled)
        }
    }
}

/// Courbes systolique et diastolique moyennes par série, seuils 135 et 85.
private struct Evolution: View {
    let st: Statistiques

    struct Point: Identifiable {
        let id: String
        let rang: Int
        let libelle: String
        let courbe: String
        let valeur: Double
    }

    var body: some View {
        let ps = st.parSerie
        let points = ps.enumerated().flatMap { (i, p) -> [Point] in
            let l = Formats.moisCourt(p.serie.debut)
            return [Point(id: "s\(i)", rang: i, libelle: l, courbe: "Systolique", valeur: p.agregat.sys ?? 0),
                    Point(id: "d\(i)", rang: i, libelle: l, courbe: "Diastolique", valeur: p.agregat.dia ?? 0)]
        }
        let lo = min((ps.compactMap(\.agregat.dia).min() ?? 70) - 5, 70)
        let hi = max((ps.compactMap(\.agregat.sys).max() ?? 145) + 5, 145)
        VStack(alignment: .leading, spacing: 6) {
            Text("Évolution").font(.title3.bold()).foregroundStyle(Color.titreSection)
            Text("Systolique (foncé) et diastolique (clair) moyennes par série — seuils en rouge")
                .font(.caption).foregroundStyle(.secondary)
            Chart {
                ForEach(points) { p in
                    LineMark(x: .value("Série", p.rang), y: .value("mmHg", p.valeur), series: .value("Courbe", p.courbe))
                        .foregroundStyle(by: .value("Courbe", p.courbe))
                        .symbol(.circle)
                        .symbolSize(20)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                }
                ForEach([(Tension.seuilSys, "135"), (Tension.seuilDia, "85")], id: \.0) { (v, l) in
                    RuleMark(y: .value("Seuil", v))
                        .foregroundStyle(Niveau.rouge.texte)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .annotation(position: .trailing, alignment: .leading) {
                            Text(l).font(.caption2).foregroundStyle(Niveau.rouge.texte)
                        }
                }
            }
            .chartForegroundStyleScale(["Systolique": Color(hex: "#2f5d8a"), "Diastolique": Color(hex: "#7a9cc6")])
            .chartLegend(.hidden)
            .chartYScale(domain: lo...hi)
            .chartXScale(domain: -0.5...(Double(ps.count) - 0.5))
            .chartYAxis { AxisMarks(position: .leading) }
            .chartXAxis {
                AxisMarks(values: Array(0..<ps.count)) { v in
                    AxisTick()
                    AxisValueLabel(collisionResolution: .disabled) {
                        if let i = v.as(Int.self), i < ps.count { Text(Formats.moisCourt(ps[i].serie.debut)) }
                    }
                }
            }
            .padding(.trailing, 8)
            .frame(height: 220)
        }
    }
}

/// Tableau « Par année » ou « Par mois ».
private struct TableauGroupes: View {
    let titre: String
    let lignes: [(String, Int, Agregat)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titre).font(.title3.bold()).foregroundStyle(Color.titreSection)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    Text("")
                    Text("Séries").bold().gridColumnAlignment(.trailing)
                    Text("Matin").bold(); Text("Soir").bold(); Text("Moyenne").bold(); Text("Pouls").bold()
                    Text("Min – max sys").bold()
                }
                .foregroundStyle(Color.titreSection)
                ForEach(Array(lignes.enumerated()), id: \.offset) { _, l in
                    let a = l.2
                    GridRow {
                        Text(l.0)
                        Text("\(l.1)").monospacedDigit()
                        CelluleTension(sys: a.matin.sys, dia: a.matin.dia)
                        CelluleTension(sys: a.soir.sys, dia: a.soir.dia)
                        CelluleTension(sys: a.sys, dia: a.dia)
                        Text(Formats.nombre(a.pouls)).monospacedDigit()
                        Text("\(a.min?.sys ?? 0) – \(a.max?.sys ?? 0)").monospacedDigit()
                    }
                }
            }
            .fixedSize()
        }
    }
}

/// Tableau « Par série », avec l'écart de systolique avec la série précédente.
private struct TableauSeries: View {
    let st: Statistiques

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Par série").font(.title3.bold()).foregroundStyle(Color.titreSection)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                GridRow {
                    Text("Début").bold()
                    Text("Matin").bold(); Text("Soir").bold(); Text("Moyenne").bold(); Text("Pouls").bold()
                    Text("Écart sys (vs série préc.)").bold()
                }
                .foregroundStyle(Color.titreSection)
                ForEach(Array(st.parSerie.enumerated()), id: \.offset) { _, p in
                    let a = p.agregat
                    GridRow {
                        Text(Formats.date(p.serie.debut)).monospacedDigit()
                        CelluleTension(sys: a.matin.sys, dia: a.matin.dia)
                        CelluleTension(sys: a.soir.sys, dia: a.soir.dia)
                        CelluleTension(sys: a.sys, dia: a.dia)
                        Text(Formats.nombre(a.pouls)).monospacedDigit()
                        Text(p.ecartSys.map { Formats.ecart($0) } ?? "—").monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
            .fixedSize()
        }
    }
}
