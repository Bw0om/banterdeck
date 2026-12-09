import SwiftUI
import UIKit
import WebKit

/// Hvem er jeg? (lappen i panna) som native skjerm: lappen du skriver til den du fikk, forslagene, hodene med lapper
/// i panna mens dere gjetter, «Gjettet!»/«Angre», og runden som er over.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut tekstene som rom.js pkNativData gjør, og sender
/// «Gjettet!» og «Angre» rett til rommet. Nettsiden har fortsatt skrivingen (iPhonens dialog, sosSkjema), forslagene,
/// spørsmålsarket og sluttknappene. Med eldre rom.js (eller før rommet er hentet) brukes skjermen nettsiden sendte, som før.
struct PkHode: Identifiable { let id: String; let navn: String; let png: String; let oppe: Bool }
struct PkForslag: Identifiable { let id: String; let t: String; let k: String; let kat: String }
struct PkKort: Identifiable { let id: String; let navn: String; let png: String; let meg: Bool; let gjettet: Bool; let sist: Bool; let lapp: String; let skjult: Bool; let merke: String; let knapp: String; let angre: Bool }
struct PkSkriv { let til: PkHode?, lapp: String, skrevet: Bool, under: String, forslag: [PkForslag], nyeForslag: String, skjemaId: String, knapp: String, etikett: String, folk: [PkHode], status: String }

struct PkData {
    let fase: String, runde: Int, naa: Double, frist: Double, tittel: String, chip: String, gul: Bool
    let skriv: PkSkriv?, kort: [PkKort], hjelp: String, sporsmal: String, dom: String, slutt: [[String: Any]], stua: String, mer: String
    static func hode(_ h: [String: Any]?) -> PkHode? {
        guard let h = h else { return nil }
        return PkHode(id: h["id"] as? String ?? "", navn: h["navn"] as? String ?? "", png: h["png"] as? String ?? "", oppe: h["oppe"] as? Bool ?? false)
    }
    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        fase = s("fase"); runde = (d["runde"] as? NSNumber)?.intValue ?? 1; naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0; frist = (d["frist"] as? NSNumber)?.doubleValue ?? 0
        tittel = s("tittel"); chip = s("chip"); gul = d["gul"] as? Bool ?? false
        if let x = d["skriv"] as? [String: Any] {
            skriv = PkSkriv(til: PkData.hode(x["til"] as? [String: Any]), lapp: x["lapp"] as? String ?? "", skrevet: x["skrevet"] as? Bool ?? false, under: x["under"] as? String ?? "",
                            forslag: (x["forslag"] as? [[String: Any]] ?? []).map { f in PkForslag(id: f["t"] as? String ?? "", t: f["t"] as? String ?? "", k: f["k"] as? String ?? "", kat: f["kat"] as? String ?? "") },
                            nyeForslag: x["nyeForslag"] as? String ?? "", skjemaId: x["skjemaId"] as? String ?? "sosSkjema", knapp: x["knapp"] as? String ?? "", etikett: x["etikett"] as? String ?? "",
                            folk: (x["folk"] as? [[String: Any]] ?? []).compactMap { PkData.hode($0) }, status: x["status"] as? String ?? "")
        } else { skriv = nil }
        kort = (d["kort"] as? [[String: Any]] ?? []).map { k in PkKort(id: k["id"] as? String ?? "", navn: k["navn"] as? String ?? "", png: k["png"] as? String ?? "", meg: k["meg"] as? Bool ?? false, gjettet: k["gjettet"] as? Bool ?? false, sist: k["sist"] as? Bool ?? false, lapp: k["lapp"] as? String ?? "", skjult: k["skjult"] as? Bool ?? false, merke: k["merke"] as? String ?? "", knapp: k["knapp"] as? String ?? "", angre: k["angre"] as? Bool ?? false) }
        hjelp = s("hjelp"); sporsmal = s("sporsmal"); dom = s("dom"); slutt = d["slutt"] as? [[String: Any]] ?? []
        stua = s("stua").isEmpty ? "Stua" : s("stua"); mer = s("mer").isEmpty ? "Mer" : s("mer")
    }
}

