import SwiftUI
import UIKit
import WebKit

/// Skriv og drikk som native skjerm: klokka, kortet du skriver på (iPhonens dialog), bunken din som vokser,
/// kortet som trekkes med «Til deg!»-stempel, Skammekroken og slutten.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut tekstene som rom.js sdData gjør, og sender klokka,
/// stokkingen, «Trekk neste» og Skammekrok-stemmene rett til rommet. Nettsiden har fortsatt skrivingen (skjemaet i iPhonens
/// dialog, hvem kortet er til og forslagene), egne kortstokker, sluttknappene, lyden og vibrasjonen.
/// Med eldre rom.js (eller før rommet er hentet) brukes skjermen nettsiden sendte, som før.
struct SdHode: Identifiable { let id: String; let navn: String; let farge: String; let png: String }
struct SdTil: Identifiable { var id: String { v }; let v: String; let tekst: String; let farge: String }
struct SdSkam: Identifiable { let id: Int; let hode: SdHode; let fra: String; let tekst: String; let kommentar: String }
struct SdKast { let tittel: String, tekst: String, kanStemme: Bool, mitt: String, ja: String, nei: String, ikke: String, avbryt: String }

struct SdData {
    let fase: String, naa: Double, frist: Double, egen: Bool, pos: Int, sek: Double, tittel: String, chip: String, gul: Bool
    let intro: String, folk: [SdHode], med: String, start: String, vent: String, taMed: String, mineMed: String, lagre: String
    let til: [SdTil], tilValgt: String, tilEtikett: String, skriv: String, plass: String, startere: [String], skjemaId: String
    let bunke: [String], mine: Int, mineTekst: String, totaltTekst: String, stokk: String, stokkLink: String, tidUte: String
    let kortet: String, kortUnder: String, mottakere: [SdHode], tilAlle: String, tilDeg: String, tilMeg: Bool, trekkNr: String, kast: SdKast?
    let neste: String, nesteVent: String, kastLink: String
    let stempel: String, skamIntro: String, skam: [SdSkam], straff: String, videre: String
    let trukket: Int, trukketTekst: String, slutt: [[String: Any]], stua: String, mer: String

    static func hode(_ h: [String: Any]) -> SdHode { SdHode(id: h["id"] as? String ?? "", navn: h["navn"] as? String ?? "", farge: h["farge"] as? String ?? "", png: h["png"] as? String ?? "") }
    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func b(_ k: String) -> Bool { d[k] as? Bool ?? false }
        func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
        func i(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        fase = s("fase"); naa = n("naa"); frist = n("frist"); egen = b("egen"); pos = i("pos"); sek = n("sek"); tittel = s("tittel"); chip = s("chip"); gul = b("gul")
        intro = s("intro"); folk = (d["folk"] as? [[String: Any]] ?? []).map { SdData.hode($0) }; med = s("med"); start = s("start"); vent = s("vent"); taMed = s("taMed"); mineMed = s("mineMed"); lagre = s("lagre")
        til = (d["til"] as? [[String: Any]] ?? []).map { SdTil(v: $0["v"] as? String ?? "", tekst: $0["tekst"] as? String ?? "", farge: $0["farge"] as? String ?? "") }
        tilValgt = s("tilValgt"); tilEtikett = s("tilEtikett"); skriv = s("skriv"); plass = s("plass"); startere = d["startere"] as? [String] ?? []
        skjemaId = s("skjemaId").isEmpty ? "rfSkjema" : s("skjemaId")
        bunke = d["bunke"] as? [String] ?? []; mine = i("mine"); mineTekst = s("mineTekst"); totaltTekst = s("totaltTekst"); stokk = s("stokk"); stokkLink = s("stokkLink"); tidUte = s("tidUte")
        kortet = s("kortet"); kortUnder = s("kortUnder"); mottakere = (d["mottakere"] as? [[String: Any]] ?? []).map { SdData.hode($0) }
        tilAlle = s("tilAlle"); tilDeg = s("tilDeg"); tilMeg = b("tilMeg"); trekkNr = s("trekkNr")
        if let k = d["kast"] as? [String: Any] {
            kast = SdKast(tittel: k["tittel"] as? String ?? "", tekst: k["tekst"] as? String ?? "", kanStemme: k["kanStemme"] as? Bool ?? false, mitt: k["mitt"] as? String ?? "",
                          ja: k["ja"] as? String ?? "", nei: k["nei"] as? String ?? "", ikke: k["ikke"] as? String ?? "", avbryt: k["avbryt"] as? String ?? "")
        } else { kast = nil }
        neste = s("neste"); nesteVent = s("nesteVent"); kastLink = s("kastLink")
        stempel = s("stempel"); skamIntro = s("skamIntro")
        skam = (d["skam"] as? [[String: Any]] ?? []).enumerated().map { j, k in SdSkam(id: j, hode: SdData.hode(k), fra: k["fra"] as? String ?? "", tekst: k["tekst"] as? String ?? "", kommentar: k["kommentar"] as? String ?? "") }
        straff = s("straff"); videre = s("videre")
        trukket = i("trukket"); trukketTekst = s("trukketTekst"); slutt = d["slutt"] as? [[String: Any]] ?? []
        stua = s("stua").isEmpty ? "Stua" : s("stua"); mer = s("mer").isEmpty ? "Mer" : s("mer")
    }
}

