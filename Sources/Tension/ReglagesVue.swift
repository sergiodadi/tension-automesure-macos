// ReglagesVue.swift : fenêtre Réglages (⌘,) : identité de la personne mesurée.
// Les créneaux sont fixes (matin 06:00–10:00, soir 19:00–23:00).
import SwiftUI
import TensionCore

struct ReglagesVue: View {
    var body: some View {
        IdentiteVue(mode: .reglages)
            .padding(20)
            .frame(width: 500)
    }
}