extension PkData {
    /// Kategorinavnet på lappen (PK_KAT i rom.js)
    static func katNavn(_ id: String, en: Bool) -> String {
        switch id {
        case "kjendis": return en ? "Celebrity" : "Kjendis"
        case "norsk": return en ? "Norwegian celebrity" : "Norsk kjendis"
        case "figur": return en ? "Film & TV character" : "Film- og seriefigur"
        case "tegne": return en ? "Cartoons & kids’ TV" : "Tegnefilm og barne-TV"
        case "idrett": return en ? "Sports star" : "Idrettsstjerne"
        case "musikk": return en ? "Musician" : "Musiker"
        case "historisk": return en ? "Historical figure" : "Historisk person"
        case "dyr": return en ? "Animal" : "Dyr"
        case "ting": return en ? "Thing" : "Ting"
        case "droyt": return en ? "Edgy (18+)" : "Drøyt (18+)"
        case "rommet": return en ? "Someone in the room" : "Noen her i rommet"
        default: return ""
        }
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Hvem er jeg? (sosVisning i rom.ts).
    /// Samme utregning som pkNativData i rom.js. `sist` er det nettsiden sendte sist: derfra kommer forslagene og
    /// sluttknappene. `sett` er når hver «Gjettet!» først ble sett her (runde:id → ms) – «Angre» vises i fem sekunder.
    /// Ingenting hvis rommet ikke viser Hvem er jeg?.
    static func fraRom(_ t: RomTilstand, hoder: [String: [String: String]], sist: [String: Any], sett: [String: Double], naaMs: Double) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "pannekort", let fase = s["fase"]?.tekst else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        func tekster(_ v: JSONVerdi?) -> [String] { (v?.liste ?? []).compactMap { $0.tekst } }
        let med: [String] = tekster(s["med"])
        let alle: [RomSpiller] = t.spillere.filter { med.isEmpty || med.contains($0.id) }
        let runde = Int(s["runde"]?.tall ?? 1)
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func hode(_ id: String, oi: Bool = false) -> [String: Any] {
            var h: [String: Any] = [:]
            h["id"] = id; h["navn"] = id == meg ? T("Du", "You") : navn(id); h["png"] = figurPng(hoder, id, oi: oi)
            return h
        }
        func ord(_ id: String) -> String? { s["ord"]?[id]?["t"]?.tekst }

        var d: [String: Any] = [:]
        let chip: String = fase == "skriv" ? T("Skriv en lapp", "Write a note") : fase == "spill" ? T("Hvem er du?", "Who are you?") : T("Runden er over", "Round over")
        d["fase"] = fase; d["runde"] = NSNumber(value: runde); d["naa"] = NSNumber(value: t.naa)
        d["frist"] = NSNumber(value: fase == "skriv" ? (s["frist"]?.tall ?? 0) : 0)
        d["tittel"] = T("Lappen i panna", "The forehead note"); d["chip"] = chip; d["gul"] = fase != "ferdig"
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")

        if fase == "skriv" {
            let mal: String? = s["mitMaal"]?.tekst
            let mitt: String = mal.flatMap { ord($0) } ?? ""
            let har: [String] = tekster(s["harSkrevet"])
            let gammel = sist["skriv"] as? [String: Any] ?? [:]
            let forslag: [[String: Any]] = mitt.isEmpty ? (gammel["forslag"] as? [[String: Any]] ?? []) : []
            var folk: [[String: Any]] = []
            for p in alle { var h = hode(p.id); h["oppe"] = har.contains(p.id); folk.append(h) }
            var sk: [String: Any] = [:]
            if let mal { sk["til"] = hode(mal) }
            sk["lapp"] = mitt.isEmpty ? "…" : mitt; sk["skrevet"] = !mitt.isEmpty
            sk["under"] = !mitt.isEmpty ? T("Klask! Den sitter.", "Slap! It’s on.") : T("Til ", "For ") + (mal.map { navn($0) } ?? "")
            sk["forslag"] = forslag
            let nyeForslag: String = !mitt.isEmpty ? "" : !forslag.isEmpty ? T("Nye forslag", "New ideas") : T("Tom i hodet? Få forslag", "Stuck? Get ideas")
            sk["nyeForslag"] = nyeForslag
            sk["skjemaId"] = "sosSkjema"; sk["knapp"] = !mitt.isEmpty ? T("Bytt ord", "Change word") : T("Klask den på", "Slap it on")
            sk["etikett"] = T("Person, figur eller ting", "Person, character or thing"); sk["folk"] = folk
            sk["status"] = "\(har.count)" + T(" av ", " of ") + "\(alle.count)" + T(" har skrevet", " wrote")
            d["skriv"] = sk
            return d
        }

        let spill = fase == "spill"
        let gjettet: [String] = tekster(s["gjettet"])
        let sistId: String? = s["sist"]?.tekst
        let minKat: String = s["minKat"]?.tekst ?? ""
        var kort: [[String: Any]] = []
        for p in alle {
            let id = p.id, erMeg = id == meg, gj = gjettet.contains(id)
            let o: String? = ord(id)
            let sett0: Double = sett["\(runde):" + id] ?? naaMs
            let fersk: Bool = gj && naaMs - sett0 < 5000
            let bleSist: Bool = !spill && sistId == id
            var merke = ""
            if fersk { merke = "" }
            else if gj { merke = gjettet.first == id ? T("Først! Del ut 2", "First! Hand out 2") : T("Gjettet", "Guessed") }
            else if erMeg && spill { merke = minKat.isEmpty ? T("Spør de andre", "Ask the others") : PkData.katNavn(minKat, en: en) }
            var knapp = ""
            if spill { if gj && fersk { knapp = T("Angre", "Undo") } else if !gj && !erMeg { knapp = T("Gjettet!", "Got it!") } }
            let lapp: String = spill && erMeg && !gj ? "?" : (o ?? "–")
            var k = hode(id, oi: bleSist)
            k["meg"] = erMeg; k["gjettet"] = gj; k["sist"] = bleSist; k["lapp"] = lapp; k["skjult"] = spill && erMeg && !gj
            k["merke"] = merke; k["knapp"] = knapp; k["angre"] = spill && gj && fersk
            kort.append(k)
        }
        d["kort"] = kort
        if spill {
            d["hjelp"] = T("Still ja/nei-spørsmål på omgang. Nei = neste. Trykk «Gjettet!» når noen klarer det.", "Take turns asking yes/no questions. No = next. Tap “Got it!” when someone gets it.")
            d["sporsmal"] = gjettet.contains(meg) ? "" : T("Trenger du spørsmål?", "Need questions?")
            return d
        }
        d["dom"] = sistId.map { navn($0) + T(" ble sist – drikk 3", " came last – drink 3") } ?? ""
        // Sluttknappen («Spill igjen») lager nettsiden
        if (sist["fase"] as? String) == "ferdig", let slutt = sist["slutt"] { d["slutt"] = slutt }
        return d
    }
}

