import SwiftUI
import UIKit

/// En venn (eller en som har spurt, eller som du har spurt). `pid` er adressen til leiligheten deres.
struct Venn: Identifiable, Equatable {
    let pid: String
    let navn: String
    /// Er i sin egen leilighet akkurat nå
    var hjemme: Bool = false
    /// Figuren deres, slik serveren har den lagret (JSON-tekst). Tom = ingen lagret figur ennå.
    var fig: String = ""
    var id: String { pid }

    static func les(_ raa: Any?) -> [Venn] {
        let rader: [[String: Any]] = raa as? [[String: Any]] ?? []
        return rader.compactMap { (d: [String: Any]) -> Venn? in
            guard let pid = d["pid"] as? String, !pid.isEmpty else { return nil }
            let navn: String = d["navn"] as? String ?? ""
            var fig: String = ""
            if let f = d["fig"] as? [String: Any], JSONSerialization.isValidJSONObject(f),
               let data = try? JSONSerialization.data(withJSONObject: f, options: [.sortedKeys]) { fig = String(decoding: data, as: UTF8.self) }
            return Venn(pid: pid, navn: navn.isEmpty ? "Uten navn" : navn, hjemme: (d["hjemme"] as? NSNumber)?.boolValue == true, fig: fig)
        }
    }
}

/// Et bytte med en venn, slik serveren har det: ingenting flyttes før begge har godtatt
struct EkteBytte {
    let id: Int
    /// 0 = åpent, 1 = gjennomført, 2 = avbrutt
    let status: Int
    let navn: String
    let mitt: [EtasjeTing], deres: [EtasjeTing], sekk: [EtasjeTing]
    let okMeg: Bool, okDem: Bool
    /// Vorskroner: det du har lagt inn, det den andre har lagt inn, og det du sitter igjen med etter avgiften
    let krMitt: Int, krDeres: Int, krFaar: Int
    /// Det meste du kan legge inn nå (saldoen din og det som er igjen av dagens tak), og avgiften i prosent
    let krMaks: Int, avgift: Int

    init?(_ raa: Any?) {
        guard let d = raa as? [String: Any], let nr = d["id"] as? NSNumber else { return nil }
        id = nr.intValue
        status = (d["status"] as? NSNumber)?.intValue ?? 0
        let n: String = d["navn"] as? String ?? ""
        navn = n.isEmpty ? "vennen din" : n
        mitt = EtasjeTing.les(d["mitt"]); deres = EtasjeTing.les(d["deres"]); sekk = EtasjeTing.les(d["sekk"])
        okMeg = (d["okMeg"] as? NSNumber)?.boolValue ?? false
        okDem = (d["okDem"] as? NSNumber)?.boolValue ?? false
        krMitt = (d["krMitt"] as? NSNumber)?.intValue ?? 0
        krDeres = (d["krDeres"] as? NSNumber)?.intValue ?? 0
        krFaar = (d["krFaar"] as? NSNumber)?.intValue ?? 0
        krMaks = (d["krMaks"] as? NSNumber)?.intValue ?? 0
        avgift = (d["avgift"] as? NSNumber)?.intValue ?? 0
    }
}

/// Venner, gaver og bytte mellom ekte kontoer. Alt avgjøres på serveren (/api/venner): den eier Sekken, så ingen kan
/// gi bort eller bytte noe de ikke har. Gaver er bare ting fra Sekken; i et bytte kan begge også legge vorskroner.
@MainActor
@Observable
final class Venner {
    static let delt = Venner()

    var venner: [Venn] = []
    /// Forespørsler til deg, og dem du selv har sendt
    var inn: [Venn] = []
    var ut: [Venn] = []
    var bytte: EkteBytte? = nil
    /// Det som ligger i Sekken din og kan gis bort
    var sekk: [EtasjeTing] = []
    var melding: String = ""
    var opptatt: Bool = false
    @ObservationIgnored private var puls: Timer?
    @ObservationIgnored private var bytteKlokke: Timer?
    @ObservationIgnored private var bytteVises: Bool = false

    /// Ser etter forespørsler, gaver og bytter med jevne mellomrom, men bare mens leiligheten står på skjermen
    func start() {
        if puls != nil { return }
        let k = Timer(timeInterval: 30, repeats: true) { _ in
            Task { @MainActor in
                guard EtasjeStyring.felles.noenSynlig, UIApplication.shared.applicationState == .active else { return }
                await Venner.delt.hent()
            }
        }
        RunLoop.main.add(k, forMode: .common)
        puls = k
        Task { await hent() }
    }

    func hent() async {
        guard Konto.delt.innlogget else { return }
        let d: [String: Any] = await Konto.delt.api("api/venner")
        if d["feil"] != nil { return }
        les(d)
        // Gaver du har fått siden sist: beskjed, og Sekken leses på nytt
        let gaver: [[String: Any]] = d["gaver"] as? [[String: Any]] ?? []
        if let g = gaver.first {
            let fra: String = g["fra"] as? String ?? ""
            let ting: String = g["navn"] as? String ?? ""
            let flere: String = gaver.count > 1 ? " og \(gaver.count - 1) til" : ""
            // Uten avsender: en sjelden ting du har gjort deg fortjent til
            let premie: Bool = (g["premie"] as? NSNumber)?.boolValue == true
            SkallViewController.delt?.visToast(premie ? "🏆 Du har fått en sjelden ting: " + ting + flere : "🎁 " + (fra.isEmpty ? "En venn" : fra) + " ga deg " + ting + flere)
            Lyd.spill(premie ? "fanfare" : "mynt")
            Haptikk.melding(.success)
            EtasjeStyring.felles.oppfrisk(nil)
        }
        // En advarsel, eller beskjed om at praten er skrudd av (etter en rapport): vises én gang
        if let b = d["beskjed"] as? String, !b.isEmpty {
            SkallViewController.delt?.visToast(b)
            Haptikk.melding(.warning)
        }
        // Vorskroner betalt siden sist: oppdrag, ukeskista, invitasjoner og salg på markedet (etter en gave-beskjed, ikke oppå den)
        let varsler: [String] = d["varsler"] as? [String] ?? []
        if !varsler.isEmpty {
            let vent: Bool = !gaver.isEmpty
            Task { @MainActor in
                if vent { try? await Task.sleep(nanoseconds: 3_500_000_000) }
                SkallViewController.delt?.visToast(varsler.prefix(3).map { "🪙 " + $0 }.joined(separator: "\n"))
                Lyd.spill("mynt")
                Haptikk.melding(.success)
            }
            if gaver.isEmpty { EtasjeStyring.felles.oppfrisk(nil) }
        }
        await provVervKode()
        // En venn har startet et bytte med deg: vinduet kommer opp
        if let b = EkteBytte(d["bytte"]), b.status == 0 {
            bytte = b
            visBytte()
        }
    }

    // MARK: Invitasjonskode
    /// En kode fra en venn som ikke kunne registreres ennå (kontoen har ikke spilt med andre): prøves igjen av og til
    static let vervNokkel: String = "mv.vervKode"
    @ObservationIgnored private var sistVerv: Date = .distantPast

    /// Registrerer koden til vennen som inviterte deg. Svaret er teksten som skal vises.
    func brukVervKode(_ raa: String) async -> String {
        let kode: String = raa.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let d: [String: Any] = await Konto.delt.api("api/verv/fullfor", post: ["kode": kode])
        if d["feil"] == nil {
            UserDefaults.standard.removeObject(forKey: Venner.vervNokkel)
            Haptikk.melding(.success)
            return "Koden er registrert. Når dere har spilt 3 leker sammen, får dere 100 vorskroner hver."
        }
        let feil: String = d["feil"] as? String ?? ""
        if feil == "ikke-spilt" {
            UserDefaults.standard.set(kode, forKey: Venner.vervNokkel)
            return "Koden er lagret. Den registreres når du har spilt din første lek med andre."
        }
        if (d["ferdig"] as? NSNumber)?.boolValue == true { UserDefaults.standard.removeObject(forKey: Venner.vervNokkel) }
        Haptikk.melding(.error)
        switch feil {
        case "kode": return "Koden har seks tegn – bokstaver og tall."
        case "ukjent-kode": return "Fant ikke koden. Sjekk at den er skrevet riktig."
        case "seg-selv": return "Det er din egen kode."
        case "allerede": return "Du er allerede invitert av noen."
        default: return d["melding"] as? String ?? "Det gikk ikke. Prøv igjen."
        }
    }

