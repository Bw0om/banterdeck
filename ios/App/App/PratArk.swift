import SwiftUI

/// Én melding i praten
struct PratMelding: Identifiable, Equatable {
    let id: Int
    let navn: String
    let tekst: String
    let meg: Bool
}

/// Praten: meldingene fra alle som er her, og ett felt å skrive i. Det du sender står også som boble over figuren din
/// hos alle (og på TV-en i en fest). Hatefulle ord vises ikke – i en fest koster de en slurk (serveren avgjør).
/// Brukes både i festen og når venner er i samme leilighet utenom fest.
struct PratArk: View {
    let meldinger: () -> [PratMelding]
    let sendTekst: (String) -> Void
    var vist: (Bool) -> Void = { _ in }
    var engelsk: Bool = false
    @State private var tekst: String = ""
    @FocusState private var skriver: Bool
    @Environment(\.dismiss) private var lukk

    /// Så lang kan en melding være (samme som serveren)
    private static let maks: Int = 140
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(T("Praten", "Chat").uppercased()).font(.archivo(24, vekt: 900)).tracking(-0.5)
                Spacer(minLength: 8)
                Button(action: { lukk() }) { Text(T("Lukk", "Close")).font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 18).padding(.top, 18)
            liste
            felt
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { vist(true) }
        .onDisappear { vist(false) }
    }

    private var liste: some View {
        let prat: [PratMelding] = meldinger()
        return ScrollViewReader { rull in
            ScrollView {
                VStack(spacing: 8) {
                    if prat.isEmpty {
                        Text(T("Ingen har skrevet noe ennå.", "Nobody has written anything yet."))
                            .font(.archivo(15, vekt: 700)).opacity(0.65).frame(maxWidth: .infinity).padding(.top, 40)
                    }
                    ForEach(prat) { p in boble(p).id(p.id) }
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
            }
            .onAppear { if let s = prat.last { rull.scrollTo(s.id, anchor: .bottom) } }
            .onChange(of: prat.last?.id) { _, ny in
                guard let ny else { return }
                withAnimation(.easeOut(duration: 0.2)) { rull.scrollTo(ny, anchor: .bottom) }
            }
        }
    }

    private func boble(_ p: PratMelding) -> some View {
        HStack {
            if p.meg { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 2) {
                if !p.meg { Text(p.navn.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.65).lineLimit(1) }
                Text(p.tekst).font(.archivo(16, vekt: 600)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .foregroundColor(p.meg ? Tema.morkBlekk : Tema.blekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(p.meg ? Tema.gul : Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2))
            if !p.meg { Spacer(minLength: 40) }
        }
    }

    private var felt: some View {
        HStack(spacing: 8) {
            TextField(T("Skriv til de andre …", "Write to the others …"), text: $tekst)
                .font(.archivo(17, vekt: 600)).submitLabel(.send).focused($skriver)
                .padding(.horizontal, 14).frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 12).fill(Tema.kort))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.blekk, lineWidth: 2.5))
                .onChange(of: tekst) { _, ny in if ny.count > PratArk.maks { tekst = String(ny.prefix(PratArk.maks)) } }
                .onSubmit { send() }
                .accessibilityIdentifier("prat-felt")
            Button(action: { send() }) {
                Text(T("Send", "Send").uppercased()).font(.archivo(15, vekt: 900))
                    .padding(.horizontal, 16).frame(height: 48).foregroundColor(Tema.morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Tema.gul))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
            }
            .buttonStyle(.plain).accessibilityIdentifier("prat-send")
        }
        .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 12)
    }

    private func send() {
        let t: String = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        tekst = ""
        skriver = true
        sendTekst(t)
    }
}
