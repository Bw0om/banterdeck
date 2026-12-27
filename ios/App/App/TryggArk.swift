import SwiftUI
import UIKit

/// Den du sier fra om eller blokkerer, slik serveren kan finne dem. Telefonen kjenner aldri konto-id-er: i en fest
/// pekes de ut med plassen i rommet, hjemme sammen med leilighetsadressen, og ellers med brukernavnet.
struct TryggMaal {
    var navn: String
    var rom: String = ""
    var spiller: String = ""
    var pid: String = ""
    /// Leiligheten dere står i sammen (eierens adresse): da legger serveren ved det de sist skrev der
    var hjem: String = ""
    /// Meldingen det gjelder (nummeret i praten), og det som sto i den
    var nr: Int = 0
    var sitat: String = ""

    var kropp: [String: Any] {
        var k: [String: Any] = [:]
        if !rom.isEmpty && !spiller.isEmpty {
            k["rom"] = rom
            k["spiller"] = spiller
        } else if !pid.isEmpty {
            k["pid"] = pid
            if !hjem.isEmpty { k["hjem"] = hjem }
        } else {
            k["navn"] = navn
        }
        if nr > 0 { k["nr"] = nr }
        return k
    }

    /// Er dere et sted der det blir skrevet (fest eller hjemme sammen)?
    var harPrat: Bool { (!rom.isEmpty && !spiller.isEmpty) || !hjem.isEmpty }
}

struct Blokkert: Identifiable, Equatable {
    let pid: String
    let navn: String
    let tid: String
    var id: String { pid.isEmpty ? navn : pid }
}

struct TryggSvar {
    var ok: Bool = false
    var blokkert: Bool = false
    /// En gjest uten konto: skjult på denne telefonen så lenge dere er i rommet
    var gjest: Bool = false
    var melding: String = ""
}

/// Rapporter og blokker. Serveren (/api/trygg) avgjør alt; her ligger lista over dem du har blokkert, og hvem i rommet
/// du er i som ikke skal synes i praten – blokkert av deg, eller som har blokkert deg (telefonen får ikke vite hvilken).
@Observable
final class Trygg {
    static let delt = Trygg()

    var blokkerte: [Blokkert] = []
    @ObservationIgnored private var pider: Set<String> = []
    @ObservationIgnored private var skjult: Set<String> = []
    @ObservationIgnored private var lokalt: Set<String> = []
    @ObservationIgnored private var romKode: String = ""
    @ObservationIgnored private var romFolk: String = ""
    @ObservationIgnored private var sagt: [String: (nr: Int, tekst: String)] = [:]

    /// Skal det denne spilleren i rommet skriver, holdes unna skjermen?
    func erSkjult(spiller: String) -> Bool { skjult.contains(spiller) || lokalt.contains(spiller) }
    func erSkjult(pid: String) -> Bool { pider.contains(pid) }

    /// Det en spiller sist skrev (til «Rapporter meldingen»)
    func husk(_ hvem: String, nr: Int, tekst: String) {
        if !hvem.isEmpty && !tekst.isEmpty { sagt[hvem] = (nr, tekst) }
    }
    func sist(_ hvem: String) -> (nr: Int, tekst: String)? { sagt[hvem] }

    /// Rommet du er i, og hvem som er der. Spør serveren på nytt når noen kommer eller går.
    func rom(_ kode: String, folk: [String]) {
        let n: String = folk.sorted().joined(separator: ",")
        if kode == romKode && n == romFolk { return }
        if kode != romKode { skjult = []; lokalt = []; sagt = [:] }
        romKode = kode
        romFolk = n
        if !kode.isEmpty { hent() }
    }

    func hent() {
        let kode: String = romKode
        Task { @MainActor in
            guard Konto.delt.innlogget else { return }
            let d: [String: Any] = await Konto.delt.api("api/trygg", sporring: kode.isEmpty ? [:] : ["rom": kode])
            if d["feil"] != nil { return }
            self.les(d)
            if !kode.isEmpty && kode == self.romKode { self.skjult = Set(d["skjult"] as? [String] ?? []) }
        }
    }

