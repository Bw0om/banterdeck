import SwiftUI
import UIKit

/// Én melding i praten
struct PratMelding: Identifiable, Equatable {
    let id: Int
    let navn: String
    let tekst: String
    let meg: Bool
}

/// Skriv i rommet: tastaturet er oppe, og det du skriver står i bobla over figuren din mens du skriver (kjernen tegner
/// utkastet). Linja ligger rett over tastaturet med teller og «Send». Brukes i festen, i Stua-arket under en lek og når
/// venner er i samme leilighet. Hatefulle ord vises ikke – i en fest koster de en slurk (serveren avgjør).
struct SkriveLinje: View {
    @Binding var paa: Bool
    var engelsk: Bool = false
    let send: (String) -> Void
    @State private var tekst: String = ""
    @FocusState private var fokus: Bool

    /// Så lang kan en boble være: fire linjer à tjue tegn
    static let maks: Int = 80
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(T("Du skriver i bobla di", "You’re writing in your bubble")).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(tekst.count)" + T(" av ", " of ") + "\(SkriveLinje.maks)" + T(" tegn", " characters")).font(.archivo(13, vekt: 700)).opacity(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Selve feltet synes ikke: teksten står i bobla i rommet
            .background(
                TextField("", text: $tekst).focused($fokus).submitLabel(.send).onSubmit { sendNaa() }
                    .opacity(0.02).accessibilityIdentifier("skriv-felt")
            )
            Button(action: { sendNaa() }) {
                Text(T("Send", "Send").uppercased()).font(.archivo(15, vekt: 900))
                    .padding(.horizontal, 20).frame(height: 46).foregroundColor(Tema.morkBlekk)
                    .background(ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(Tema.morkBlekk).offset(x: 3, y: 3)
                        RoundedRectangle(cornerRadius: 12).fill(Tema.gul)
                        RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 3)
                    })
            }
            .buttonStyle(.plain).accessibilityIdentifier("skriv-send")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Tema.papir)
        .overlay(alignment: .top) { Rectangle().fill(Tema.blekk).frame(height: 3) }
        .foregroundColor(Tema.blekk)
        .onAppear {
            EtasjeStyring.felles.skriv("")
            // Feltet får fokus først når det står på skjermen (og et ark er ferdig med å gli opp)
            DispatchQueue.main.async { fokus = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { if !fokus { fokus = true } }
        }
        .onDisappear { EtasjeStyring.felles.skriv(nil) }
        .onChange(of: tekst) { _, ny in
            let kort: String = String(ny.prefix(SkriveLinje.maks))
            if kort != ny { tekst = kort }
            EtasjeStyring.felles.skriv(kort)
        }
        // Tastaturet er lagt bort: da er du ferdig med å skrive
        .onChange(of: fokus) { _, har in if !har { paa = false } }
    }

    private func sendNaa() {
        let t: String = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        tekst = ""
        if !t.isEmpty { Haptikk.valg(); send(t) }
        paa = false
    }
}

/// Snakkebobla øverst i en lek: åpner rommet med tastaturet klart. Tallet er det som er sagt siden du sist så rommet.
/// Ligger i DelUtKnapp, så alle lekene får den uten egne linjer.
struct PratKnapp: View {
    var body: some View {
        if RomStyring.delt.aktiv {
            let m: RomLobbyModell = RomStyring.delt.lobby
            Button(action: { RomStyring.delt.trykk("skriv-ark") }) {
                Image(systemName: "bubble.left.fill").font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 11).frame(height: 34)
                    .background(Capsule().fill(Tema.kort)).overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
                    .overlay(alignment: .topTrailing) {
                        if m.ulest > 0 {
                            Text("\(min(m.ulest, 99))").font(.archivo(11, vekt: 900)).foregroundColor(.white)
                                .padding(.horizontal, 5).frame(minWidth: 20, minHeight: 20)
                                .background(Capsule().fill(Tema.kortRod)).overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                                .offset(x: 7, y: -7)
                        }
                    }
            }
            .buttonStyle(.plain).accessibilityLabel(m.T("Si noe", "Say something")).accessibilityIdentifier("si-noe")
        }
    }
}

/// Det noen sa mens du er i en lek: hodet deres og bobla, rett under topplinja i noen sekunder
struct PratSprett: View {
    let navn: String
    let tekst: String
    let png: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Figur(png, 40)
                .frame(width: 46, height: 46).background(Circle().fill(Tema.mint)).clipShape(Circle())
                .overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
            VStack(alignment: .leading, spacing: 1) {
                Text(navn.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.65).lineLimit(1)
                Text(tekst).font(.archivo(15, vekt: 800)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundColor(Tema.morkBlekk)
            .background(ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 3, y: 3)
                RoundedRectangle(cornerRadius: 14).fill(Color.white)
                RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5)
            })
        }
        .padding(.trailing, 4).padding(.bottom, 4)
    }
}

@MainActor private var sprettVisning: UIView?
@MainActor private var sprettArbeid: DispatchWorkItem?

extension SkallViewController {
    /// Viser det som ble sagt under topplinja i leken. Trykk går rett gjennom til leken under.
    func visPratSprett(navn: String, tekst: String, png: String) {
        sprettVisning?.removeFromSuperview(); sprettArbeid?.cancel()
        let h = UIHostingController(rootView: PratSprett(navn: navn, tekst: tekst, png: png))
        h.sizingOptions = .intrinsicContentSize
        guard let boks: UIView = h.view else { return }
        boks.backgroundColor = .clear
        boks.isUserInteractionEnabled = false
        boks.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(boks)
        NSLayoutConstraint.activate([
            boks.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 54),
            boks.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            boks.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16)
        ])
        boks.alpha = 0; boks.transform = CGAffineTransform(translationX: 0, y: -10)
        UIView.animate(withDuration: 0.22) { boks.alpha = 1; boks.transform = .identity }
        sprettVisning = boks
        let arbeid = DispatchWorkItem { [weak boks] in
            UIView.animate(withDuration: 0.25, animations: { boks?.alpha = 0 }) { _ in boks?.removeFromSuperview() }
        }
        sprettArbeid = arbeid
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(min(7000, max(3500, tekst.count * 75))), execute: arbeid)
    }
}
