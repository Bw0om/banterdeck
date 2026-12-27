import SwiftUI
import UIKit

/// Versjonssjekken: når appen åpnes, spør den serveren om den er ny nok (/api/versjon). Er den for gammel, legger
/// «Oppdater»-skjermen seg over alt, så ingen blir sittende med en app som ikke virker mot serveren lenger.
/// Byggnummeret settes av GitHub når TestFlight-bygget lages; et bygg fra Xcode eller simulatoren (1) stoppes aldri.
@MainActor
enum Versjon {
    static var bygg: Int { Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0 }
    private static var sistSpurt: Date = .distantPast
    private static var viser: Bool = false
    private static var lytter: NSObjectProtocol?

    /// Kalles én gang når skallet er oppe. Spør med en gang, og igjen når appen hentes fram (høyst én gang i timen).
    static func start() {
        if lytter != nil { return }
        lytter = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in await sjekk() }
        }
        Task { @MainActor in await sjekk() }
    }

    private static func sjekk() async {
        guard bygg > 1, !viser, Date().timeIntervalSince(sistSpurt) > 3600 else { return }
        let d: [String: Any] = await Konto.delt.api("api/versjon")
        // Ingen kontakt eller en feil på serveren stopper ingen
        guard d["feil"] == nil, let min = (d["min"] as? NSNumber)?.intValue else { return }
        sistSpurt = Date()
        guard bygg < min, !viser else { return }
        let en: Bool = SkallViewController.delt?.spraak == "en"
        let h = UIHostingController(rootView: OppdaterSkjerm(lenke: d["lenke"] as? String ?? "", engelsk: en))
        h.modalPresentationStyle = .fullScreen
        h.isModalInPresentation = true
        // Skallet er ikke på skjermen ennå: prøv igjen neste gang appen hentes fram
        guard let topp = MenyVis.topp(), topp.viewIfLoaded?.window != nil else { sistSpurt = .distantPast; return }
        viser = true
        topp.present(h, animated: true)
    }
}

private struct OppdaterSkjerm: View {
    let lenke: String
    let engelsk: Bool
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text(T("Appen må oppdateres", "The app needs an update").uppercased())
                .font(.archivo(38, vekt: 900)).tracking(-0.5).fixedSize(horizontal: false, vertical: true)
            Text(T("Denne versjonen er for gammel til å spille med de andre. Hent den nye, så er du med igjen.",
                   "This version is too old to play with the others. Get the new one and you’re back in."))
                .font(.archivo(18, vekt: 700)).fixedSize(horizontal: false, vertical: true)
            Button(action: aapne) {
                Text(T("Oppdater", "Update").uppercased()).font(.archivo(18, vekt: 900))
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Tema.gul))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 16).fill(Tema.morkBlekk).offset(x: 4, y: 4))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("oppdater")
            Text(T("Du har bygg ", "You have build ") + "\(Versjon.bygg)").font(.archivo(13, vekt: 600)).opacity(0.7)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundColor(Tema.morkBlekk)
        .background(Tema.oransje.ignoresSafeArea())
    }

    private func aapne() {
        Haptikk.valg()
        if let u = URL(string: lenke), !lenke.isEmpty { UIApplication.shared.open(u) }
    }
}