    private func les(_ d: [String: Any]) {
        guard let raa = d["blokkerte"] as? [[String: Any]] else { return }
        let ny: [Blokkert] = raa.map { Blokkert(pid: $0["pid"] as? String ?? "", navn: $0["navn"] as? String ?? "", tid: $0["tid"] as? String ?? "") }
        pider = Set(ny.map { $0.pid }.filter { !$0.isEmpty })
        if ny != blokkerte { blokkerte = ny }
    }

    @MainActor
    func send(_ hva: String, _ m: TryggMaal, ekstra: [String: Any] = [:]) async -> TryggSvar {
        let en: Bool = TryggVis.en
        guard Konto.delt.innlogget else { return TryggSvar(melding: en ? "Log in first." : "Logg inn først.") }
        var k: [String: Any] = m.kropp
        k["hva"] = hva
        for (n, v) in ekstra { k[n] = v }
        let d: [String: Any] = await Konto.delt.api("api/trygg", post: k, lang: en ? "en" : "no")
        if d["feil"] != nil { return TryggSvar(melding: d["melding"] as? String ?? (en ? "That didn’t work." : "Det gikk ikke.")) }
        les(d)
        var s = TryggSvar(ok: true)
        s.blokkert = (d["blokkert"] as? NSNumber)?.boolValue ?? false
        s.gjest = (d["gjest"] as? NSNumber)?.boolValue ?? false
        if !m.spiller.isEmpty && m.rom == romKode {
            if s.blokkert { skjult.insert(m.spiller) }
            if s.gjest { lokalt.insert(m.spiller) }
        }
        // Vennskapet er borte på serveren: vennelista leses på nytt
        if s.blokkert { await Venner.delt.hent() }
        return s
    }

    @MainActor
    func opphev(_ b: Blokkert) async -> String {
        let m = TryggMaal(navn: b.navn, pid: b.pid)
        let s: TryggSvar = await send("opphev", m)
        if s.ok { hent() }
        return s.melding
    }

    /// Figuren du peker på i rommet: hjemme sammen er det adressen deres, i en fest plassen i rommet
    @MainActor
    static func maal(figur id: String, navn: String) -> TryggMaal? {
        var m: TryggMaal
        if let h = EtasjeStyring.felles.tryggHjem(id) {
            m = h
            if m.navn.isEmpty { m.navn = navn }
        } else {
            let r: RomStyring = RomStyring.delt
            guard r.aktiv, !r.lobby.kode.isEmpty else { return nil }
            let p: RomFolk? = r.lobby.folk.first { $0.id == id }
            if p?.meg == true { return nil }
            m = TryggMaal(navn: navn.isEmpty ? (p?.navn ?? "") : navn, rom: r.lobby.kode, spiller: id)
        }
        if m.navn.isEmpty { m.navn = TryggVis.T("spilleren", "the player") }
        if let s = delt.sist(id) { m.nr = s.nr; m.sitat = s.tekst }
        return m
    }
}

// MARK: - Åpne arkene, uansett hvor du står

@MainActor
enum TryggVis {
    static var en: Bool { SkallViewController.delt?.spraak == "en" }
    static func T(_ no: String, _ en: String) -> String { self.en ? en : no }

    private static func topp() -> UIViewController? {
        var v: UIViewController? = SkallViewController.delt
        while let p = v?.presentedViewController, !p.isBeingDismissed { v = p }
        return v
    }

    private static func ark<V: View>(_ innhold: V) {
        let h = UIHostingController(rootView: innhold)
        if let s = h.sheetPresentationController {
            s.detents = [.large()]
            s.prefersGrabberVisible = true
        }
        topp()?.present(h, animated: true)
    }

