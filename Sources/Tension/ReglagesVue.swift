// ReglagesVue.swift : fenêtre Réglages (⌘,) : identité de la personne mesurée.
// Les créneaux sont fixes, comme tension.sh (matin 07:00–09:00, soir 19:00–22:00).
import SwiftUI
import TensionCore

struct ReglagesVue: View {
    var body: some View {
        IdentiteVue(mode: .reglages)
            .padding(20)
            .frame(width: 500)
    }
}