    /// Prøver en lagret kode igjen, høyst hvert femte minutt
    private func provVervKode() async {
        guard let kode = UserDefaults.standard.string(forKey: Venner.vervNokkel), !kode.isEmpty,
              Date().timeIntervalSince(sistVerv) > 300 else { return }
        sistVerv = Date()
        let svar: String = await brukVervKode(kode)
        if UserDefaults.standard.string(forKey: Venner.vervNokkel) == nil, svar.hasPrefix("Koden er registrert") {
            SkallViewController.delt?.visToast(svar)
        }
    }

    private func les(_ d: [String: Any]) {
        let v: [Venn] = Venn.les(d["venner"]), i: [Venn] = Venn.les(d["inn"]), u: [Venn] = Venn.les(d["ut"])
        if v != venner { venner = v }
        if i != inn { inn = i }
        if u != ut { ut = u }
    }

    /// Sender en handling. Svaret er tomt hvis den ble avvist – da står grunnen i `melding`.
    private func send(_ kropp: [String: Any]) async -> [String: Any]? {
        opptatt = true
        defer { opptatt = false }
        let d: [String: Any] = await Konto.delt.api("api/venner", post: kropp)
        if d["feil"] != nil {
            melding = d["melding"] as? String ?? "Det gikk ikke. Prøv igjen."
            Haptikk.melding(.error)
            return nil
        }
        return d
    }

    func spor(navn: String) async {
        let n: String = navn.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        guard let d = await send(["hva": "spor", "navn": n]) else { return }
        les(d)
        let venn: Bool = (d["venn"] as? NSNumber)?.boolValue ?? false
        melding = venn ? "Dere er venner nå." : "Forespørselen er sendt."
        Haptikk.melding(.success)
    }

    /// En som er i samme fest som deg: serveren finner kontoen deres ut fra plassen i rommet
    func spor(rom: String, spiller: String, navn: String) async {
        guard Konto.delt.innlogget else { SkallViewController.delt?.visToast("Logg inn for å legge til venner."); return }
        let d: [String: Any] = await Konto.delt.api("api/venner", post: ["hva": "spor", "rom": rom, "spiller": spiller])
        if d["feil"] != nil {
            SkallViewController.delt?.visToast(d["melding"] as? String ?? "Det gikk ikke. Prøv igjen.")
            return
        }
        les(d)
        let venn: Bool = (d["venn"] as? NSNumber)?.boolValue ?? false
        SkallViewController.delt?.visToast(venn ? "Du og " + navn + " er venner nå." : "Venneforespørsel sendt til " + navn + ".")
        Haptikk.melding(.success)
    }

    func svar(_ v: Venn, godta: Bool) async {
        guard let d = await send(["hva": godta ? "godta" : "fjern", "pid": v.pid]) else { return }
        les(d)
        melding = ""
        Haptikk.valg()
    }

    func fjern(_ v: Venn) async {
        guard let d = await send(["hva": "fjern", "pid": v.pid]) else { return }
        les(d)
        melding = ""
    }

    /// Det som ligger i Sekken akkurat nå (serveren regner det ut)
    func hentSekk() async {
        let d: [String: Any] = await Konto.delt.api("api/venner", sporring: ["sekk": "1"])
        if d["feil"] == nil { sekk = EtasjeTing.les(d["sekk"]) }
    }

    func gi(_ v: Venn, _ ting: EtasjeTing) async -> Bool {
        guard let d = await send(["hva": "gi", "pid": v.pid, "ting": ting.id]) else { return false }
        EtasjeStyring.felles.oppfrisk(d["leilighet"] as? [String: Any])
        melding = ting.navn + " er gitt til " + v.navn + "."
        Haptikk.melding(.success)
        await hentSekk()
        return true
    }

    // MARK: Bytte

    func bytteStart(_ v: Venn) async {
        guard let d = await send(["hva": "bytte-start", "pid": v.pid]) else { return }
        guard let b = EkteBytte(d["bytte"]) else { return }
        melding = ""
        bytte = b
        visBytte()
    }

    /// Tilbudet ditt på nytt: `id` får én mer (eller én mindre). Endres tilbudet, må begge godta på nytt.
    func bytteEndre(_ id: String, _ hvor: Int) async {
        guard let b = bytte, b.status == 0 else { return }
        var ting: [String: Int] = [:]
        for t in b.mitt { ting[t.id] = t.n }
        ting[id] = max(0, (ting[id] ?? 0) + hvor)
        guard let d = await send(["hva": "bytte-legg", "ting": ting]) else { return }
        if let ny = EkteBytte(d["bytte"]) { bytte = ny }
        Haptikk.trykk()
    }

    /// Hvilket nummer av en opplagsting som går i byttet. Numrene du alt har valgt for de andre tingene, står som de er.
    func bytteNr(_ id: String, _ nr: Int) async {
        guard let b = bytte, b.status == 0 else { return }
        var ting: [String: Int] = [:]
        var numre: [String: [Int]] = [:]
        for t in b.mitt {
            ting[t.id] = t.n
            if !t.nr.isEmpty { numre[t.id] = t.id == id ? Array(([nr] + t.nr.filter { $0 != nr }).prefix(t.n)) : t.nr }
        }
        guard let d = await send(["hva": "bytte-legg", "ting": ting, "nr": numre]) else { return }
        if let ny = EkteBytte(d["bytte"]) { bytte = ny }
        Haptikk.trykk()
    }

    /// Vorskronene du legger i byttet: så mye mer eller mindre. Serveren avgjør om du får lov, og hva som er taket.
    func bytteKr(_ hvor: Int) async {
        guard let b = bytte, b.status == 0 else { return }
        var ting: [String: Int] = [:]
        for t in b.mitt { ting[t.id] = t.n }
        let ny: Int = max(0, min(b.krMitt + hvor, max(b.krMaks, b.krMitt)))
        if ny == b.krMitt { return }
        guard let d = await send(["hva": "bytte-legg", "ting": ting, "kr": ny]) else { return }
        melding = ""
        if let lest = EkteBytte(d["bytte"]) { bytte = lest }
        Haptikk.trykk()
    }

    func bytteOk(_ ok: Bool) async {
        guard let d = await send(["hva": "bytte-ok", "ok": ok]) else { await bytteLes(); return }
        if let ny = EkteBytte(d["bytte"]) { bytte = ny }
        if let l = d["leilighet"] as? [String: Any] { EtasjeStyring.felles.oppfrisk(l) }
        ferdigSjekk()
    }

    func bytteAvbryt() async {
        guard let b = bytte, b.status == 0 else { return }
        _ = await Konto.delt.api("api/venner", post: ["hva": "bytte-avbryt"])
        bytteSlutt()
    }

    /// Leser byttet på nytt (den andre kan ha lagt inn noe, godtatt eller gått)
    private func bytteLes() async {
        guard let b = bytte else { return }
        let d: [String: Any] = await Konto.delt.api("api/venner", sporring: ["bytte": String(b.id)])
        if d["feil"] != nil { return }
        guard let ny = EkteBytte(d["bytte"]) else { return }
        bytte = ny
        ferdigSjekk()
    }

    private func ferdigSjekk() {
        guard let b = bytte, b.status != 0 else { return }
        if b.status == 1 {
            SkallViewController.delt?.visToast("🤝 Byttet med " + b.navn + " er gjennomført.")
            Lyd.spill("bytt")
            Haptikk.melding(.success)
            EtasjeStyring.felles.oppfrisk(nil)
        } else {
            SkallViewController.delt?.visToast("Byttet med " + b.navn + " ble avbrutt.")
        }
        bytteSlutt()
    }

    private func bytteSlutt() {
        bytteKlokke?.invalidate()
        bytteKlokke = nil
        bytte = nil
    }

    /// Byttevinduet kommer opp (én gang), og byttet leses jevnlig så lenge det er åpent
    private func visBytte() {
        if bytteKlokke == nil {
            let k = Timer(timeInterval: 1.5, repeats: true) { _ in
                Task { @MainActor in await Venner.delt.bytteLes() }
            }
            RunLoop.main.add(k, forMode: .common)
            bytteKlokke = k
        }
        if bytteVises { return }
        bytteVises = true
        Venner.visArk(EkteBytteArk())
    }