    private static func innlogget() -> Bool {
        if Konto.delt.innlogget { return true }
        SkallViewController.delt?.visToast(T("Logg inn for å rapportere eller blokkere.", "Log in to report or block."))
        return false
    }

    static func rapporter(_ m: TryggMaal, etter: (() -> Void)? = nil) {
        guard innlogget() else { return }
        ark(TryggArk(maal: m, steg: .skjema, engelsk: en, etter: etter))
    }

    static func blokker(_ m: TryggMaal, etter: (() -> Void)? = nil) {
        guard innlogget() else { return }
        ark(TryggArk(maal: m, steg: .blokkerer, engelsk: en, etter: etter))
    }

    /// Fingeren ble holdt på en figur eller bobla deres
    static func meny(_ m: TryggMaal, fra visning: UIView, punkt: CGPoint, profil: (() -> Void)?) {
        Haptikk.trykk(.medium)
        let a = UIAlertController(title: m.navn, message: m.sitat.isEmpty ? nil : "«" + m.sitat + "»", preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: m.sitat.isEmpty ? T("Rapporter", "Report") : T("Rapporter meldingen", "Report the message"), style: .default) { _ in rapporter(m) })
        a.addAction(UIAlertAction(title: T("Blokker ", "Block ") + m.navn, style: .destructive) { _ in blokker(m) })
        if let profil { a.addAction(UIAlertAction(title: T("Se profilen", "View profile"), style: .default) { _ in profil() }) }
        a.addAction(UIAlertAction(title: T("Avbryt", "Cancel"), style: .cancel))
        a.popoverPresentationController?.sourceView = visning
        a.popoverPresentationController?.sourceRect = CGRect(x: punkt.x, y: punkt.y, width: 1, height: 1)
        topp()?.present(a, animated: true)
    }
}

// MARK: - Felles utseende

private struct TryggKort: ViewModifier {
    var farge: Color = Tema.kort
    func body(content: Content) -> some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(farge))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 16).fill(Tema.morkBlekk).offset(x: 4, y: 4))
    }
}

private struct TryggKnapp: View {
    let tekst: String
    var farge: Color = Tema.gul
    var body: some View {
        Text(tekst.uppercased()).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity).frame(height: 52)
            .foregroundColor(Tema.morkBlekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(farge))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 4, y: 4))
            .contentShape(Rectangle())
    }
}

private func tryggEtikett(_ tekst: String) -> some View {
    Text(tekst.uppercased()).font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
}

// MARK: - Rapporter-arket, og det som står igjen når noen er blokkert

struct TryggArk: View {
    enum Steg { case skjema, blokkerer, ferdig }

    let maal: TryggMaal
    @State var steg: Steg
    let engelsk: Bool
    var etter: (() -> Void)? = nil

