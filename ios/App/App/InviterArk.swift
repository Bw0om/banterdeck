import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

/// «Inviter»: romkoden på en avgangstavle (flippene blafrer på plass), QR-koden, og veien til TV-en og delingsarket.
/// Koden står ikke på festskjermen – bare her og på TV-en.
struct InviterArk: View {
    var m: RomLobbyModell
    /// Hvor langt flippene har kommet (teller opp til alle står stille)
    @State private var steg: Int = 0
    @State private var visTV: Bool = false
    @Environment(\.accessibilityReduceMotion) private var roligere: Bool
    @Environment(\.dismiss) private var lukk

    private static let tegn: [Character] = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    private var kode: [Character] { Array(m.kode) }
    /// Flis i lander etter 6 + 5·i steg
    private func lander(_ i: Int) -> Int { 6 + i * 5 }
    private var slutt: Int { lander(max(0, kode.count - 1)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(m.T("Inviter til festen", "Invite to the party").uppercased()).font(.archivo(24, vekt: 900)).tracking(-0.5)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    Button(action: { lukk() }) { Text(m.T("Lukk", "Close")).font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                        .buttonStyle(.plain)
                }
                .padding(.top, 18)
                tavle
                qrRad
                if m.erVert && m.tvKoblet { tvKobletBoks } else if visTV { tvBoks }
                if m.erVert && !visTV && !m.tvKoblet {
                    knapp(m.T("Vis på TV", "Show on TV"), fyll: Tema.gul) {
                        Haptikk.valg()
                        RomStyring.delt.lagTvPin()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) { visTV = true }
                    }
                    .accessibilityIdentifier("inviter-tv")
                }
                knapp(m.T("Del lenke", "Share link"), fyll: Tema.lys) { RomStyring.delt.inviter() }
                    .accessibilityIdentifier("inviter-del")
            }
            .padding(.horizontal, 18).padding(.bottom, 24)
        }
        .background(Tema.lys.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .task { await blafre() }
    }

    /// Flippene blar seg fram til riktig tegn, én etter én fra venstre
    @MainActor private func blafre() async {
        if roligere { steg = slutt; return }
        while steg < slutt {
            try? await Task.sleep(nanoseconds: 55_000_000)
            if Task.isCancelled { return }
            steg += 1
            if (0..<kode.count).contains(where: { lander($0) == steg }) { Haptikk.trykk() }
        }
    }

    private func tegnFor(_ i: Int) -> Character {
        if steg >= lander(i) || i >= kode.count { return i < kode.count ? kode[i] : " " }
        return Self.tegn[(steg * 7 + i * 13) % Self.tegn.count]
    }

    // MARK: Avgangstavla

    private var tavle: some View {
        let klokke: String = Date().formatted(date: .omitted, time: .shortened)
        let hvor: String = m.vertNavn.isEmpty ? m.T("Festen", "The party") : m.T("Til: ", "To: ") + m.vertNavn
        let antall: String = "\(m.folk.count) " + m.T("om bord", "on board")
        return VStack(spacing: 12) {
            HStack {
                Text(m.T("Avgang · spor 1", "Departure · track 1").uppercased())
                Spacer()
                Text(klokke)
            }
            .font(.archivo(12, vekt: 900)).tracking(1.5).foregroundColor(Self.flappTekst)
            HStack(spacing: 8) {
                ForEach(0..<kode.count, id: \.self) { i in flis(tegnFor(i)) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(m.T("Romkode ", "Room code ") + m.kode)
            .accessibilityIdentifier("romkode")
            HStack {
                Text(hvor).lineLimit(1)
                Spacer(minLength: 8)
                Text("● " + antall).foregroundColor(Tema.mint)
            }
            .font(.archivo(13, vekt: 700)).foregroundColor(Color(red: 0.81, green: 0.78, blue: 0.72))
        }
        .padding(16)
        .background(ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 4, y: 4)
            RoundedRectangle(cornerRadius: 14).fill(Tema.tavle)
            RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3)
        })
    }

    private static let flapp = Color(red: 0.165, green: 0.161, blue: 0.18)        // #2A292E
    private static let flappTekst = Color(red: 1, green: 0.878, blue: 0.478)      // #FFE07A

    /// Én flis: mørk flate, gul skrift og en tynn strek midt på
    private func flis(_ c: Character) -> some View {
        Text(String(c)).font(.archivo(52, vekt: 900)).foregroundColor(Self.flappTekst)
            .minimumScaleFactor(0.5).lineLimit(1)
            .frame(maxWidth: 62).frame(height: 78)
            .background(RoundedRectangle(cornerRadius: 7).fill(Self.flapp))
            .overlay(Rectangle().fill(Color(red: 0.04, green: 0.04, blue: 0.05)).frame(height: 2))
    }

    // MARK: QR og TV

    private var qrRad: some View {
        HStack(alignment: .center, spacing: 14) {
            Group {
                if let b = Self.qr("https://mittvors.no/" + m.kode) { Image(uiImage: b).interpolation(.none).resizable().scaledToFit() } else { Color.clear }
            }
            .frame(width: 116, height: 116).padding(8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 3))
            .accessibilityLabel(m.T("QR-kode til festen", "QR code for the party"))
            Text(m.T("Skann med kameraet, eller gå til mittvors.no og skriv koden. Har de appen, åpnes den rett i festen.",
                     "Scan with the camera, or go to mittvors.no and enter the code. If they have the app, it opens straight into the party."))
                .font(.archivo(15, vekt: 600)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tvBoks: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(m.T("Vis på TV", "Show on TV").uppercased()).font(.archivo(13, vekt: 900)).tracking(1.5)
            Text(m.T("Speil telefonen, så tar appen over TV-en", "Mirror your phone and the app takes over the TV")).font(.archivo(17, vekt: 900))
            Text(m.T("1. Sveip ned fra øverst til høyre og trykk Skjermspeiling.", "1. Swipe down from the top right and tap Screen Mirroring."))
            Text(m.T("2. Velg TV-en. Storskjermen kommer opp av seg selv.", "2. Pick the TV. The big screen comes up by itself."))
            Text(m.T("Telefonen din beholder knappene og hemmelighetene.", "Your phone keeps the buttons and the secrets.")).opacity(0.75)
            Rectangle().fill(Tema.morkBlekk.opacity(0.15)).frame(height: 2).padding(.vertical, 4)
            Text(m.T("Ingen Apple TV?", "No Apple TV?")).font(.archivo(15, vekt: 900))
            Text(m.T("Åpne mittvors.no/tv på TV-en eller en PC, og skriv romkoden ", "Open mittvors.no/tv on the TV or a laptop, and enter the room code ") + m.kode + m.T(" og PIN-koden under.", " and the PIN below."))
            Text(m.skjermPin.isEmpty ? "· · · · · ·" : m.skjermPin).font(.archivo(30, vekt: 900)).tracking(6)
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Tema.gul))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                .accessibilityLabel("PIN " + m.skjermPin)
            Text(m.T("TV-en viser romkoden stort, og leiligheten med alle som er inne.", "The TV shows the room code large, and the apartment with everyone inside."))
                .opacity(0.75)
        }
        .font(.archivo(14, vekt: 600))
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    /// TV-en er koblet til og viser festen: si hvor bilde og lyd går, og la verten prøve lyden
    private var tvKobletBoks: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(m.T("TV-en viser festen", "The TV is showing the party").uppercased()).font(.archivo(20, vekt: 900))
            tvLinje(m.T("Bilde", "Picture"), m.T("Storskjermen", "The big screen"))
            tvLinje(m.T("Lyd", "Sound"), m.T("Kommer fra TV-en", "Comes from the TV"))
            tvLinje(m.T("Telefonen", "The phone"), m.T("Holder seg våken", "Stays awake"))
            Text(m.T("Låser du telefonen eller slår av speilingen, går TV-en tilbake til sitt eget bilde.", "If you lock the phone or stop mirroring, the TV goes back to its own picture."))
                .opacity(0.8)
            knapp(m.T("Prøv lyden på TV-en", "Test the sound on the TV"), fyll: .white) { Lyd.spill("fanfare") }
                .accessibilityIdentifier("inviter-tv-lyd")
        }
        .font(.archivo(14, vekt: 600))
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.mint))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func tvLinje(_ hva: String, _ verdi: String) -> some View {
        HStack { Text(hva); Spacer(minLength: 8); Text(verdi).font(.archivo(14, vekt: 900)) }
    }

    private func knapp(_ tekst: String, fyll: Color, _ gjor: @escaping () -> Void) -> some View {
        Button(action: gjor) {
            Text(tekst.uppercased()).font(.archivo(18, vekt: 900)).tracking(0.5)
                .frame(maxWidth: .infinity).frame(height: 56)
                .background(ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 4, y: 4)
                    RoundedRectangle(cornerRadius: 14).fill(fyll)
                    RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3)
                })
        }
        .buttonStyle(.plain)
    }

    /// QR-koden tegnes på telefonen (ingen nett-tjeneste)
    private static var qrLager: [String: UIImage] = [:]
    private static func qr(_ tekst: String) -> UIImage? {
        // Tavla blar rundt 26 ganger mens arket åpner seg: koden tegnes én gang
        if let b = qrLager[tekst] { return b }
        let b: UIImage? = qrTegn(tekst)
        if let b { qrLager = [tekst: b] }
        return b
    }
    private static func qrTegn(_ tekst: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(tekst.utf8)
        filter.correctionLevel = "M"
        guard let ut = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(ut, from: ut.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