    /// Vinduet ble lukket: et åpent bytte avbrytes
    func bytteLukket() {
        bytteVises = false
        Task { await bytteAvbryt() }
    }

    /// Legger et ark øverst på det som står på skjermen (også oppå et annet ark)
    static func visArk<V: View>(_ innhold: V) {
        guard let rot = SkallViewController.delt else { return }
        var topp: UIViewController = rot
        while let neste = topp.presentedViewController { topp = neste }
        let h = UIHostingController(rootView: innhold)
        if let sp = h.sheetPresentationController {
            sp.detents = [.large()]
            sp.prefersGrabberVisible = true
        }
        topp.present(h, animated: true)
    }
}

// MARK: - Felles utseende

private struct VennKort<Innhold: View>: View {
    @ViewBuilder var innhold: () -> Innhold
    var body: some View {
        innhold()
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Tema.lys))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 2.5))
    }
}

private func vennKnapp(_ tekst: String, gul: Bool) -> some View {
    Text(tekst).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
        .padding(.horizontal, 14).frame(height: 40)
        .foregroundColor(Tema.morkBlekk)
        .background(RoundedRectangle(cornerRadius: 10).fill(gul ? Tema.gul : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
}

/// En ting med bilde, navn og antall – til gavevelgeren og byttevinduet
private struct TingRad: View {
    let t: EtasjeTing
    var merke: String = ""
    var body: some View {
        let styring: EtasjeStyring = EtasjeStyring.felles
        HStack(spacing: 10) {
            ZStack {
                if let bilde = styring.minier[t.bildeId] { Image(uiImage: bilde).resizable().scaledToFit() } else { Color.clear }
            }
            .frame(width: 44, height: 44)
            .onAppear { styring.trengerMini(t.bildeId) }
            VStack(alignment: .leading, spacing: 1) {
                Text(t.navn).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.8)
                if !t.nrTekst.isEmpty { Text(t.nrTekst).font(.archivo(12, vekt: 800)).opacity(0.6).lineLimit(1).minimumScaleFactor(0.7) }
            }
            if t.n > 1 { Text("× \(t.n)").font(.archivo(13, vekt: 800)).opacity(0.6) }
            Spacer(minLength: 6)
            if !merke.isEmpty { Text(merke).font(.archivo(13, vekt: 900)).opacity(0.7) }
        }
        .padding(.vertical, 2).contentShape(Rectangle())
    }
}

/// Hodet til en venn, tegnet av den samme kjernen som leiligheten
private struct VennHode: View {
    let venn: Venn
    @State private var bilde: UIImage? = nil
    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            if let bilde { Image(uiImage: bilde).resizable().scaledToFill() }
        }
        .frame(width: 40, height: 40).clipShape(Circle())
        .overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2))
        .task(id: venn.fig) { bilde = FigurData.bilde(FigurTegner.png(venn.pid, fig: venn.fig, bredde: 44)) }
    }
}

// MARK: - Vennelista

/// Vennene dine: legg til med brukernavn, svar på forespørsler, besøk, gi en gave eller start et bytte
struct VennerArk: View {
    private var m: Venner { Venner.delt }
    @State private var navn: String = ""
    @State private var aapen: String = ""
    @State private var gaveTil: Venn? = nil
    @Environment(\.dismiss) private var lukk

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("VENNER").font(.archivo(24, vekt: 900)).tracking(-0.5)
                    Spacer(minLength: 8)
                    Button(action: { lukk() }) { Text("Lukk").font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                        .buttonStyle(.plain)
                }
                .padding(.top, 14)
                leggTil
                if !m.melding.isEmpty {
                    Text(m.melding).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
                if !m.inn.isEmpty { foresporsler }
                vennene
                if !m.ut.isEmpty { venter }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .task { m.melding = ""; await m.hent() }
        .sheet(item: $gaveTil) { v in GaveArk(venn: v) }
    }