    @Environment(\.dismiss) private var lukk
    @State private var grunn: String = "prat"
    @State private var tekst: String = ""
    @State private var ogsaaBlokker: Bool = true
    @State private var sender: Bool = false
    @State private var feil: String = ""
    @State private var svar = TryggSvar()
    @State private var rapportert: Bool = false
    /// Noen ble blokkert eller skjult: den som åpnet arket får vite det når arket er borte (ikke før – da ville arket under tatt dette med seg)
    @State private var utfort: Bool = false

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var grunner: [(String, String)] {
        [("prat", T("Stygg eller truende prat", "Nasty or threatening chat")),
         ("navn", T("Støtende navn eller motto", "Offensive name or motto")),
         ("juks", T("Juks i bytte eller på markedet", "Cheating in a trade or on the market")),
         ("annet", T("Noe annet", "Something else"))]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch steg {
                case .skjema: skjema
                case .blokkerer: blokkerer
                case .ferdig: ferdig
                }
            }
            .padding(.horizontal, 18).padding(.top, 26).padding(.bottom, 30)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .task { if steg == .blokkerer { await blokkerNaa() } }
        .onDisappear { if utfort { utfort = false; etter?() } }
    }

    // MARK: Skjemaet

    @ViewBuilder private var skjema: some View {
        Text(T("Rapporter ", "Report ") + maal.navn).font(.archivo(28, vekt: 900)).fixedSize(horizontal: false, vertical: true)
        tryggEtikett(T("Hva gjelder det?", "What is it about?"))
        VStack(spacing: 8) {
            ForEach(grunner, id: \.0) { g in
                Button(action: { Haptikk.valg(); grunn = g.0 }) {
                    HStack(spacing: 10) {
                        Circle().fill(grunn == g.0 ? Tema.morkBlekk : Color.clear).frame(width: 12, height: 12)
                            .padding(4).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                        Text(g.1).font(.archivo(16, vekt: 800)).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 50)
                    .foregroundColor(Tema.morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 14).fill(grunn == g.0 ? Tema.gul : Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("rapport-" + g.0)
                .accessibilityAddTraits(grunn == g.0 ? .isSelected : [])
            }
        }
        if maal.harPrat {
            tryggEtikett(T("Dette blir med", "This is included"))
            VStack(alignment: .leading, spacing: 6) {
                if !maal.sitat.isEmpty { Text("«" + maal.sitat + "»").font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
                Text(maal.sitat.isEmpty
                     ? T("De 20 siste meldingene fra ", "The last 20 messages from ") + maal.navn + T(" her dere er nå.", " where you are now.")
                     : T("Pluss de 20 siste meldingene fra ", "Plus the last 20 messages from ") + maal.navn + T(" her dere er nå.", " where you are now."))
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(Tema.morkBlekk)
            .modifier(TryggKort(farge: .white))
        }
        tryggEtikett(T("Vil du si mer? (valgfritt)", "Want to add more? (optional)"))
        VStack(alignment: .trailing, spacing: 4) {
            TextField(T("Skriv her", "Write here"), text: $tekst, axis: .vertical)
                .lineLimit(3...6).font(.archivo(16, vekt: 700)).foregroundColor(Tema.morkBlekk)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
                .onChange(of: tekst) { _, ny in if ny.count > 300 { tekst = String(ny.prefix(300)) } }
                .accessibilityIdentifier("rapport-tekst")
            Text("\(tekst.count) / 300").font(.archivo(12, vekt: 700)).opacity(0.6).monospacedDigit()
        }
        Toggle(isOn: $ogsaaBlokker) {
            Text(T("Blokker ", "Block ") + maal.navn + T(" også", " too")).font(.archivo(16, vekt: 800))
        }
        .tint(Tema.oransje)
        Text(maal.navn + T(" får ikke vite hvem som har rapportert.", " is not told who reported."))
            .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
        if !feil.isEmpty { Text(feil).font(.archivo(14, vekt: 800)).foregroundColor(Tema.kortRod).fixedSize(horizontal: false, vertical: true) }
        Button(action: sendRapport) { TryggKnapp(tekst: sender ? T("Sender …", "Sending…") : T("Send rapporten", "Send the report")) }
            .buttonStyle(.plain).disabled(sender).accessibilityIdentifier("rapport-send")
        Button(action: { lukk() }) {
            Text(T("Avbryt", "Cancel")).font(.archivo(16, vekt: 800)).frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("rapport-avbryt")
    }

    private func sendRapport() {
        if sender { return }
        sender = true
        feil = ""
        let ekstra: [String: Any] = ["grunn": grunn, "tekst": tekst.trimmingCharacters(in: .whitespacesAndNewlines), "blokker": ogsaaBlokker]
        Task { @MainActor in
            let s: TryggSvar = await Trygg.delt.send("rapporter", maal, ekstra: ekstra)
            sender = false
            if !s.ok { feil = s.melding; Haptikk.melding(.error); return }
            Haptikk.melding(.success)
            svar = s
            rapportert = true
            steg = .ferdig
            if s.blokkert || s.gjest { utfort = true }
        }
    }

    // MARK: Bare blokker

    @ViewBuilder private var blokkerer: some View {
        if feil.isEmpty {
            HStack(spacing: 10) {
                ProgressView().tint(Tema.blekk)
                Text(T("Blokkerer ", "Blocking ") + maal.navn + " …").font(.archivo(17, vekt: 800))
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)
        } else {
            Text(feil).font(.archivo(17, vekt: 800)).fixedSize(horizontal: false, vertical: true)
            Button(action: { Task { await blokkerNaa() } }) { TryggKnapp(tekst: T("Prøv igjen", "Try again")) }.buttonStyle(.plain)
            Button(action: { lukk() }) {
                Text(T("Lukk", "Close")).font(.archivo(16, vekt: 800)).frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @MainActor
    private func blokkerNaa() async {
        if sender { return }
        sender = true
        feil = ""
        let s: TryggSvar = await Trygg.delt.send("blokker", maal)
        sender = false
        if !s.ok { feil = s.melding; Haptikk.melding(.error); return }
        Haptikk.melding(.success)
        svar = s
        steg = .ferdig
        utfort = true
    }

    // MARK: Ferdig

    private var overskrift: String {
        if svar.blokkert { return maal.navn + T(" er blokkert", " is blocked") }
        if svar.gjest { return maal.navn + T(" er skjult", " is hidden") }
        return T("Rapporten er sendt", "The report is sent")
    }

    @ViewBuilder private var ferdig: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(overskrift).font(.archivo(24, vekt: 900)).fixedSize(horizontal: false, vertical: true)
            if rapportert {
                Text((svar.blokkert || svar.gjest ? T("Rapporten er sendt. ", "The report is sent. ") : "") + T("Takk for at du sa fra.", "Thanks for telling us."))
                    .font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundColor(Tema.morkBlekk)
        .modifier(TryggKort(farge: Tema.mint))

        if svar.blokkert {
            tryggEtikett(T("Dette gjelder nå", "This applies now"))
            VStack(alignment: .leading, spacing: 12) {
                punkt(T("Prat", "Chat"), T("Dere ser ikke det den andre skriver.", "You don’t see what the other writes."))
                punkt(T("Leiligheten", "The apartment"), T("Dere kan ikke besøke hverandre, og står ikke i hverandres lister.", "You can’t visit each other, and aren’t in each other’s lists."))
                punkt(T("Bytte, gaver og venner", "Trades, gifts and friends"), T("Vennskapet er fjernet. Dere kan ikke bytte eller gi gaver.", "The friendship is removed. You can’t trade or give gifts."))
                punkt(T("Markedet", "The market"), T("Dere ser ikke det den andre selger.", "You don’t see what the other sells."))
                punkt(T("Fest i samme rom", "Party in the same room"), T("Dere kan fortsatt havne i samme fest, men uten å se hverandres prat.", "You can still end up in the same party, but without seeing each other’s chat."))
            }
            .foregroundColor(Tema.morkBlekk)
            .modifier(TryggKort(farge: .white))
            Text(maal.navn + T(" får ikke beskjed. Du kan angre under Deg → Blokkerte.", " is not told. You can undo it under You → Blocked."))
                .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
        } else if svar.gjest {
            Text(T("En gjest uten konto kan ikke blokkeres for godt. Du ser ikke det de skriver så lenge dere er i dette rommet.",
                   "A guest without an account can’t be blocked for good. You won’t see what they write while you’re in this room."))
                .font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        } else {
            Text(T("Vi leser rapporter innen 24 timer.", "We read reports within 24 hours."))
                .font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        }
        Button(action: { lukk() }) { TryggKnapp(tekst: T("Ferdig", "Done")) }
            .buttonStyle(.plain).accessibilityIdentifier("trygg-ferdig")
    }

    private func punkt(_ tittel: String, _ under: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(tittel).font(.archivo(15, vekt: 900))
            Text(under).font(.archivo(14, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Deg → Blokkerte

struct BlokkerteArk: View {
    let engelsk: Bool
    @Environment(\.dismiss) private var lukk
    @State private var opptatt: String = ""
    @State private var feil: String = ""
    let m: Trygg = Trygg.delt

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    private func dato(_ iso: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var d: Date? = f.date(from: iso)
        if d == nil { f.formatOptions = [.withInternetDateTime]; d = f.date(from: iso) }
        guard let d else { return "" }
        let ut = DateFormatter()
        ut.locale = Locale(identifier: engelsk ? "en_GB" : "nb_NO")
        ut.dateFormat = "d. MMM yyyy"
        return ut.string(from: d)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(T("Blokkerte", "Blocked")).font(.archivo(30, vekt: 900))
                    Spacer()
                    Button(action: { lukk() }) {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .heavy)).frame(width: 44, height: 44)
                            .foregroundColor(Tema.morkBlekk)
                            .background(Circle().fill(Color.white)).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain).accessibilityLabel(T("Lukk", "Close")).accessibilityIdentifier("blokkerte-lukk")
                }
                if m.blokkerte.isEmpty {
                    Text(T("Du har ikke blokkert noen.", "You haven’t blocked anyone.")).font(.archivo(16, vekt: 700)).opacity(0.7)
                } else {
                    VStack(spacing: 10) {
                        ForEach(m.blokkerte) { b in rad(b) }
                    }
                    Text(T("Opphever du, kan dere se hverandre igjen. Vennskapet kommer ikke tilbake av seg selv.",
                           "If you unblock, you can see each other again. The friendship doesn’t come back by itself."))
                        .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                }
                if !feil.isEmpty { Text(feil).font(.archivo(14, vekt: 800)).foregroundColor(Tema.kortRod).fixedSize(horizontal: false, vertical: true) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(T("Noe som ikke er greit?", "Something that’s not okay?")).font(.archivo(16, vekt: 900))
                    Text(T("Hold fingeren på en figur i rommet, eller åpne profilkortet deres, for å rapportere eller blokkere. Vi leser rapporter innen 24 timer.",
                           "Hold your finger on a figure in the room, or open their profile card, to report or block. We read reports within 24 hours."))
                        .font(.archivo(14, vekt: 600)).fixedSize(horizontal: false, vertical: true)
                    Text(T("Haster det? Skriv til post@mittvors.no.", "Urgent? Write to post@mittvors.no."))
                        .font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
                .foregroundColor(Tema.morkBlekk)
                .modifier(TryggKort(farge: Tema.gul))
            }
            .padding(.horizontal, 18).padding(.top, 22).padding(.bottom, 30)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        .onAppear { m.hent() }
    }

    private func rad(_ b: Blokkert) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(b.navn.isEmpty ? T("Uten navn", "No name") : b.navn).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                let d: String = dato(b.tid)
                if !d.isEmpty { Text(T("Blokkert ", "Blocked ") + d).font(.archivo(13, vekt: 600)).opacity(0.65) }
            }
            Spacer(minLength: 6)
            Button(action: { opphev(b) }) {
                Text(opptatt == b.id ? "…" : T("Opphev", "Unblock")).font(.archivo(14, vekt: 900))
                    .padding(.horizontal, 14).frame(height: 40)
                    .foregroundColor(Tema.morkBlekk)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Tema.lys))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(!opptatt.isEmpty).accessibilityIdentifier("opphev-" + b.id)
        }
        .foregroundColor(Tema.morkBlekk)
        .modifier(TryggKort(farge: .white))
    }

    private func opphev(_ b: Blokkert) {
        if !opptatt.isEmpty { return }
        opptatt = b.id
        feil = ""
        Task { @MainActor in
            let f: String = await Trygg.delt.opphev(b)
            opptatt = ""
            if f.isEmpty { Haptikk.melding(.success) } else { feil = f; Haptikk.melding(.error) }
        }
    }
}
