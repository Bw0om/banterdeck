import SwiftUI
import UIKit

/// Ett valg i en meny
struct MenyValg: Identifiable {
    let id: Int
    let tekst: String
    let symbol: String
    /// Noe som ikke kan angres, eller som tar deg ut (rød tekst)
    let farlig: Bool
    let gjor: () -> Void
}

/// Appens egen meny: et ark nederst med store rader i samme stil som resten av appen. Brukes der iPhonens grå
/// rullgardin sto før (de tre prikkene i rommet, hold på en figur, trykk på en navnelapp).
@MainActor
enum MenyVis {
    /// Det som ligger øverst på skjermen akkurat nå (et ark kan stå oppå et annet)
    static func topp() -> UIViewController? {
        var v: UIViewController? = SkallViewController.delt
        while let p = v?.presentedViewController, !p.isBeingDismissed { v = p }
        return v
    }

    /// Bygg lista med `valg("Tekst", "symbol") { … }`. Raden lukker menyen først og gjør så det den skal.
    static func vis(_ tittel0: String, under under0: String = "", lukk: String, _ bygg: (inout Liste) -> Void) {
        var l = Liste()
        bygg(&l)
        // Lista kan sette overskriften selv (når den avhenger av det som ble valgt)
        let tittel: String = l.tittel.isEmpty ? tittel0 : l.tittel
        let under: String = l.under.isEmpty ? under0 : l.under
        let valg: [MenyValg] = l.rader
        if valg.isEmpty { return }
        var vert: UIHostingController<MenyArk>? = nil
        let ark = MenyArk(tittel: tittel, under: under, lukk: lukk, valg: valg) { v in
            guard let h = vert else { v?.gjor(); return }
            h.dismiss(animated: true) { v?.gjor() }
        }
        let h = UIHostingController(rootView: ark)
        vert = h
        // Arket er akkurat så høyt som radene trenger
        let hoyde: CGFloat = 34 + (tittel.isEmpty ? 0 : 34) + (under.isEmpty ? 0 : 66) + CGFloat(valg.count + 1) * 64 + 8
        if let s = h.sheetPresentationController {
            s.detents = [.custom { ctx in min(hoyde, ctx.maximumDetentValue) }]
            s.prefersGrabberVisible = true
            s.preferredCornerRadius = 24
        }
        Haptikk.valg()
        topp()?.present(h, animated: true)
    }

    struct Liste {
        fileprivate(set) var rader: [MenyValg] = []
        var tittel: String = ""
        var under: String = ""
        mutating func valg(_ tekst: String, _ symbol: String, farlig: Bool = false, _ gjor: @escaping () -> Void) {
            rader.append(MenyValg(id: rader.count, tekst: tekst, symbol: symbol, farlig: farlig, gjor: gjor))
        }
    }
}

struct MenyArk: View {
    let tittel: String
    let under: String
    let lukk: String
    let valg: [MenyValg]
    /// nil = bare lukk
    let velg: (MenyValg?) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if !tittel.isEmpty { Text(tittel).font(.archivo(24, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6).padding(.bottom, 2) }
                if !under.isEmpty { Text(under).font(.archivo(15, vekt: 700)).opacity(0.75).lineLimit(3).fixedSize(horizontal: false, vertical: true).padding(.bottom, 4) }
                ForEach(valg) { v in
                    Button(action: { Haptikk.valg(); velg(v) }) {
                        HStack(spacing: 12) {
                            Image(systemName: v.symbol).font(.system(size: 16, weight: .bold)).frame(width: 28)
                            Text(v.tekst).font(.archivo(17, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14).frame(height: 56)
                        .foregroundColor(v.farlig ? Tema.kortRod : Tema.morkBlekk)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("meny-\(v.id)")
                }
                Button(action: { velg(nil) }) {
                    Text(lukk).font(.archivo(16, vekt: 800)).frame(maxWidth: .infinity).frame(height: 56).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("meny-lukk")
            }
            .padding(.horizontal, 16).padding(.top, 26)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
    }
}

extension View {
    /// Et spørsmål før noe skjer («Logge ut?»): appens meny med valgene, i stedet for iPhonens grå rullgardin
    func menySpor(_ vises: Binding<Bool>, _ tittel: String, under: String = "", lukk: String = "Avbryt", _ bygg: @escaping (inout MenyVis.Liste) -> Void) -> some View {
        onChange(of: vises.wrappedValue) { _, ny in
            guard ny else { return }
            vises.wrappedValue = false
            MenyVis.vis(tittel, under: under, lukk: lukk, bygg)
        }
    }

    /// Det samme når spørsmålet gjelder én bestemt ting (en gave, en vare): lista setter overskriften selv
    func menySpor<T>(_ valgt: Binding<T?>, lukk: String = "Avbryt", _ bygg: @escaping (T, inout MenyVis.Liste) -> Void) -> some View {
        onChange(of: valgt.wrappedValue != nil) { _, har in
            guard har, let t = valgt.wrappedValue else { return }
            valgt.wrappedValue = nil
            MenyVis.vis("", lukk: lukk) { l in bygg(t, &l) }
        }
    }
}