@MainActor
@Observable
final class PkModell: HarFigurer {
    var d: PkData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("pk")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til forslagene og sluttknappene
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Når hver «Gjettet!» først ble sett her (runde:id → ms): «Angre» vises i fem sekunder
    @ObservationIgnored private var settVed: [String: Double] = [:]
    @ObservationIgnored private var angreTimer: Task<Void, Never>? = nil
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    /// «Tid ute» når skrivefristen er gått (nettsidens fristTikk)
    private let klokke = LekKlokke()
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    init() {
        kobling.endret = { [weak self] in self?.bygg() }
        // Sluttknappene («Spill igjen») tegnes som blokker: trykkene skal hit, ikke til nettsidens knapper
        blokker.rom = { [weak self] g, attrs in
            let m = self
            Task { @MainActor in m?.trykk(g, attrs) }
        }
    }

    func sett(_ dict: [String: Any]) {
        sist = dict
        // Nettsidens klokke er fersk akkurat nå
        if let naa = (dict["naa"] as? NSNumber)?.doubleValue, naa > 0 { avvik = naa - Date().timeIntervalSince1970 * 1000 }
        kobling.ta(dict) { d in
            // Eldre rom.js: figurene ligger i selve skjermdataene
            var ut: [(id: String, oi: Bool, png: String)] = []
            for h in d["kort"] as? [[String: Any]] ?? [] { ut.append((id: h["id"] as? String ?? "", oi: h["sist"] as? Bool ?? false, png: h["png"] as? String ?? "")) }
            let sk = d["skriv"] as? [String: Any] ?? [:]
            for h in sk["folk"] as? [[String: Any]] ?? [] { ut.append((id: h["id"] as? String ?? "", oi: false, png: h["png"] as? String ?? "")) }
            return ut
        }
        bygg()
        // Nettsiden har nettopp sett noe nytt (f.eks. lappen du skrev): hent rommet med en gang
        if kobling.direkte { Task { await kobling.rom.hent() } }
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); klokke.stopp(); angreTimer?.cancel(); angreTimer = nil; d = nil; sist = [:]; settVed = [:]; klokkeVersjon = -1 }

    /// Rommet når det er hentet og viser Hvem er jeg? – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("pannekort") {
            klokke.start(hvert: 0.5) { [weak self] in self?.tikk() }
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            merkGjettet(t)
            dict = PkData.fraRom(t, hoder: kobling.hoder, sist: sist, sett: settVed, naaMs: naaMs())
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = PkData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) { d = ny }
    }

    /// Husker når hver «Gjettet!» først ble sett, og tegner på nytt når «Angre» går ut
    private func merkGjettet(_ t: RomTilstand) {
        guard let s = t.spill else { return }
        let runde = Int(s["runde"]?.tall ?? 1), naa = naaMs()
        let gjettet: [String] = (s["gjettet"]?.liste ?? []).compactMap { $0.tekst }
        var nye: [String: Double] = [:]
        for id in gjettet { let k = "\(runde):" + id; nye[k] = settVed[k] ?? naa }
        settVed = nye
        let ferske = nye.values.filter { naa - $0 < 5000 }
        angreTimer?.cancel(); angreTimer = nil
        guard s["fase"]?.tekst == "spill", let eldst = ferske.min() else { return }
        let vent = max(0.2, (5000 - (naa - eldst)) / 1000 + 0.05)
        angreTimer = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(vent * 1_000_000_000))
            if Task.isCancelled { return }
            self?.bygg()
        }
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }
    func igjen(_ frist: Double) -> Int { max(0, Int(ceil((frist - 1500 - naaMs()) / 1000))) }

    /// Skrivefristen er ute: be rommet gå videre (serveren sjekker selv)
    private func tikk() {
        guard let t = kobling.tilstand("pannekort"), let s = t.spill, s["fase"]?.tekst == "skriv" else { return }
        guard klokke.fristUte(s["frist"]?.tall ?? 0, naaMs: naaMs()) else { return }
        let handling: [String: Any] = ["handling": "tid-ute"]
        Task { _ = try? await kobling.rom.gjor(handling) }
    }

    /// «Gjettet!», «Angre» og «Spill igjen» går rett til rommet. Forslagene og spørsmålsarket hører til nettsidens
    /// skrivefelt, og Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk(g == "pk-riktig" ? .medium : .light)
        let h: [String: Any]
        if g == "pk-riktig" || g == "pk-angre", let hvem = attrs["paa"], !hvem.isEmpty { h = ["handling": g, "hvem": hvem] }
        else if let s = sluttHandling(g) { h = s }
        else { kobling.trykkNett(g, attrs); return }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
    /// Ordet til den du har fått: iPhonens dialog, og svaret rett til rommet (pk-skriv). Uten plass i rommet: nettsidens skjema.
    func skjema(_ id: String) {
        Haptikk.trykk()
        if kobling.direkte {
            let en: Bool = kobling.rom.lang == "en"
            let harOrd: Bool = d?.skriv?.skrevet ?? false
            let tittel: String = en ? "Person, character or thing" : "Person, figur eller ting"
            let plass: String = harOrd ? (en ? "Change word …" : "Bytt ord …") : (en ? "E.g. Elvis" : "F.eks. Elvis")
            let knapp: String = harOrd ? (en ? "Change" : "Bytt") : (en ? "Slap it on" : "Klask den på")
            let felt = SkriveDialog.Felt(navn: "tekst", plass: plass, maks: 40, verdi: "")
            SkriveDialog.vis(tittel: tittel, felter: [felt], knapp: knapp, avbryt: en ? "Cancel" : "Avbryt") { [weak self] svar in
                let tekst: String = String((svar["tekst"] ?? "").prefix(40))
                guard let self, !tekst.isEmpty else { return }
                let h: [String: Any] = ["handling": "pk-skriv", "tekst": tekst, "kat": ""]
                Task { @MainActor in
                    let ok: Bool = await self.kobling.gjor(h, ellers: "")
                    if !ok { Haptikk.melding(.error) }
                }
            }
            return
        }
        guard let data = try? JSONSerialization.data(withJSONObject: [id]), let json = String(data: data, encoding: .utf8) else { return }
        nett?.evaluateJavaScript("window.__mvLek && window.__mvLek.skjema(\(json)[0])", completionHandler: nil)
    }
}