extension SdData {
    private static let farger = ["#FF9CC2", "#63E2A8", "#FFD23F", "#7CC6FE", "#FF5B1F", "#C9B3FF", "#FFB38A", "#B8E986"]

    /// Ledeteksten i skrivefeltet følger hvem kortet er til (sdPlass i rom.js)
    static func plassTekst(_ til: String, en: Bool) -> String {
        switch til {
        case "alle": return en ? "Everyone wearing black drinks two" : "Alle som har på seg svart, drikker to"
        case "trekker": return en ? "Whoever draws this has to …" : "Den som trekker dette, må …"
        case "to": return en ? "These two cheers and tell …" : "Disse to skåler og forteller …"
        default: return en ? "Say who you last texted, or drink three" : "Fortell hvem du sist sendte melding til, eller drikk tre"
        }
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Skriv og drikk (ekstraVisning i rom.ts).
    /// Samme utregning som sdData i rom.js. `sist` er det nettsiden sendte sist: derfra kommer det nettsiden eier
    /// (hvem kortet er til, forslagene og sluttknappene). Ingenting hvis rommet ikke viser Skriv og drikk.
    static func fraRom(_ t: RomTilstand, hoder: [String: [String: String]], sist: [String: Any], naaMs: Double) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "regelfabrikken", let fase = s["fase"]?.tekst else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? "", vert = t.jegErVert, alle = t.spillere
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func farge(_ id: String) -> String {
            let i = alle.firstIndex { $0.id == id } ?? 0
            return SdData.farger[i % SdData.farger.count]
        }
        func hode(_ id: String) -> [String: Any] {
            var h: [String: Any] = [:]
            h["id"] = id; h["navn"] = id == meg ? T("Deg", "You") : navn(id); h["farge"] = farge(id); h["png"] = figurPng(hoder, id)
            return h
        }
        func tall(_ k: String) -> Int { Int(s[k]?.tall ?? 0) }
        func tekster(_ v: JSONVerdi?) -> [String] { (v?.liste ?? []).compactMap { $0.tekst } }

        let pos = tall("pos"), totalt = tall("totalt"), sek = tall("sek"), mineMed = tall("mineMed")
        let frist: Double = s["frist"]?.tall ?? 0
        let egen: Bool = s["egen"]?.bool ?? false

        var d: [String: Any] = [:]
        var tittel: String = T("Skriv og drikk", "Write & Drink")
        if fase == "trekk" { tittel += " · \(pos + 1)" + T(" av ", " of ") + "\(totalt)" }
        d["fase"] = fase; d["naa"] = NSNumber(value: t.naa); d["frist"] = NSNumber(value: fase == "skriv" ? frist : 0)
        d["egen"] = egen; d["pos"] = NSNumber(value: pos); d["sek"] = NSNumber(value: sek); d["tittel"] = tittel
        d["tilEtikett"] = T("Til", "To"); d["skjemaId"] = "rfSkjema"; d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        let taMed: String = T("Ta med kort fra kortstokkene dine", "Bring cards from your decks")
        let mineMedTekst: String = mineMed > 0 ? "\(mineMed)" + T(" tatt med", " brought") : ""

        if fase == "klar" {
            d["chip"] = T("Klar?", "Ready?")
            d["intro"] = T("Alle skriver drikkekort i ", "Everyone writes drinking cards for ") + "\(sek)" + T(" sekunder. Så stokkes de og trekkes – og noen er til deg.", " seconds. Then they are shuffled and drawn – and some are for you.")
            d["folk"] = alle.map { hode($0.id) }
            d["med"] = "\(alle.count)" + T(" med", " in")
            if vert { d["start"] = T("Start klokka", "Start the clock") }
            else { d["vent"] = T("Venter på at ", "Waiting for ") + navn(t.vert) + T(" starter klokka …", " to start the clock …") }
            d["taMed"] = taMed; d["mineMed"] = mineMedTekst
        } else if fase == "skriv" {
            d["taMed"] = taMed; d["mineMed"] = mineMedTekst
            let igjen: Int = max(0, Int(((frist - 3000 - naaMs) / 1000).rounded(.up)))
            let mine: [String] = tekster(s["mineKort"])
            // Hvem kortet kan være til: alle, den som trekker, hver av de andre, og to tilfeldige
            var valg: [[String: Any]] = []
            func leggTil(_ v: String, _ tekst: String, _ f: String) { var x: [String: Any] = [:]; x["v"] = v; x["tekst"] = tekst; x["farge"] = f; valg.append(x) }
            leggTil("alle", T("Alle", "Everyone"), "")
            leggTil("trekker", T("Den som trekker", "Whoever draws"), "")
            for p in alle where p.id != meg { leggTil(p.id, p.navn, farge(p.id)) }
            leggTil("to", T("To tilfeldige", "Two at random"), "")
            var tilValgt: String = sist["tilValgt"] as? String ?? ""
            if !valg.contains(where: { ($0["v"] as? String) == tilValgt }) { tilValgt = "alle" }
            d["chip"] = igjen > 0 ? T("Skriv!", "Write!") : T("Tiden er ute", "Time is up")
            d["gul"] = igjen > 0; d["tidUte"] = T("Tiden er ute", "Time is up")
            d["til"] = valg; d["tilValgt"] = tilValgt
            d["skriv"] = T("Skriv et kort", "Write a card"); d["plass"] = SdData.plassTekst(tilValgt, en: en)
            d["startere"] = sist["startere"] as? [String] ?? []
            d["bunke"] = Array(mine.suffix(3)); d["mine"] = NSNumber(value: mine.count)
            d["mineTekst"] = T("kort fra deg", "cards from you"); d["totaltTekst"] = "\(totalt)" + T(" i bunken", " in the pile")
            d["stokk"] = T("Stokk ", "Shuffle ") + "\(totalt)" + T(" kort", " cards")
            if vert { d["stokkLink"] = T("Stopp og stokk nå", "Stop and shuffle now") }
        } else if fase == "skam" {
            d["chip"] = T("Bunken er tom", "The pile is empty"); d["stempel"] = T("Skammekroken", "Corner of shame")
            d["skamIntro"] = T("Disse kortene kom aldri med i bunken.", "These cards never made it into the pile.")
            var skam: [[String: Any]] = []
            for k in s["skam"]?.liste ?? [] {
                let fra: String = k["fra"]?.tekst ?? ""
                var x = hode(fra)
                x["fra"] = (fra == meg ? T("Du", "You") : navn(fra)) + T(" skrev:", " wrote:")
                x["tekst"] = k["t"]?.tekst ?? ""; x["kommentar"] = k["kommentar"]?.tekst ?? ""
                skam.append(x)
            }
            d["skam"] = skam
            d["straff"] = T("Straff: én slurk for hvert forsøk.", "Penalty: one sip per attempt."); d["videre"] = T("Stokk og spill videre", "Shuffle and play on")
        } else if fase == "ferdig" {
            d["chip"] = T("Bunken er tom", "The pile is empty"); d["gul"] = true
            d["trukket"] = NSNumber(value: tall("trukket")); d["trukketTekst"] = T("kort trukket. Det var det.", "cards drawn. That was it.")
            // Sluttknappene («Ny skriverunde», «Samme bunke igjen») lager nettsiden
            if (sist["fase"] as? String) == "ferdig", let slutt = sist["slutt"] { d["slutt"] = slutt }
        } else {
            let mottakere: [String] = tekster(s["mottakere"])
            let tilMeg: Bool = mottakere.contains(meg)
            let kortet: String = s["kortet"]?.tekst ?? ""
            let trekker: String? = s["trekker"]?.tekst
            let chip: String
            if let tr = trekker { chip = tr == meg ? T("Du trakk", "You drew") : navn(tr) + T(" trakk", " drew") } else { chip = T("Trekk!", "Draw!") }
            d["chip"] = chip; d["kortet"] = kortet
            d["kortUnder"] = egen ? "" : T("Skrevet av en av dere", "Written by one of you")
            d["trekkNr"] = "\(pos):\(totalt):" + kortet
            d["tilMeg"] = tilMeg; d["tilDeg"] = T("Til deg!", "For you!")
            if !mottakere.isEmpty { d["mottakere"] = mottakere.map { hode($0) } }
            else { d["tilAlle"] = s["til"]?.tekst == "trekker" ? T("Til den som trekker", "To whoever draws") : T("Til alle", "To everyone") }
            let kk: JSONVerdi? = s["kast"]?.objekt == nil ? nil : s["kast"]
            if let kk {
                let ja = Int(kk["ja"]?.tall ?? 0), stemmere = Int(kk["stemmere"]?.tall ?? 0)
                var k: [String: Any] = [:]
                k["tittel"] = T("Kaste kortet i Skammekroken?", "Bin the card to the corner of shame?")
                k["tekst"] = "\(ja)" + T(" av ", " of ") + "\(stemmere)" + T(" har sagt ja. Alle må si ja.", " said yes. Everyone has to say yes.")
                k["kanStemme"] = kk["kanStemme"]?.bool ?? false; k["mitt"] = kk["mitt"]?.tekst ?? ""
                k["ja"] = T("Ja, kast", "Yes, bin it"); k["nei"] = T("Nei, behold", "No, keep it")
                k["ikke"] = T("Du kan ikke stemme på dette kortet.", "You can’t vote on this card."); k["avbryt"] = vert ? T("Avbryt", "Cancel") : ""
                d["kast"] = k
            }
            // «Trekk neste»: verten og den som trakk sist – resten ser hvem som går videre
            var videre: [String]? = nil
            if let l = s["videre"]?.liste { videre = l.compactMap { $0.tekst } }
            if videre?.contains(meg) ?? true { d["neste"] = T("Trekk neste", "Draw next") }
            else {
                var sett: [String] = []
                for id in videre ?? [] where !sett.contains(id) { sett.append(id) }
                d["nesteVent"] = sett.map { navn($0) }.joined(separator: T(" eller ", " or ")) + T(" går videre.", " moves on.")
            }
            if vert && !egen && kk == nil { d["kastLink"] = T("Kast i Skammekroken", "Bin to the corner of shame") }
            if !egen && s["alleKort"]?.liste != nil { d["lagre"] = T("Lagre kortene", "Save the cards") }
        }
        return d
    }
}