    private var leggTil: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 8) {
                Text("LEGG TIL EN VENN").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                HStack(spacing: 8) {
                    TextField("Brukernavn", text: $navn)
                        .font(.archivo(16, vekt: 700)).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.send)
                        .padding(.horizontal, 12).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                        .onSubmit { sporNavn() }
                        .accessibilityIdentifier("venn-navn")
                    Button(action: { sporNavn() }) { vennKnapp("Legg til", gul: true) }
                        .buttonStyle(.plain).disabled(m.opptatt).accessibilityIdentifier("venn-legg-til")
                }
                Text("I en fest kan du også trykke på navnet til noen for å legge dem til.").font(.archivo(13, vekt: 600)).opacity(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sporNavn() {
        let n: String = navn
        navn = ""
        Task { await m.spor(navn: n) }
    }

    private var foresporsler: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                Text("VIL BLI VENN MED DEG").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                ForEach(m.inn) { v in
                    HStack(spacing: 8) {
                        Text(v.navn).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 6)
                        Button(action: { Task { await m.svar(v, godta: true) } }) { vennKnapp("Godta", gul: true) }.buttonStyle(.plain)
                        Button(action: { Task { await m.svar(v, godta: false) } }) { vennKnapp("Avslå", gul: false) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var vennene: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                Text("VENNENE DINE").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                if m.venner.isEmpty {
                    Text("Ingen venner ennå.").font(.archivo(15, vekt: 700)).opacity(0.7)
                }
                ForEach(m.venner) { v in
                    VStack(alignment: .leading, spacing: 8) {
                        Button(action: { withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) { aapen = aapen == v.pid ? "" : v.pid } }) {
                            HStack {
                                VennHode(venn: v)
                                Text(v.navn).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                                if v.hjemme {
                                    Text("HJEMME NÅ").font(.archivo(10, vekt: 900)).tracking(0.5).foregroundColor(Tema.morkBlekk)
                                        .padding(.horizontal, 7).padding(.vertical, 3)
                                        .background(Capsule().fill(Tema.mint)).overlay(Capsule().stroke(Tema.blekk, lineWidth: 1.5))
                                        .fixedSize()
                                }
                                Spacer(minLength: 6)
                                Image(systemName: aapen == v.pid ? "chevron.up" : "chevron.down").font(.system(size: 14, weight: .bold)).opacity(0.6)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if aapen == v.pid { valg(v) }
                    }
                }
            }
        }
    }

    private func valg(_ v: Venn) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button(action: { besok(v) }) { vennKnapp("Besøk", gul: true) }.buttonStyle(.plain)
                Button(action: { gaveTil = v }) { vennKnapp("Gi gave", gul: false) }.buttonStyle(.plain)
                Button(action: { Task { await m.bytteStart(v) } }) { vennKnapp("Bytt", gul: false) }.buttonStyle(.plain).disabled(m.opptatt)
            }
            Button(action: { Task { await m.fjern(v) } }) {
                Text("Fjern som venn").font(.archivo(13, vekt: 700)).underline().opacity(0.7).frame(minHeight: 36)
            }
            .buttonStyle(.plain)
        }
    }

    /// Besøket skjer i leiligheten bak arkene: alle ark lukkes først
    private func besok(_ v: Venn) {
        SkallViewController.delt?.dismiss(animated: true) {
            EtasjeStyring.felles.gaaInn(v.pid)
        }
    }

    private var venter: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                Text("VENTER PÅ SVAR").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                ForEach(m.ut) { v in
                    HStack(spacing: 8) {
                        Text(v.navn).font(.archivo(16, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 6)
                        Button(action: { Task { await m.fjern(v) } }) {
                            Text("Trekk tilbake").font(.archivo(13, vekt: 700)).underline().frame(minHeight: 40)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

// MARK: - Gave

/// Velg noe fra Sekken og gi det til en venn. Det er borte hos deg med en gang.
private struct GaveArk: View {
    let venn: Venn
    private var m: Venner { Venner.delt }
    @State private var valgt: EtasjeTing? = nil
    @State private var lastet: Bool = false
    @Environment(\.dismiss) private var lukk

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("GAVE TIL " + venn.navn.uppercased()).font(.archivo(22, vekt: 900)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 8)
                    Button(action: { lukk() }) { Text("Lukk").font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                        .buttonStyle(.plain)
                }
                .padding(.top, 14)
                if !m.melding.isEmpty {
                    Text(m.melding).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
                VennKort {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("SEKKEN DIN").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                        if m.sekk.isEmpty {
                            Text(lastet ? "Sekken er tom. Det som står ute i rommet, må du ta inn i Sekken før du kan gi det bort." : "Henter …")
                                .font(.archivo(15, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(m.sekk) { t in
                            Button(action: { valgt = t }) { TingRad(t: t, merke: "Gi") }.buttonStyle(.plain).disabled(m.opptatt)
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .task { m.melding = ""; await m.hentSekk(); lastet = true }
        .confirmationDialog("Gi bort?", isPresented: Binding(get: { valgt != nil }, set: { if !$0 { valgt = nil } }), titleVisibility: .visible, presenting: valgt) { t in
            Button("Gi " + t.navn + " til " + venn.navn) { Task { _ = await m.gi(venn, t) } }
            Button("Avbryt", role: .cancel) {}
        } message: { _ in
            Text("Gaven kan ikke tas tilbake.")
        }
    }
}

// MARK: - Bytte

/// Byttevinduet: begge legger inn ting fra Sekken, og ingenting flyttes før begge har godtatt.
/// Endrer en av dere tilbudet, må begge godta på nytt.
struct EkteBytteArk: View {
    private var m: Venner { Venner.delt }
    @Environment(\.dismiss) private var lukk

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let b = m.bytte {
                    HStack {
                        Text("BYTTE MED " + b.navn.uppercased()).font(.archivo(22, vekt: 900)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 8)
                        Button(action: { lukk() }) { Text("Avbryt").font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                            .buttonStyle(.plain).accessibilityIdentifier("bytte-avbryt")
                    }
                    .padding(.top, 14)
                    if !m.melding.isEmpty {
                        Text(m.melding).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                    }
                    side("DU GIR", b.mitt, tom: "Trykk på noe i Sekken for å legge det inn.", godtatt: b.okMeg, fjern: true, kr: b.krMitt)
                    side(b.navn.uppercased() + " GIR", b.deres, tom: "Ingenting ennå.", godtatt: b.okDem, fjern: false, kr: b.krDeres)
                    kroner(b)
                    Button(action: { Task { await m.bytteOk(!b.okMeg) } }) {
                        Text(b.okMeg ? "Angre" : "Godta byttet").font(.archivo(17, vekt: 900)).frame(maxWidth: .infinity).frame(height: 52)
                            .foregroundColor(Tema.morkBlekk)
                            .background(ZStack {
                                RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 3, y: 3)
                                RoundedRectangle(cornerRadius: 14).fill(b.okMeg ? Color.white : Tema.gul)
                                RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3)
                            })
                    }
                    .buttonStyle(.plain).disabled(m.opptatt || (b.mitt.isEmpty && b.deres.isEmpty && b.krMitt == 0 && b.krDeres == 0)).accessibilityIdentifier("bytte-godta")
                    Text(b.okMeg && !b.okDem ? "Venter på at " + b.navn + " godtar." : "Ingenting flyttes før dere begge har godtatt.")
                        .font(.archivo(13, vekt: 700)).opacity(0.8).frame(maxWidth: .infinity)
                    VennKort {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SEKKEN DIN").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                            if b.sekk.isEmpty { Text("Ikke mer i Sekken.").font(.archivo(15, vekt: 700)).opacity(0.7) }
                            ForEach(b.sekk) { t in
                                Button(action: { Task { await m.bytteEndre(t.id, 1) } }) { TingRad(t: t, merke: "Legg inn") }
                                    .buttonStyle(.plain).disabled(m.opptatt)
                            }
                        }
                    }
                } else {
                    Text("Byttet er over.").font(.archivo(17, vekt: 800)).frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .onAppear { m.melding = "" }
        .onDisappear { m.bytteLukket() }
        .onChange(of: m.bytte == nil) { _, borte in if borte { lukk() } }
    }

    /// Vorskronene du legger i byttet. Avgiften forsvinner ut av spillet, så den andre får litt mindre enn du gir.
    private func kroner(_ b: EkteBytte) -> some View {
        VennKort {
            VStack(alignment: .leading, spacing: 8) {
                Text("VORSKRONER FRA DEG").font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
                HStack(spacing: 8) {
                    ForEach([-100, -10, 10, 100], id: \.self) { (steg: Int) in
                        Button(action: { Task { await m.bytteKr(steg) } }) {
                            Text(steg > 0 ? "+\(steg)" : "\(steg)").font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity).frame(height: 44)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                        }
                        .buttonStyle(.plain)
                        .disabled(m.opptatt || (steg < 0 ? b.krMitt == 0 : b.krMitt >= b.krMaks))
                        .accessibilityIdentifier("bytte-kr-\(steg)")
                    }
                }
                Text("\(b.avgift) % av vorskronene forsvinner i avgift. Du kan legge inn opptil \(max(b.krMaks, b.krMitt)) nå.")
                    .font(.archivo(13, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func side(_ tittel: String, _ ting: [EtasjeTing], tom: String, godtatt: Bool, fjern: Bool, kr: Int) -> some View {
        VennKort {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(tittel).font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6).lineLimit(1)
                    Spacer(minLength: 6)
                    if godtatt { Text("✓ GODTATT").font(.archivo(12, vekt: 900)) }
                }
                if ting.isEmpty && kr == 0 { Text(tom).font(.archivo(15, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true) }
                if kr > 0, let b = m.bytte {
                    let etter: Int = fjern ? kr - Int((Double(kr) * Double(b.avgift) / 100).rounded(.up)) : b.krFaar
                    Text(fjern ? "\(kr) vorskroner (\(b.navn) får \(etter))" : "\(kr) vorskroner (du får \(etter))")
                        .font(.archivo(15, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(ting) { t in
                    if fjern {
                        Button(action: { Task { await m.bytteEndre(t.id, -1) } }) { TingRad(t: t, merke: "Ta ut") }.buttonStyle(.plain).disabled(m.opptatt)
                        // Du eier flere nummer enn du legger inn: velg hvilket som går
                        if t.egne.count > t.nr.count {
                            Menu {
                                ForEach(t.egne, id: \.self) { nr in
                                    Button(action: { Task { await m.bytteNr(t.id, nr) } }) {
                                        if t.nr.contains(nr) { Label("Nr. \(nr)", systemImage: "checkmark") } else { Text("Nr. \(nr)") }
                                    }
                                }
                            } label: {
                                Text("Velg nummer").font(.archivo(13, vekt: 900)).padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(Tema.kort, in: Capsule()).overlay(Capsule().stroke(Tema.blekk, lineWidth: 2))
                            }
                            .foregroundStyle(Tema.blekk).disabled(m.opptatt).accessibilityIdentifier("bytte-nr-" + t.id)
                        }
                    } else {
                        TingRad(t: t)
                    }
                }
            }
        }
    }
}

// MARK: - Oppdrag

fileprivate func oTall(_ x: Any?) -> Int { (x as? NSNumber)?.intValue ?? 0 }
fileprivate func oSann(_ x: Any?) -> Bool { (x as? NSNumber)?.boolValue ?? false }

/// Vorskroner-mynten (samme som i leiligheten) med et tall
private struct VMynt: View {
    let tekst: String
    var body: some View {
        HStack(spacing: 4) {
            Text("V").font(.archivo(11, vekt: 900)).foregroundColor(Tema.morkBlekk)
                .frame(width: 18, height: 18).background(Circle().fill(Tema.gul)).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 1.5))
            Text(tekst).font(.archivo(14, vekt: 900))
        }
        .fixedSize()
        .accessibilityLabel(tekst + " vorskroner")
    }
}

/// Overskriften øverst i et ark, med Lukk
private struct ArkTopp: View {
    let tittel: String
    let lukk: () -> Void
    var body: some View {
        HStack {
            Text(tittel).font(.archivo(24, vekt: 900)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 8)
            Button(action: lukk) { Text("Lukk").font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                .buttonStyle(.plain)
        }
        .padding(.top, 14)
    }
}

private func kortTittel(_ t: String) -> some View {
    Text(t).font(.archivo(12, vekt: 900)).tracking(1).opacity(0.6)
}

/// Ett oppdrag: tekst, fremdrift og hva det gir
private struct OppdragLinje: View {
    let o: [String: Any]
    var body: some View {
        let n: Int = oTall(o["n"]), mal: Int = max(1, oTall(o["mal"])), ferdig: Bool = oSann(o["ferdig"])
        let andel: CGFloat = CGFloat(min(n, mal)) / CGFloat(mal)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Text(o["tekst"] as? String ?? "").font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                if ferdig { Image(systemName: "checkmark.circle.fill").font(.system(size: 17, weight: .bold)).foregroundColor(Tema.morkBlekk) }
                VMynt(tekst: "+\(oTall(o["kr"]))")
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white)
                    Capsule().fill(ferdig ? Tema.mint : Tema.gul).frame(width: g.size.width * andel)
                }
                .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
            }
            .frame(height: 12)
            Text(ferdig ? "Ferdig – vorskronene er dine" : "\(n) av \(mal)").font(.archivo(12, vekt: 800)).opacity(0.65)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Dagens oppdrag, stempelkortet med ukeskista, ukens oppdrag og invitasjoner. Alt telles og betales på serveren.
struct OppdragArk: View {
    @State private var d: [String: Any] = [:]
    @State private var lastet: Bool = false
    @State private var kode: String = ""
    @State private var kodeSvar: String = ""
    @State private var sender: Bool = false
    @Environment(\.dismiss) private var lukk

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ArkTopp(tittel: "OPPDRAG", lukk: { lukk() })
                if !lastet {
                    Text("Henter …").font(.archivo(15, vekt: 700)).opacity(0.7)
                } else if d["feil"] != nil {
                    Text(d["melding"] as? String ?? "Fikk ikke hentet oppdragene. Prøv igjen.").font(.archivo(15, vekt: 800))
                } else {
                    dagens
                    stempelkort
                    ukens
                    inviter
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .task { await hent() }
    }

    private func hent() async {
        d = await Konto.delt.api("api/oppdrag")
        lastet = true
    }

    private var dagens: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("DAGENS OPPDRAG")
                OppdragLinje(o: d["dag"] as? [String: Any] ?? [:])
                Text("Nytt oppdrag hver morgen klokka 06.").font(.archivo(13, vekt: 600)).opacity(0.7)
            }
        }
        .accessibilityIdentifier("oppdrag-dag")
    }

    private var stempelkort: some View {
        let har: Int = oTall(d["stempler"]), maal: Int = max(1, oTall(d["maal"])), iDag: Bool = oSann(d["stempelIDag"])
        return VennKort {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    kortTittel("STEMPELKORTET")
                    Spacer(minLength: 6)
                    VMynt(tekst: "+\(oTall(d["kisteKr"]))")
                }
                HStack(spacing: 6) {
                    ForEach(0..<maal, id: \.self) { i in
                        ZStack {
                            Circle().fill(i < har ? Tema.gul : Color.white)
                            if i < har { Image(systemName: "checkmark").font(.system(size: 14, weight: .black)) }
                            else if i == maal - 1 { Image(systemName: "shippingbox.fill").font(.system(size: 13, weight: .bold)).opacity(0.5) }
                        }
                        .overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2))
                        .frame(maxWidth: 40).aspectRatio(1, contentMode: .fit)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(har) av \(maal) stempler")
                Text(iDag ? "Dagens stempel er tatt. Kom tilbake i morgen." : "Fullfør dagens oppdrag for å få et stempel.")
                    .font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                Text("\(maal) stempler – på hvilke dager du vil – åpner ukeskista.").font(.archivo(13, vekt: 600)).opacity(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("oppdrag-stempler")
    }

    private var ukens: some View {
        let liste: [[String: Any]] = d["uke"] as? [[String: Any]] ?? []
        return VennKort {
            VStack(alignment: .leading, spacing: 14) {
                kortTittel("UKENS OPPDRAG")
                ForEach(0..<liste.count, id: \.self) { i in OppdragLinje(o: liste[i]) }
                Text("Nye oppdrag hver mandag.").font(.archivo(13, vekt: 600)).opacity(0.7)
            }
        }
        .accessibilityIdentifier("oppdrag-uke")
    }

    private var inviter: some View {
        let v: [String: Any] = d["verv"] as? [String: Any] ?? [:]
        let minKode: String = v["kode"] as? String ?? ""
        let lenke: URL? = minKode.isEmpty ? nil : URL(string: "https://www.mittvors.no/no/?v=" + minKode)
        return VennKort {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    kortTittel("INVITER EN VENN")
                    Spacer(minLength: 6)
                    VMynt(tekst: "+\(oTall(v["kr"]))")
                }
                Text("Når en venn du inviterer har spilt \(oTall(v["leker"])) leker med deg, får dere \(oTall(v["kr"])) vorskroner hver.")
                    .font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                if !minKode.isEmpty {
                    HStack(spacing: 10) {
                        Text(minKode).font(.archivo(22, vekt: 900)).tracking(2).textSelection(.enabled)
                        Spacer(minLength: 6)
                        if let lenke {
                            ShareLink(item: lenke, message: Text("Bli med på vors i Mittvors! Koden min er " + minKode + ".")) {
                                vennKnapp("Del invitasjon", gul: true)
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("oppdrag-del")
                        }
                    }
                }
                Text("Brukt \(oTall(v["brukt"])) av \(oTall(v["maks"])) de siste 30 dagene.").font(.archivo(13, vekt: 600)).opacity(0.7)
                Divider().overlay(Tema.morkBlekk.opacity(0.3))
                kortTittel("HAR DU FÅTT EN KODE?")
                HStack(spacing: 8) {
                    TextField("Koden til vennen din", text: $kode)
                        .font(.archivo(16, vekt: 700)).textInputAutocapitalization(.characters).autocorrectionDisabled().submitLabel(.done)
                        .padding(.horizontal, 12).frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                        .onSubmit { brukKode() }
                        .accessibilityIdentifier("oppdrag-kode")
                    Button(action: { brukKode() }) { vennKnapp("Bruk", gul: false) }
                        .buttonStyle(.plain).disabled(sender || kode.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if !kodeSvar.isEmpty {
                    Text(kodeSvar).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityIdentifier("oppdrag-inviter")
    }

    private func brukKode() {
        let k: String = kode
        guard !k.trimmingCharacters(in: .whitespaces).isEmpty, !sender else { return }
        sender = true
        Task {
            kodeSvar = await Venner.delt.brukVervKode(k)
            sender = false
            if kodeSvar.hasPrefix("Koden er") { kode = "" }
        }
    }
}

// MARK: - Markedsplassen

/// En annonse, eller en ting i Sekken som kan selges
private struct Vare: Identifiable {
    let id: Int
    let ting: String, navn: String, selger: String
    let nr: Int?, av: Int
    let pris: Int, snitt: Int, butikk: Int, sjelden: Int
    let min: Bool, solgt: Bool, faar: Int
    /// Auksjon (nil = fast pris): startbud, høyeste bud (0 = ingen), slutt, om du leder, og minste neste bud
    let auksjon: Auksjon?
    struct Auksjon { let start: Int, bud: Int, minste: Int; let slutt: Date?; let leder: Bool }

    init(_ x: [String: Any]) {
        id = oTall(x["id"]); ting = x["ting"] as? String ?? ""; navn = x["navn"] as? String ?? ting
        selger = x["selger"] as? String ?? ""
        nr = (x["nr"] as? NSNumber)?.intValue; av = oTall(x["av"])
        pris = oTall(x["pris"]); snitt = oTall(x["snitt"]); butikk = oTall(x["butikk"]); sjelden = oTall(x["sjelden"])
        min = oSann(x["min"]); solgt = oSann(x["solgt"]); faar = oTall(x["faar"])
        if let a = x["auksjon"] as? [String: Any] {
            auksjon = Auksjon(start: oTall(a["start"]), bud: oTall(a["bud"]), minste: oTall(a["minste"]), slutt: Vare.dato(a["slutt"] as? String), leder: oSann(a["leder"]))
        } else { auksjon = nil }
    }
    private static let iso: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    static func dato(_ s: String?) -> Date? { s.flatMap { iso.date(from: $0) } }
    /// «slutter om 3 t» / «slutter om 12 min» / «slutter straks»
    var igjen: String {
        guard let a = auksjon, let s = a.slutt else { return "" }
        let sek: Double = s.timeIntervalSinceNow
        if sek < 60 { return "slutter straks" }
        if sek < 3600 { return "slutter om \(Int(sek / 60)) min" }
        return "slutter om \(Int(sek / 3600)) t"
    }
    var etasjeTing: EtasjeTing {
        var t = EtasjeTing(id: ting, navn: navn, n: 1)
        if let nr, av > 0 { t.nr = [nr]; t.av = av }
        return t
    }
}

/// Noe fra Sekken som kan legges ut
private struct SelgVare: Identifiable {
    let t: EtasjeTing
    let kan: Int, maks: Int, snitt: Int, butikk: Int
    /// Det butikken gir for den (halv pris). 0 = kan ikke selges tilbake (sjeldne ting).
    let tilbake: Int
    var id: String { t.id }
    init(_ x: [String: Any]) {
        var t: EtasjeTing = EtasjeTing.les([x]).first ?? EtasjeTing(id: "", navn: "", n: 0)
        t.egne = t.nr
        self.t = t
        kan = oTall(x["kan"]); maks = oTall(x["maks"]); snitt = oTall(x["snitt"]); butikk = oTall(x["butikk"])
        tilbake = oTall(x["tilbake"])
    }
}

/// Markedsplassen: kjøp av andre spillere, og selg det du har i Sekken. 10 % av hvert salg forsvinner.
struct MarkedArk: View {
    @State private var d: [String: Any] = [:]
    @State private var lastet: Bool = false
    @State private var filter: Int = 0
    @State private var melding: String = ""
    @State private var opptatt: Bool = false
    @State private var kjop: Vare? = nil
    @State private var selg: SelgVare? = nil
    @State private var tilbake: SelgVare? = nil
    @State private var by: Vare? = nil
    @Environment(\.dismiss) private var lukk

    private var saldo: Int { oTall(d["saldo"]) }
    private var annonser: [Vare] {
        let alle: [Vare] = (d["annonser"] as? [[String: Any]] ?? []).map { Vare($0) }
        switch filter {
        case 1: return alle.filter { $0.auksjon != nil }
        case 2: return alle.filter { $0.sjelden > 0 }
        case 3: return alle.filter { $0.sjelden == 0 }
        default: return alle
        }
    }
    private var mineBud: [Vare] { (d["bud"] as? [[String: Any]] ?? []).map { Vare($0) } }
    private var mine: [Vare] { (d["mine"] as? [[String: Any]] ?? []).map { Vare($0) } }
    private var sekk: [SelgVare] { (d["sekk"] as? [[String: Any]] ?? []).map { SelgVare($0) }.filter { !$0.t.id.isEmpty } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    Text("MARKEDET").font(.archivo(24, vekt: 900)).tracking(-0.5)
                    if lastet { VMynt(tekst: "\(saldo)") }
                    Spacer(minLength: 8)
                    Button(action: { lukk() }) { Text("Lukk").font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 44) }
                        .buttonStyle(.plain)
                }
                .padding(.top, 14)
                if !melding.isEmpty {
                    Text(melding).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                }
                if !lastet {
                    Text("Henter …").font(.archivo(15, vekt: 700)).opacity(0.7)
                } else if d["feil"] != nil && d["annonser"] == nil {
                    Text(d["melding"] as? String ?? "Fikk ikke hentet markedet. Prøv igjen.").font(.archivo(15, vekt: 800))
                } else {
                    tilSalgs
                    if !mineBud.isEmpty { budKort }
                    if !mine.isEmpty { mineAnnonser }
                    selgKort
                    if sekk.contains(where: { $0.tilbake > 0 }) { tilbakeKort }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .task { d = await Konto.delt.api("api/marked"); lastet = true }
        .confirmationDialog("Kjøpe?", isPresented: Binding(get: { kjop != nil }, set: { if !$0 { kjop = nil } }), titleVisibility: .visible, presenting: kjop) { v in
            Button("Kjøp " + v.navn + " for \(v.pris) vorskroner") { Task { await send(["hva": "kjop", "id": v.id], ok: { n in "Du kjøpte " + n + ". Den ligger i Sekken." }) } }
            Button("Avbryt", role: .cancel) {}
        } message: { v in
            Text("Du har \(saldo) vorskroner." + (v.snitt > 0 ? " Snittprisen siste uke er \(v.snitt)." : ""))
        }
        .confirmationDialog("Selge tilbake?", isPresented: Binding(get: { tilbake != nil }, set: { if !$0 { tilbake = nil } }), titleVisibility: .visible, presenting: tilbake) { s in
            Button("Selg " + s.t.navn + " for \(s.tilbake) vorskroner") { Task { await send(["hva": "tilbake", "ting": s.t.id], ok: { n in n + " er solgt tilbake til butikken." }) } }
            Button("Avbryt", role: .cancel) {}
        } message: { s in
            Text("Butikken gir halv pris, og tingen forsvinner for godt." + (s.snitt > s.tilbake ? " På Markedet er snittprisen \(s.snitt)." : ""))
        }
        .sheet(item: $selg) { s in
            SelgArk(vare: s, avgift: oTall(d["avgift"]), maksAuksjoner: oTall((d["auksjon"] as? [String: Any])?["maks"])) { ekstra, tekst in
                var kropp: [String: Any] = ["hva": "legg", "ting": s.t.id]
                for (k, v) in ekstra { kropp[k] = v }
                return await send(kropp, ok: { n in n + tekst })
            }
        }
        .sheet(item: $by) { v in
            BudArk(vare: v, saldo: saldo) { kropp, tekst in await send(kropp, ok: { n in tekst + n + "." }) }
        }
    }

    /// Sender en handling. Svaret er feilmeldingen, eller tomt når det gikk.
    @discardableResult
    private func send(_ kropp: [String: Any], ok: (String) -> String) async -> String {
        opptatt = true
        defer { opptatt = false }
        let svar: [String: Any] = await Konto.delt.api("api/marked", post: kropp)
        if svar["feil"] != nil {
            let m: String = svar["melding"] as? String ?? "Det gikk ikke. Prøv igjen."
            melding = m
            Haptikk.melding(.error)
            return m
        }
        d = svar
        melding = ok(svar["navn"] as? String ?? "Tingen")
        EtasjeStyring.felles.oppfrisk(svar["leilighet"] as? [String: Any])
        if (kropp["hva"] as? String) == "kjop" { Lyd.spill("mynt") }
        Haptikk.melding(.success)
        return ""
    }

    private var tilSalgs: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("TIL SALGS")
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) {
                    ForEach(Array(["Alt", "Auksjoner", "Sjeldne", "Møbler"].enumerated()), id: \.offset) { i, navn in
                        Button(action: { Haptikk.valg(); filter = i }) {
                            Text(navn).font(.archivo(14, vekt: 900)).padding(.horizontal, 14).frame(height: 36)
                                .background(Capsule().fill(filter == i ? Tema.gul : Color.white))
                                .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(filter == i ? .isSelected : [])
                    }
                }.padding(2) }
                let liste: [Vare] = annonser
                if liste.isEmpty {
                    Text(filter == 0 ? "Ingenting til salgs akkurat nå. Bli den første!" : "Ingenting her akkurat nå.")
                        .font(.archivo(15, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(liste) { v in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            TingRad(t: v.etasjeTing)
                            if let a = v.auksjon { VMynt(tekst: "\(a.bud > 0 ? a.bud : a.start)") } else { VMynt(tekst: "\(v.pris)") }
                        }
                        Text(underTekst(v)).font(.archivo(12, vekt: 700)).opacity(0.65).lineLimit(1).minimumScaleFactor(0.8)
                            .padding(.leading, 54)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { if !v.min && !opptatt { Haptikk.valg(); melding = ""; if v.auksjon != nil { by = v } else { kjop = v } } }
                    .opacity(v.min ? 0.6 : 1)
                    .accessibilityAddTraits(v.min ? [] : .isButton)
                    .accessibilityIdentifier("marked-" + String(v.id))
                }
            }
        }
    }

    private func underTekst(_ v: Vare) -> String {
        var deler: [String] = [v.min ? "Din annonse" : (v.selger.isEmpty ? "Selges" : "Selges av " + v.selger)]
        if let a = v.auksjon {
            deler[0] = (v.min ? "Din auksjon" : "Auksjon") + (v.selger.isEmpty || v.min ? "" : " · " + v.selger)
            deler.append(a.leder ? "du leder" : (a.bud > 0 ? "bud \(a.bud)" : "start \(a.start)"))
            if v.pris > 0 { deler.append("kjøp nå \(v.pris)") }
            deler.append(v.igjen)
            return deler.joined(separator: " · ")
        }
        if v.snitt > 0 { deler.append("snitt \(v.snitt)") }
        else if v.butikk > 0 { deler.append("butikk \(v.butikk)") }
        return deler.joined(separator: " · ")
    }

    private var mineAnnonser: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("DINE ANNONSER")
                ForEach(mine) { v in
                    HStack(spacing: 8) {
                        TingRad(t: v.etasjeTing)
                        if v.solgt {
                            Text("Solgt").font(.archivo(13, vekt: 900)).padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Tema.mint)).overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 1.5)).fixedSize()
                            VMynt(tekst: "+\(v.faar)")
                        } else if let a = v.auksjon {
                            VStack(alignment: .trailing, spacing: 2) {
                                VMynt(tekst: "\(a.bud > 0 ? a.bud : a.start)")
                                Text((a.bud > 0 ? "bud" : "ingen bud") + " · " + v.igjen).font(.archivo(11, vekt: 700)).opacity(0.7).lineLimit(1)
                            }
                            if a.bud == 0 {
                                Button(action: { Task { await send(["hva": "trekk", "id": v.id], ok: { n in n + " er tatt ned og ligger i Sekken igjen. Depositumet får du ikke tilbake." }) } }) {
                                    Text("Ta ned").font(.archivo(13, vekt: 800)).underline().frame(minHeight: 40)
                                }
                                .buttonStyle(.plain).disabled(opptatt)
                            }
                        } else {
                            VMynt(tekst: "\(v.pris)")
                            Button(action: { Task { await send(["hva": "trekk", "id": v.id], ok: { n in n + " er tatt ned og ligger i Sekken igjen." }) } }) {
                                Text("Ta ned").font(.archivo(13, vekt: 800)).underline().frame(minHeight: 40)
                            }
                            .buttonStyle(.plain).disabled(opptatt)
                        }
                    }
                }
            }
        }
    }

    /// Auksjonene du leder akkurat nå
    private var budKort: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("DINE BUD")
                ForEach(mineBud) { v in
                    Button(action: { Haptikk.valg(); melding = ""; by = v }) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) { TingRad(t: v.etasjeTing); VMynt(tekst: "\(v.auksjon?.bud ?? 0)") }
                            Text("Du leder · " + v.igjen).font(.archivo(12, vekt: 700)).opacity(0.65).padding(.leading, 54)
                        }
                    }
                    .buttonStyle(.plain).disabled(opptatt)
                }
                Text("Budet ditt er holdt av. Blir du overbydd, får du det tilbake med en gang.")
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var selgKort: some View {
        let kan: [String: Any] = d["kan"] as? [String: Any] ?? [:]
        let liste: [SelgVare] = sekk
        return VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("SELG FRA SEKKEN")
                if !oSann(kan["ok"]) {
                    Text("For å selge må kontoen være \(oTall(kan["minDager"])) dager gammel og ha spilt \(oTall(kan["minLeker"])) leker. Du er på \(oTall(kan["dager"])) dager og \(oTall(kan["leker"])) leker.")
                        .font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                } else if liste.isEmpty {
                    Text("Sekken er tom. Det som står ute i rommet, må du ta inn i Sekken før du kan selge det.")
                        .font(.archivo(15, vekt: 700)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(liste) { s in
                        Button(action: { if s.kan > 0 { Haptikk.valg(); melding = ""; selg = s } }) {
                            TingRad(t: s.t, merke: s.kan > 0 ? "Selg" : "Om \(oTall(d["holdDager"])) dager")
                        }
                        .buttonStyle(.plain).disabled(opptatt || s.kan < 1)
                    }
                }
                Text("Du får prisen minus \(oTall(d["avgift"])) %. Det du kjøper i butikken, kan selges etter \(oTall(d["holdDager"])) dager.")
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("marked-selg")
    }

    /// Selg tilbake til butikken: halv pris med en gang, uten å vente på en kjøper. Tingen forsvinner for godt.
    private var tilbakeKort: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("SELG TILBAKE TIL BUTIKKEN")
                ForEach(sekk.filter { $0.tilbake > 0 }) { s in
                    Button(action: { Haptikk.valg(); melding = ""; tilbake = s }) {
                        TingRad(t: s.t, merke: "\(s.tilbake)")
                    }
                    .buttonStyle(.plain).disabled(opptatt)
                }
                Text("Butikken gir halv pris. Det som selges tilbake, forsvinner for godt. Sjeldne ting kan bare selges på Markedet.")
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("marked-tilbake")
    }
}