struct PannekortSkjerm: View {
    var m: PkModell
    @Environment(\.accessibilityReduceMotion) private var roligere
    @State private var klask = false
    private let rust = Color(red: 0.722, green: 0.22, blue: 0.039)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 12) {
                            if let sk = d.skriv { skriv(d, sk) }
                            else if d.fase == "spill" { spill(d) }
                            else { ferdig(d) }
                        }
                        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: PkData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.gul, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) }) {
            if d.frist > 0 { Nedtelling { m.igjen(d.frist) } }
        }
    }
    private func hode(_ png: String, _ px: CGFloat) -> some View { Figur(png, px) }
    /// Lappen i panna: gul post-it med litt skjevhet, teksten krymper så den får plass
    private func lapp(_ tekst: String, bredde: CGFloat, maks: CGFloat, tom: Bool = false, meg: Bool = false) -> some View {
        Text(tekst).font(.archivo(maks, vekt: 900)).foregroundColor(morkBlekk).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.4)
            .padding(.horizontal, 6).padding(.vertical, 6).frame(width: bredde).frame(minHeight: bredde * 0.55)
            .background(RoundedRectangle(cornerRadius: 4).fill(meg ? rosa : gul))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(morkBlekk, style: StrokeStyle(lineWidth: 2, dash: tom ? [5, 4] : [])))
            .background(RoundedRectangle(cornerRadius: 4).fill(morkBlekk).offset(x: 2, y: 3))
            .rotationEffect(.degrees(-3))
    }
    private func storKnapp(_ t: String, farge: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(19, vekt: 900)).foregroundColor(morkBlekk)
                .frame(maxWidth: .infinity).frame(minHeight: 62)
                .background(RoundedRectangle(cornerRadius: 14).fill(farge ?? gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(TastTrykk())
    }

    // MARK: Skrive – den du fikk med lappen, forslagene, dialogen, benken
    private func skriv(_ d: PkData, _ sk: PkSkriv) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                Spacer(minLength: 0)
                ZStack(alignment: .top) {
                    if let t = sk.til { hode(t.png, 150).padding(.top, 36) }
                    lapp(sk.lapp, bredde: 128, maks: 26, tom: !sk.skrevet)
                        .scaleEffect(klask ? 1.35 : 1)
                        .onChange(of: sk.lapp) { _ in
                            // Klask: lappen lander på panna (fra stor til vanlig, med litt sprett)
                            guard sk.skrevet, !roligere else { return }
                            klask = true
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.55)) { klask = false }
                            Haptikk.trykk(.heavy)
                        }
                }
                Spacer(minLength: 0)
            }
            Text(sk.under).font(.archivo(17, vekt: 800)).frame(maxWidth: .infinity).multilineTextAlignment(.center)
            if !sk.forslag.isEmpty {
                VStack(spacing: 8) {
                    ForEach(sk.forslag) { f in
                        Button(action: { m.trykk("pk-fyll", ["t": f.t, "k": f.k]) }) {
                            HStack(spacing: 8) {
                                Text(f.t).font(.archivo(15, vekt: 900)).lineLimit(1)
                                Spacer()
                                Text(f.kat).font(.archivo(11, vekt: 700)).opacity(0.65).lineLimit(1)
                            }
                            .padding(.horizontal, 12).frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 10).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 2))
                            .background(RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 3, y: 3))
                        }.buttonStyle(TastTrykk())
                    }
                }
            }
            if !sk.nyeForslag.isEmpty {
                Button(action: { m.trykk("pk-forslag") }) { Text(sk.nyeForslag).font(.archivo(14, vekt: 800)).underline() }.buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            if !sk.skrevet { Text(sk.etikett).font(.archivo(12, vekt: 800)).opacity(0.65) }
            storKnapp(sk.knapp, farge: sk.skrevet ? kortFarge : gul) { m.skjema(sk.skjemaId) }
            benk(sk.folk, sk.status)
        }
    }
    private func benk(_ folk: [PkHode], _ status: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(status).font(.archivo(12, vekt: 800)).opacity(0.65)
            // Rutenett som bryter linje – én rekke vokste ut av skjermen med store gjenger (Rekker.swift)
            LazyVGrid(columns: benkKolonner(58), alignment: .leading, spacing: 10) {
                ForEach(folk) { h in
                    VStack(spacing: 2) {
                        hode(h.png, 44).offset(y: h.oppe ? -6 : 0).opacity(h.oppe ? 1 : 0.5)
                            .animation(roligere ? nil : .spring(response: 0.4, dampingFraction: 0.65), value: h.oppe)
                        Text(h.navn).font(.archivo(10, vekt: h.oppe ? 900 : 600)).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(width: 58)
                }
            }.padding(.top, 6)
        }.padding(.top, 4)
    }

    // MARK: Spill – hodene med lapper i panna, «Gjettet!» og «Angre»
    private func spill(_ d: PkData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(d.hjelp).font(.archivo(13, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
            rutenett(d)
            if !d.sporsmal.isEmpty {
                Button(action: { m.trykk("pk-sporsmal") }) {
                    HStack(spacing: 6) { Image(systemName: "questionmark.circle").font(.system(size: 14, weight: .bold)); Text(d.sporsmal).font(.archivo(13, vekt: 800)) }
                        .padding(.horizontal, 12).frame(height: 36).background(Capsule().fill(kortFarge)).overlay(Capsule().stroke(blekk, lineWidth: 2))
                }.buttonStyle(.plain).frame(maxWidth: .infinity)
            }
        }
    }
    private func rutenett(_ d: PkData) -> some View {
        let kol = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        return LazyVGrid(columns: kol, spacing: 10) {
            ForEach(d.kort) { k in
                VStack(spacing: 6) {
                    ZStack(alignment: .top) {
                        hode(k.png, 96).padding(.top, 26).opacity(k.gjettet && !k.sist ? 0.55 : 1)
                        if !k.gjettet || d.fase == "ferdig" {
                            lapp(k.lapp, bredde: 84, maks: k.skjult ? 30 : 17, meg: k.skjult)
                                .transition(.asymmetric(insertion: .scale(scale: 1.3).combined(with: .opacity), removal: .move(edge: .bottom).combined(with: .opacity)))
                        }
                        if k.gjettet {
                            Image(systemName: "checkmark").font(.system(size: 14, weight: .black)).foregroundColor(morkBlekk).frame(width: 28, height: 28)
                                .background(Circle().fill(mint)).overlay(Circle().stroke(morkBlekk, lineWidth: 2)).offset(x: 44, y: 8)
                        }
                    }
                    Text(k.navn).font(.archivo(14, vekt: 900)).lineLimit(1)
                    if !k.merke.isEmpty {
                        Text(k.merke).font(.archivo(11, vekt: 800)).foregroundColor(k.gjettet ? morkBlekk : blekk).padding(.horizontal, 8).frame(height: 24)
                            .background(Capsule().fill(k.gjettet ? mint : papir)).overlay(Capsule().stroke(blekk, lineWidth: 1.5)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    if !k.knapp.isEmpty {
                        Button(action: { m.trykk(k.angre ? "pk-angre" : "pk-riktig", ["paa": k.id]) }) {
                            Text(k.knapp).font(.archivo(13, vekt: 900)).foregroundColor(morkBlekk).frame(maxWidth: .infinity).frame(height: 38)
                                .background(RoundedRectangle(cornerRadius: 10).fill(k.angre ? kortFarge : gul)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 2.5))
                                .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 3, y: 3))
                        }.buttonStyle(TastTrykk())
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 14).stroke(k.sist ? rust : blekk, lineWidth: k.sist ? 3 : 2))
            }
        }
    }

    // MARK: Ferdig – den siste drikker, alle lappene snudd, sluttknappene
    private func ferdig(_ d: PkData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !d.dom.isEmpty {
                Text(d.dom).font(.archivo(17, vekt: 900)).foregroundColor(morkBlekk).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(rosa)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
            }
            rutenett(d)
            BlokkListe(m: m.blokker).padding(.top, 6)
        }
    }
}