@MainActor
@Observable
final class SdModell: HarFigurer {
    var d: SdData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("sd")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til det nettsiden eier (se SdData.fraRom)
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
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
            for k in ["folk", "mottakere", "skam"] {
                for h in d[k] as? [[String: Any]] ?? [] { ut.append((id: h["id"] as? String ?? "", oi: false, png: h["png"] as? String ?? "")) }
            }
            return ut
        }
        bygg()
        // Nettsiden har nettopp sett noe nytt (f.eks. kortet du skrev): hent rommet med en gang
        if kobling.direkte { Task { await kobling.rom.hent() } }
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); d = nil; sist = [:]; klokkeVersjon = -1 }

    /// Rommet når det er hentet og viser Skriv og drikk – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("regelfabrikken") {
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            dict = SdData.fraRom(t, hoder: kobling.hoder, sist: sist, naaMs: naaMs())
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = SdData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) { d = ny }
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }
    /// Sekunder igjen å skrive (samme regning som nettsidens rfIgjen)
    func igjen(_ frist: Double) -> Int { max(0, Int(ceil((frist - 3000 - naaMs()) / 1000))) }

    /// Klokka, stokkingen, «Trekk neste», Skammekrok-stemmene og «Ny skriverunde»/«Samme bunke igjen» går rett til rommet.
    /// Mottakeren, setningsstarterne, «Ta med kort» og «Lagre kortene» hører til nettsidens skrivefelt og lager.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        var h: [String: Any] = ["handling": g]
        switch g {
        case "startklokke", "stokk", "rf-kast", "rf-kast-avbryt", "nytt", "rf-igjen", "runde": break
        case "neste": if let p = attrs["pos"], let pos = Int(p) { h["pos"] = pos }
        case "rf-kast-stem": h["ja"] = attrs["ja"] == "1"
        default: kobling.trykkNett(g, attrs); return
        }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
    /// Skrivingen: kortet i iPhonens dialog, og rett til rommet (skriv, med mottakeren som er valgt).
    /// Uten plass i rommet: nettsidens skjema.
    func skjema(_ id: String) {
        Haptikk.trykk()
        if kobling.direkte {
            let en: Bool = kobling.rom.lang == "en"
            let valgt: String = d?.tilValgt ?? ""
            let til: String = valgt.isEmpty ? "alle" : valgt
            let plass: String = (d?.plass ?? "").isEmpty ? (en ? "Write a card …" : "Skriv et kort …") : (d?.plass ?? "")
            let felt = SkriveDialog.Felt(navn: "tekst", plass: plass, maks: 140, verdi: "")
            SkriveDialog.vis(tittel: en ? "The card" : "Kortet", felter: [felt], knapp: en ? "Send" : "Send", avbryt: en ? "Cancel" : "Avbryt") { [weak self] svar in
                let tekst: String = String((svar["tekst"] ?? "").prefix(140))
                guard let self, !tekst.isEmpty else { return }
                let h: [String: Any] = ["handling": "skriv", "tekst": tekst, "til": til]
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

struct SkrivDrikkSkjerm: View {
    var m: SdModell
    @State private var tilValgt = ""
    @State private var kortInn = false
    private let rust = Color(red: 0.722, green: 0.22, blue: 0.039)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 12) {
                            switch d.fase {
                            case "klar": klar(d)
                            case "skriv": skriv(d)
                            case "skam": skam(d)
                            case "ferdig": ferdig(d)
                            default: trekk(d)
                            }
                        }
                        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
                }
            }
        }
        .foregroundColor(blekk)
        .onChange(of: m.d?.tilValgt ?? "") { v in if !v.isEmpty { tilValgt = v } }
        .onAppear { tilValgt = m.d?.tilValgt ?? "" }
    }

    // MARK: Toppen – tittel, chip, klokka og Stua/Mer
    private func topp(_ d: SdData) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(d.tittel).font(.archivo(12, vekt: 700)).opacity(0.65).lineLimit(1)
                if d.fase == "skriv" && d.frist > 0 {
                    TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                        let n = m.igjen(d.frist)
                        Text(n > 0 ? d.chip : d.tidUte).font(.archivo(16, vekt: 900)).foregroundColor(n > 0 ? rust : blekk).lineLimit(2)
                    }
                } else {
                    Text(d.chip).font(.archivo(16, vekt: 900)).foregroundColor(d.gul ? rust : blekk).lineLimit(2)
                }
            }
            Spacer()
            if d.fase == "skriv" && d.frist > 0 { klokke(d) }
            DelUtKnapp { m.trykk("del-ut") }
            liten(d.stua, "sofa.fill") { m.trykk("stua-ark") }
            liten(d.mer, "ellipsis") { m.trykk("mer-ark") }
        }
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 8)
    }

    /// Klokka: en kake som spises opp, tallet i midten – oransje de siste ti sekundene
    private func klokke(_ d: SdData) -> some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let n = m.igjen(d.frist)
            let andel = d.sek > 0 ? max(0, min(1, (d.frist - 3000 - m.naaMs()) / (d.sek * 1000))) : 0
            ZStack {
                Circle().fill(kortFarge)
                Kake(andel: andel).fill(n <= 10 ? oransje : gul)
                Circle().stroke(morkBlekk, lineWidth: 2.5)
                Text("\(n)").font(.archivo(16, vekt: 900)).foregroundColor(blekk)
                    .padding(.horizontal, 6).background(Capsule().fill(kortFarge.opacity(0.85)))
            }
            .frame(width: 44, height: 44)
        }
    }

    private func hode(_ png: String, _ px: CGFloat) -> some View { Figur(png, px) }

    private func farge(_ hex: String) -> Color {
        var h = hex.trimmingCharacters(in: .whitespaces); if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return gul }
        return Color(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }

    // MARK: Klar – hva som skjer, hvem som er med, og vertens startknapp
    @ViewBuilder private func klar(_ d: SdData) -> some View {
        Text(d.intro).font(.archivo(20, vekt: 700)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 4, y: 4))
        HStack(spacing: 8) {
            Hodestabel(antall: d.folk.count, maks: 7, storrelse: 36) { i in hode(d.folk[i].png, 36) }
            Text(d.med).font(.archivo(13, vekt: 800)).opacity(0.7)
        }
        if !d.start.isEmpty { storKnapp(d.start) { m.trykk("startklokke") } }
        if !d.vent.isEmpty { Text(d.vent).font(.archivo(15, vekt: 600)).opacity(0.7) }
        taMed(d)
    }

    /// Kort fra kortstokkene dine: nettsidens velger åpnes som ark over denne skjermen
    @ViewBuilder private func taMed(_ d: SdData) -> some View {
        if !d.taMed.isEmpty {
            HStack(spacing: 6) {
                lenke(d.taMed) { m.trykk("rf-velg") }
                if !d.mineMed.isEmpty { Text("· " + d.mineMed).font(.archivo(13, vekt: 800)).opacity(0.7) }
            }.frame(maxWidth: .infinity)
        }
    }

    // MARK: Skriv – til hvem, kortet (dialogen), forslag, og bunken din
    @ViewBuilder private func skriv(_ d: SdData) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let n = m.igjen(d.frist)
            VStack(alignment: .leading, spacing: 12) {
                if n > 0 {
                    VStack(alignment: .leading, spacing: 12) {
                        FlytLayout(spacing: 6) {
                            Text(d.tilEtikett.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6).padding(.trailing, 2)
                            ForEach(d.til) { t in
                                let paa = tilValgt == t.v
                                Button(action: { tilValgt = t.v; m.trykk("rf-til", ["til": t.v]) }) {
                                    Text(t.tekst).font(.archivo(14, vekt: 800))
                                        .foregroundColor(paa ? (t.farge.isEmpty ? lys : morkBlekk) : blekk)
                                        .padding(.horizontal, 11).padding(.vertical, 7)
                                        .background(Capsule().fill(paa ? (t.farge.isEmpty ? blekk : farge(t.farge)) : kortFarge))
                                        .overlay(Capsule().stroke(blekk, lineWidth: 2.5))
                                        .background(Capsule().fill(blekk).offset(x: paa ? 1 : 3, y: paa ? 1 : 3))
                                        .offset(x: paa ? 2 : 0, y: paa ? 2 : 0)
                                }.buttonStyle(.plain)
                            }
                        }
                        Button(action: { m.skjema(d.skjemaId) }) {
                            HStack(alignment: .top, spacing: 10) {
                                Text(d.plass).font(.archivo(18, vekt: 800)).opacity(0.45).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                Image(systemName: "pencil").font(.system(size: 18, weight: .bold)).opacity(0.6)
                            }
                            .padding(12).frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
                            .background(RoundedRectangle(cornerRadius: 4).fill(papir))
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(blekk, style: StrokeStyle(lineWidth: 2.5, dash: [8, 6])))
                        }.buttonStyle(.plain)
                        VStack(spacing: 6) {
                            ForEach(d.startere, id: \.self) { t in
                                Button(action: { m.trykk("rf-starter", ["t": t]) }) {
                                    Text(t).font(.archivo(13, vekt: 800)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                        .padding(.horizontal, 10).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
                                        .background(RoundedRectangle(cornerRadius: 4).fill(papir)).overlay(RoundedRectangle(cornerRadius: 4).stroke(blekk, lineWidth: 2))
                                }.buttonStyle(.plain)
                            }
                        }
                        storKnapp(d.skriv) { m.skjema(d.skjemaId) }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 8).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 8).stroke(blekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 8).fill(blekk).offset(x: 6, y: 6))
                }
                bunken(d)
                if n <= 0 { storKnapp(d.stokk) { m.trykk("stokk") } }
                else if !d.stokkLink.isEmpty { lenke(d.stokkLink) { m.trykk("stokk") }.frame(maxWidth: .infinity) }
                if n > 0 { taMed(d) }
            }
        }
    }

    /// Bunken din: de siste tre kortene i en stabel, og tallet som dunker når et nytt kort lander
    private func bunken(_ d: SdData) -> some View {
        HStack(alignment: .bottom, spacing: 12) {
            ZStack(alignment: .bottomLeading) {
                ForEach(Array(d.bunke.enumerated()), id: \.offset) { i, t in
                    Text(t).font(.archivo(11, vekt: 800)).foregroundColor(morkBlekk).lineLimit(4).multilineTextAlignment(.leading)
                        .padding(8).frame(width: 130, height: 84, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 2.5))
                        .background(RoundedRectangle(cornerRadius: 6).fill(morkBlekk).offset(x: 3, y: 3))
                        .rotationEffect(.degrees(Double(i - 1) * 3))
                        .offset(x: CGFloat(i) * 5, y: CGFloat(-i) * 3)
                        .transition(.asymmetric(insertion: .offset(y: -140).combined(with: .opacity), removal: .opacity))
                        .id(t + "\(d.mine - d.bunke.count + i)")
                }
            }
            .frame(width: 150, height: 104, alignment: .bottomLeading)
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(d.mine)").font(.archivo(46, vekt: 900)).lineLimit(1)
                    .scaleEffect(kortInn ? 1.18 : 1, anchor: .bottomTrailing)
                    .animation(.spring(response: 0.3, dampingFraction: 0.45), value: kortInn)
                Text(d.mineTekst).font(.archivo(12, vekt: 800)).opacity(0.6)
                Text(d.totaltTekst).font(.archivo(12, vekt: 800)).opacity(0.6)
            }
        }
        .frame(minHeight: 108)
        .onChange(of: d.mine) { _ in
            kortInn = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { kortInn = false }
        }
    }

    // MARK: Trekk – kortet, hvem det er til, kast-avstemning og videre
    @ViewBuilder private func trekk(_ d: SdData) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                if d.tilMeg {
                    RoundedRectangle(cornerRadius: 10).fill(gul).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
                }
                VStack(spacing: 0) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10).fill(kortFarge).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3)).rotationEffect(.degrees(3)).padding(.horizontal, 4)
                        RoundedRectangle(cornerRadius: 10).fill(kortFarge).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3)).rotationEffect(.degrees(-2)).padding(.horizontal, 2)
                        kortet(d)
                    }
                }
                .padding(.horizontal, d.tilMeg ? 12 : 0).padding(.top, d.tilMeg ? 56 : 0).padding(.bottom, d.tilMeg ? 16 : 0)
                if d.tilMeg {
                    Text(d.tilDeg.uppercased()).font(.archivo(44, vekt: 900)).foregroundColor(gul)
                        .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 8)
                        .background(Rectangle().fill(morkBlekk)).background(Rectangle().fill(oransje).offset(x: 6, y: 6))
                        .rotationEffect(.degrees(-3))
                        .scaleEffect(kortInn ? 1 : 1.6, anchor: .topLeading).opacity(kortInn ? 1 : 0)
                        .offset(x: 10, y: -8)
                }
            }
            .padding(.top, d.tilMeg ? 10 : 0)
        }
        .id(d.trekkNr)
        .onAppear { kortInn = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { kortInn = true } } }
        if let k = d.kast { kast(k) }
        if !d.neste.isEmpty { storKnapp(d.neste) { m.trykk("neste", ["pos": String(d.pos)]) } }
        if !d.nesteVent.isEmpty { Text(d.nesteVent).font(.archivo(15, vekt: 600)).opacity(0.7).frame(maxWidth: .infinity) }
        if !d.kastLink.isEmpty { lenke(d.kastLink) { m.trykk("rf-kast") }.frame(maxWidth: .infinity) }
        if !d.lagre.isEmpty { lenke(d.lagre) { m.trykk("lagrestokk") }.frame(maxWidth: .infinity) }
    }

    /// Selve kortet: hvem det er til øverst, teksten stor, og hvor det kom fra
    private func kortet(_ d: SdData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            FlytLayout(spacing: 8) {
                if d.mottakere.isEmpty {
                    Text(d.tilAlle.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
                } else {
                    Text(d.tilEtikett.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
                    ForEach(d.mottakere) { h in
                        HStack(spacing: 6) { hode(h.png, 24); Text(h.navn).font(.archivo(14, vekt: 900)) }
                            .padding(.leading, 3).padding(.trailing, 10).padding(.vertical, 3).foregroundColor(morkBlekk)
                            .background(Capsule().fill(gul)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2.5))
                    }
                }
            }
            Spacer(minLength: 0)
            Text(d.kortet).font(.archivo(d.kortet.count > 90 ? 24 : 30, vekt: 900)).lineSpacing(1).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            if !d.kortUnder.isEmpty { Text(d.kortUnder).font(.archivo(12, vekt: 800)).opacity(0.6) }
        }
        .padding(18).frame(maxWidth: .infinity, minHeight: 300, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 8, y: 8))
        .scaleEffect(kortInn ? 1 : 0.94).rotationEffect(.degrees(kortInn ? 0 : -4)).offset(y: kortInn ? 0 : 30).opacity(kortInn ? 1 : 0)
    }

    /// Kast i Skammekroken? Alle unntatt den som skrev kortet stemmer
    private func kast(_ k: SdKast) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(k.tittel).font(.archivo(16, vekt: 900))
            Text(k.tekst).font(.archivo(13, vekt: 700))
            if k.kanStemme {
                HStack(spacing: 8) {
                    kastKnapp(k.ja, paa: k.mitt == "ja") { m.trykk("rf-kast-stem", ["ja": "1"]) }
                    kastKnapp(k.nei, paa: false) { m.trykk("rf-kast-stem", ["ja": "0"]) }
                }
            } else { Text(k.ikke).font(.archivo(13, vekt: 700)) }
            if !k.avbryt.isEmpty { lenke(k.avbryt) { m.trykk("rf-kast-avbryt") } }
        }
        .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).foregroundColor(morkBlekk)
        .background(RoundedRectangle(cornerRadius: 6).fill(rosa)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 6).fill(morkBlekk).offset(x: 3, y: 3))
    }
    private func kastKnapp(_ t: String, paa: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(15, vekt: 900)).foregroundColor(morkBlekk).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).frame(minHeight: 48)
                .background(RoundedRectangle(cornerRadius: 4).fill(paa ? oransje : lys)).overlay(RoundedRectangle(cornerRadius: 4).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 4).fill(morkBlekk).offset(x: 3, y: 3))
        }.buttonStyle(.plain)
    }

    // MARK: Skammekroken
    @ViewBuilder private func skam(_ d: SdData) -> some View {
        Text(d.stempel.uppercased()).font(.archivo(44, vekt: 900)).foregroundColor(morkBlekk).lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 10)
            .background(Rectangle().fill(oransje)).overlay(Rectangle().stroke(morkBlekk, lineWidth: 4))
            .background(Rectangle().fill(morkBlekk).offset(x: 8, y: 8))
            .rotationEffect(.degrees(-3)).padding(.top, 8).padding(.bottom, 6)
        Text(d.skamIntro).font(.archivo(15, vekt: 700))
        ForEach(d.skam) { k in
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) { hode(k.hode.png, 28); Text(k.fra).font(.archivo(17, vekt: 900)) }
                Text("«" + k.tekst + "»").font(.archivo(16, vekt: 700)).strikethrough(true, color: blekk).opacity(0.6).fixedSize(horizontal: false, vertical: true)
                if !k.kommentar.isEmpty { Text(k.kommentar).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
            }
            .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 6).stroke(blekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 6).fill(blekk).offset(x: 4, y: 4))
        }
        Text(d.straff.uppercased()).font(.archivo(16, vekt: 900)).foregroundColor(morkBlekk)
            .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(gul)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 3))
        storKnapp(d.videre) { m.trykk("neste") }
    }

    // MARK: Ferdig – hvor mange kort, og hva nå
    @ViewBuilder private func ferdig(_ d: SdData) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(d.trukket)").font(.archivo(64, vekt: 900))
            Text(d.trukketTekst).font(.archivo(18, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 10).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 10).fill(blekk).offset(x: 4, y: 4))
        BlokkListe(m: m.blokker).padding(.top, 6)
    }

    private func storKnapp(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(18, vekt: 900)).foregroundColor(morkBlekk).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).frame(minHeight: 60).padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(.plain)
    }
    private func lenke(_ t: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(t).font(.archivo(14, vekt: 700)).underline().opacity(0.8).padding(.vertical, 6) }.buttonStyle(.plain)
    }
}

/// Kakestykket i klokka: fylt fra toppen og med klokka, krymper når tida går
struct Kake: Shape {
    var andel: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        guard andel > 0 else { return p }
        let c = CGPoint(x: r.midX, y: r.midY), rad = min(r.width, r.height) / 2 - 3
        p.move(to: c)
        p.addArc(center: c, radius: rad, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * andel), clockwise: false)
        p.closeSubpath()
        return p
    }
}