/// Sett pris på én ting fra Sekken. Viser snittprisen, høyeste pris, avgiften og hva du får.
/// Byr på en auksjon, eller kjøper med en gang når selgeren har satt «kjøp nå»
private struct BudArk: View {
    let vare: Vare
    let saldo: Int
    /// Sender handlingen (kroppen, og teksten foran navnet når det gikk); svaret er feilmeldingen, eller tomt
    let send: ([String: Any], String) async -> String
    @State private var bud: String = ""
    @State private var feil: String = ""
    @State private var sender: Bool = false
    @Environment(\.dismiss) private var lukk

    private var a: Vare.Auksjon { vare.auksjon ?? Vare.Auksjon(start: 0, bud: 0, minste: 0, slutt: nil, leder: false) }
    private var tall: Int { Int(bud.filter { $0.isNumber }.prefix(7)) ?? 0 }
    /// Leder du allerede, holdes bare økningen av
    private var trengs: Int { a.leder ? tall - a.bud : tall }
    private var gyldig: Bool { tall >= a.minste && trengs <= saldo }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ArkTopp(tittel: "AUKSJON", lukk: { lukk() })
                VennKort {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) { TingRad(t: vare.etasjeTing); VMynt(tekst: "\(a.bud > 0 ? a.bud : a.start)") }
                        Text(a.leder ? "Du leder" : (a.bud > 0 ? "Høyeste bud: \(a.bud)" : "Ingen bud ennå. Startbud: \(a.start)"))
                            .font(.archivo(15, vekt: 900))
                        Text((vare.selger.isEmpty ? "" : "Selges av \(vare.selger) · ") + vare.igjen).font(.archivo(13, vekt: 700)).opacity(0.7)
                        if vare.snitt > 0 { Text("Snittpris siste uke: \(vare.snitt)").font(.archivo(13, vekt: 700)).opacity(0.7) }
                    }
                }
                VennKort {
                    VStack(alignment: .leading, spacing: 10) {
                        kortTittel("DITT BUD")
                        TextField("Minst \(a.minste)", text: $bud)
                            .font(.archivo(22, vekt: 900)).keyboardType(.numberPad)
                            .padding(.horizontal, 12).frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                            .accessibilityIdentifier("marked-bud")
                        HStack { Text("Du har").font(.archivo(14, vekt: 700)); Spacer(); VMynt(tekst: "\(saldo)") }
                        if tall > 0 && trengs > saldo {
                            Text("Du har ikke nok vorskroner til dette budet.").font(.archivo(13, vekt: 800)).foregroundColor(Tema.kortRod)
                        }
                        Text("Budet holdes av fra saldoen din. Blir du overbydd, får du det tilbake med en gang. Bud i de siste 5 minuttene forlenger auksjonen.")
                            .font(.archivo(13, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !feil.isEmpty { Text(feil).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
                Button(action: { gjor(["hva": "by", "id": vare.id, "bud": tall], "Du leder nå på ") }) {
                    Text(tall > 0 ? "By \(tall)" : "By").font(.archivo(17, vekt: 900))
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 14).fill(gyldig ? Tema.gul : Color.white.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5))
                }
                .buttonStyle(.plain).disabled(!gyldig || sender).accessibilityIdentifier("marked-by")
                if vare.pris > 0 {
                    let mangler: Int = a.leder ? vare.pris - a.bud : vare.pris
                    Button(action: { gjor(["hva": "kjop", "id": vare.id], "Du kjøpte ") }) {
                        Text("Kjøp nå for \(vare.pris)").font(.archivo(16, vekt: 900))
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain).disabled(sender || mangler > saldo).accessibilityIdentifier("marked-kjop-naa")
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .onAppear { if bud.isEmpty { bud = String(a.minste) } }
    }

    private func gjor(_ kropp: [String: Any], _ tekst: String) {
        guard !sender else { return }
        sender = true
        Task {
            let svar: String = await send(kropp, tekst)
            sender = false
            if svar.isEmpty { lukk() } else { feil = svar }
        }
    }
}

private struct SelgArk: View {
    let vare: SelgVare
    let avgift: Int
    let maksAuksjoner: Int
    /// Sender annonsen (feltene i kroppen, og teksten etter navnet når det gikk); svaret er feilmeldingen, eller tomt
    let legg: ([String: Any], String) async -> String
    @State private var pris: String = ""
    /// Som på WoW: fast pris, eller auksjon med startbud, valgfri «kjøp nå» og 12, 24 eller 48 timer
    @State private var auksjon: Bool = false
    @State private var start: String = ""
    @State private var timer: Int = 24
    @State private var nr: Int? = nil
    @State private var feil: String = ""
    @State private var sender: Bool = false
    @Environment(\.dismiss) private var lukk

    private var tall: Int { Int(pris.filter { $0.isNumber }.prefix(7)) ?? 0 }
    private var startTall: Int { Int(start.filter { $0.isNumber }.prefix(7)) ?? 0 }
    private var trekk: Int { (tall * avgift + 99) / 100 }
    /// Samme regel som depositum() i src/lib/leilighet.js: 2 % av startbudet per 12 timer, minst 1
    private var depositum: Int { max(1, Int((Double(startTall) * 0.02 * Double(timer) / 12).rounded(.up))) }
    private var innenfor: (Int) -> Bool { { n in vare.maks <= 0 || n <= vare.maks } }
    private var gyldig: Bool {
        auksjon ? startTall >= 1 && innenfor(startTall) && (tall == 0 || (tall > startTall && innenfor(tall)))
            : tall >= 1 && innenfor(tall)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ArkTopp(tittel: "SELG", lukk: { lukk() })
                VennKort {
                    VStack(alignment: .leading, spacing: 10) {
                        TingRad(t: vare.t)
                        if vare.t.egne.count > 1 {
                            Menu {
                                ForEach(vare.t.egne, id: \.self) { n in
                                    Button(action: { nr = n }) {
                                        if (nr ?? vare.t.egne.last) == n { Label("Nr. \(n)", systemImage: "checkmark") } else { Text("Nr. \(n)") }
                                    }
                                }
                            } label: {
                                Text("Selg nr. \(nr ?? vare.t.egne.last ?? 0)").font(.archivo(13, vekt: 900)).padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(Capsule().fill(Color.white)).overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                            }
                            .foregroundStyle(Tema.morkBlekk)
                        }
                        Text(vare.snitt > 0 ? "Snittpris siste uke: \(vare.snitt)" : (vare.butikk > 0 ? "Ingen salg siste uke. Butikkpris: \(vare.butikk)" : "Ingen salg siste uke."))
                            .font(.archivo(14, vekt: 800))
                        if vare.maks > 0 { Text("Høyeste pris: \(vare.maks)").font(.archivo(13, vekt: 700)).opacity(0.7) }
                    }
                }
                HStack(spacing: 8) {
                    ForEach([false, true], id: \.self) { a in
                        Button(action: { Haptikk.valg(); if a && !auksjon && start.isEmpty { start = pris; pris = "" }; auksjon = a; feil = "" }) {
                            Text(a ? "Auksjon" : "Fast pris").font(.archivo(15, vekt: 900)).frame(maxWidth: .infinity).frame(height: 42)
                                .background(Capsule().fill(auksjon == a ? Tema.gul : Color.white))
                                .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(auksjon == a ? .isSelected : [])
                    }
                }
                if auksjon { auksjonKort } else {
                VennKort {
                    VStack(alignment: .leading, spacing: 10) {
                        kortTittel("PRIS I VORSKRONER")
                        TextField("Pris", text: $pris)
                            .font(.archivo(22, vekt: 900)).keyboardType(.numberPad)
                            .padding(.horizontal, 12).frame(height: 52)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
                            .accessibilityIdentifier("marked-pris")
                        HStack { Text("Avgift \(avgift) % (forsvinner)").font(.archivo(14, vekt: 700)); Spacer(); Text(tall > 0 ? "−\(trekk)" : "–").font(.archivo(14, vekt: 800)) }
                        HStack { Text("Du får").font(.archivo(16, vekt: 900)); Spacer(); VMynt(tekst: tall > 0 ? "\(tall - trekk)" : "0") }
                        if vare.maks > 0 && tall > vare.maks {
                            Text("Prisen kan være høyst \(vare.maks).").font(.archivo(13, vekt: 800)).foregroundColor(Tema.kortRod)
                        }
                    }
                }
                }
                if !feil.isEmpty { Text(feil).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
                Button(action: leggUt) {
                    Text(auksjon ? (startTall > 0 ? "Start auksjon fra \(startTall)" : "Start auksjon") : (tall > 0 ? "Legg ut for \(tall)" : "Legg ut")).font(.archivo(17, vekt: 900))
                        .frame(maxWidth: .infinity).frame(height: 54)
                        .background(RoundedRectangle(cornerRadius: 14).fill(gyldig ? Tema.gul : Color.white.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5))
                }
                .buttonStyle(.plain).disabled(!gyldig || sender).accessibilityIdentifier("marked-legg-ut")
                Text(auksjon ? "Tingen tas ut av Sekken mens auksjonen går. Du kan ta den ned bare så lenge ingen har bydd." : "Tingen tas ut av Sekken mens den er til salgs. Du kan ta den ned når som helst.")
                    .font(.archivo(13, vekt: 600)).opacity(0.7).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16).padding(.bottom, 28)
        }
        .background(Tema.oransje.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
        .onAppear { if pris.isEmpty, vare.snitt > 0 { pris = String(vare.snitt) } }
    }

    private func pengefelt(_ tittel: String, _ verdi: Binding<String>, id: String) -> some View {
        TextField(tittel, text: verdi)
            .font(.archivo(22, vekt: 900)).keyboardType(.numberPad)
            .padding(.horizontal, 12).frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Tema.morkBlekk, lineWidth: 2.5))
            .accessibilityIdentifier(id)
    }

    /// Startbud, valgfri «kjøp nå», varighet og depositum
    private var auksjonKort: some View {
        VennKort {
            VStack(alignment: .leading, spacing: 10) {
                kortTittel("STARTBUD")
                pengefelt("Startbud", $start, id: "marked-start")
                kortTittel("KJØP NÅ (VALGFRITT)")
                pengefelt("Ingen", $pris, id: "marked-kjop-naa")
                if tall > 0 && tall <= startTall {
                    Text("«Kjøp nå» må være høyere enn startbudet.").font(.archivo(13, vekt: 800)).foregroundColor(Tema.kortRod)
                }
                if vare.maks > 0 && (startTall > vare.maks || tall > vare.maks) {
                    Text("Prisen kan være høyst \(vare.maks).").font(.archivo(13, vekt: 800)).foregroundColor(Tema.kortRod)
                }
                kortTittel("VARIGHET")
                HStack(spacing: 8) {
                    ForEach([12, 24, 48], id: \.self) { t in
                        Button(action: { Haptikk.valg(); timer = t }) {
                            Text("\(t) t").font(.archivo(14, vekt: 900)).frame(maxWidth: .infinity).frame(height: 38)
                                .background(Capsule().fill(timer == t ? Tema.gul : Color.white))
                                .overlay(Capsule().stroke(Tema.morkBlekk, lineWidth: 2))
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(timer == t ? .isSelected : [])
                    }
                }
                HStack { Text("Depositum nå").font(.archivo(14, vekt: 700)); Spacer(); Text(startTall > 0 ? "−\(depositum)" : "–").font(.archivo(14, vekt: 800)) }
                Text("Depositumet får du tilbake hvis tingen blir solgt. Selges den ikke, er det borte. Ved salg går \(avgift) % av prisen bort i avgift.")
                    .font(.archivo(13, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
                if maksAuksjoner > 0 { Text("Du kan ha opptil \(maksAuksjoner) auksjoner samtidig.").font(.archivo(13, vekt: 600)).opacity(0.75) }
            }
        }
    }

    private func leggUt() {
        guard gyldig, !sender else { return }
        sender = true
        var kropp: [String: Any] = ["pris": tall]
        if let valgt = vare.t.egne.isEmpty ? nil : (nr ?? vare.t.egne.last) { kropp["nr"] = valgt }
        let tekst: String
        if auksjon {
            kropp["start"] = startTall; kropp["timer"] = timer
            tekst = " er lagt ut på auksjon i \(timer) timer."
        } else { tekst = " er lagt ut for \(tall) vorskroner." }
        Task {
            let svar: String = await legg(kropp, tekst)
            sender = false
            if svar.isEmpty { lukk() } else { feil = svar }
        }
    }
}
