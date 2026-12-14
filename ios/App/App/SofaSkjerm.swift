import SwiftUI
import UIKit
import WebKit

/// Sofa-lekene på én telefon som native skjerm: kortet som leses høyt med 3–2–1, bomba i Kategorier som går rundt,
/// og kortet i Ring of Fire. Skjermen leser rommet selv (EnData.fraRom), teller ned og holder
/// bombas klokke selv, og sender «neste kort» rett til rommet. Nettsiden under holder lyden og sluttknappene.
struct EnKat { let etikett: String, tekst: String }
struct EnBombe { let fase: String, start: Double, lengde: Double, paa: String, tittel: String, tekst: String, knapp: String, g: String }
struct EnKopp { let etikett: String, konger: Int, tekst: String }
struct EnRof { let v: String, s: String, rod: Bool, regel: String, tekst: String, em: String }
struct EnEe { let enten: String, a: String, eller: String, b: String }
struct EnLest { let k: String, t: String }
struct EnTell { let fase: String, tall: Int, knapp: String, si: String, regel: String }
/// Kategorikongen i sofaen: kategorikortene, spørsmålet som leses høyt og fasiten (enQz i rom.js)
struct EnQzKort: Identifiable { let id: String, navn: String, droy: Bool }
struct EnQz {
    let fase: String, hand: [EnQzKort], trekk: String, tilfeldig: String, katNavn: String, katDroy: Bool, les: String, q: String, alt: [String], nr: Int
    let hvordan: String, fasitEtikett: String, fasit: String, info: String, drikk: String, visFasit: String
    init(_ x: [String: Any]) {
        func s(_ k: String) -> String { x[k] as? String ?? "" }
        fase = s("fase"); trekk = s("trekk"); tilfeldig = s("tilfeldig"); les = s("les"); q = s("q"); hvordan = s("hvordan")
        fasitEtikett = s("fasitEtikett"); fasit = s("fasit"); info = s("info"); drikk = s("drikk"); visFasit = s("visFasit")
        nr = (x["nr"] as? NSNumber)?.intValue ?? 0
        alt = x["alt"] as? [String] ?? []
        hand = (x["hand"] as? [[String: Any]] ?? []).map { EnQzKort(id: $0["id"] as? String ?? "", navn: $0["navn"] as? String ?? "", droy: $0["droy"] as? Bool ?? false) }
        let kat = x["kat"] as? [String: Any]
        katNavn = kat?["navn"] as? String ?? ""; katDroy = kat?["droy"] as? Bool ?? false
    }
}

struct EnData {
    let lek: String, pos: Int, runde: Int, ferdig: Bool, naa: Double, rundt: Bool, tittel: String, chip: String, gul: Bool
    let regel: String, kat: EnKat?, bombe: EnBombe?, kopp: EnKopp?, rof: EnRof?, ee: EnEe?, lest: EnLest?, tell: EnTell?, qz: EnQz?, klar: Bool, neste: String
    let slutt: [[String: Any]], stua: String, mer: String
    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func n(_ k: String) -> Double { (d[k] as? NSNumber)?.doubleValue ?? 0 }
        func b(_ k: String) -> Bool { d[k] as? Bool ?? false }
        lek = s("lek"); pos = Int(n("pos")); runde = Int(n("runde")); ferdig = b("ferdig"); naa = n("naa"); rundt = b("rundt"); tittel = s("tittel"); chip = s("chip"); gul = b("gul")
        regel = s("regel"); klar = b("klar"); neste = s("neste")
        if let x = d["kat"] as? [String: Any] { kat = EnKat(etikett: x["etikett"] as? String ?? "", tekst: x["tekst"] as? String ?? "") } else { kat = nil }
        if let x = d["bombe"] as? [String: Any] {
            bombe = EnBombe(fase: x["fase"] as? String ?? "klar", start: (x["start"] as? NSNumber)?.doubleValue ?? 0, lengde: (x["lengde"] as? NSNumber)?.doubleValue ?? 0, paa: x["paa"] as? String ?? "",
                            tittel: x["tittel"] as? String ?? "", tekst: x["tekst"] as? String ?? "", knapp: x["knapp"] as? String ?? "", g: x["g"] as? String ?? "en-bombe-start")
        } else { bombe = nil }
        if let x = d["kopp"] as? [String: Any] { kopp = EnKopp(etikett: x["etikett"] as? String ?? "", konger: (x["konger"] as? NSNumber)?.intValue ?? 0, tekst: x["tekst"] as? String ?? "") } else { kopp = nil }
        if let x = d["rof"] as? [String: Any] { rof = EnRof(v: x["v"] as? String ?? "", s: x["s"] as? String ?? "", rod: x["rod"] as? Bool ?? false, regel: x["regel"] as? String ?? "", tekst: x["tekst"] as? String ?? "", em: x["em"] as? String ?? "") } else { rof = nil }
        if let x = d["ee"] as? [String: Any] { ee = EnEe(enten: x["enten"] as? String ?? "", a: x["a"] as? String ?? "", eller: x["eller"] as? String ?? "", b: x["b"] as? String ?? "") } else { ee = nil }
        if let x = d["lest"] as? [String: Any] { lest = EnLest(k: x["k"] as? String ?? "", t: x["t"] as? String ?? "") } else { lest = nil }
        if let x = d["qz"] as? [String: Any] { qz = EnQz(x) } else { qz = nil }
        if let x = d["tell"] as? [String: Any] { tell = EnTell(fase: x["fase"] as? String ?? "klar", tall: (x["tall"] as? NSNumber)?.intValue ?? 3, knapp: x["knapp"] as? String ?? "", si: x["si"] as? String ?? "", regel: x["regel"] as? String ?? "") } else { tell = nil }
        slutt = d["slutt"] as? [[String: Any]] ?? []
        stua = s("stua").isEmpty ? "Stua" : s("stua"); mer = s("mer").isEmpty ? "Mer" : s("mer")
    }
}

/// Det telefonen selv holder styr på i sofa-lekene (enTell og enBombe i rom.js): nedtellingen 3–2–1 og bomba.
/// `k` er kortet det gjelder («runde:pos»). Klokka til bomba er telefonens egen (ms).
struct EnLokal {
    var tellK = "", tellFase = "klar", tellTall = 3
    var bombeK = "", bombeFase = "klar", holder = 0, start: Double = 0, lengde: Double = 0
}

extension EnData {
    /// Lekene på én telefon: «leser» (les høyt, tell ned) eller «rundt» (telefonen går fra hånd til hånd) – EN_LEKER i rom.js
    static func lekInfo(_ id: String, en: Bool) -> (rundt: Bool, navn: String)? {
        switch id {
        case "jeg-har-aldri": return (false, en ? "Never have I ever" : "Jeg har aldri")
        case "pekeleken": return (false, en ? "Most likely to" : "Pekeleken")
        case "enten-eller": return (false, en ? "Would you rather" : "Enten eller")
        case "samme": return (false, en ? "The herd" : "Saueflokken")
        case "nodt-eller-sannhet": return (false, en ? "Truth or dare" : "Nødt eller sannhet")
        case "kategorier": return (true, en ? "Categories" : "Kategorier")
        case "ring-of-fire": return (true, "Ring of Fire")
        case "quiz": return (false, en ? "Category King" : "Kategorikongen")
        default: return nil
        }
    }
    /// Ropet etter 3–2–1 og regelen under (EN_TELL i rom.js) – ingenting for leker uten nedtelling
    static func tellTekst(_ lek: String, en: Bool) -> (si: String, regel: String)? {
        switch lek {
        case "jeg-har-aldri": return en ? ("Drink!", "Done it? Drink – all at once.") : ("Drikk!", "Har du gjort det? Drikk – alle samtidig.")
        case "pekeleken": return en ? ("Point!", "Most fingers drinks that many sips.") : ("Pek!", "Flest fingre drikker like mange slurker.")
        case "enten-eller": return en ? ("Say it!", "Fewest on your side? Drink 1. A tie? Everyone drinks.") : ("Si det!", "Færrest på sin side? Drikk 1. Likt? Alle drikker.")
        case "samme": return en ? ("Say it!", "Said something nobody else did? Black sheep – drink 1.") : ("Si det!", "Sa du noe ingen andre sa? Du er et svart får – drikk 1.")
        default: return nil
        }
    }
    /// Kortet det gjelder: «runde:pos»
    static func nokkel(_ t: RomTilstand) -> String {
        let runde = Int(t.spill?["runde"]?.tall ?? 1), pos = Int(t.spill?["pos"]?.tall ?? 0)
        return "\(runde):\(pos)"
    }
    /// Alle som er med rundt telefonen, i rekkefølgen den går (enFolk i rom.js)
    static func folk(_ t: RomTilstand) -> [String] {
        var ut: [String] = []
        for x in t.spill?["lesere"]?.liste ?? [] { if let id = x.tekst { ut.append(id) } }
        if ut.isEmpty { ut.append(t.vert) }
        for sp in t.spillere where !ut.contains(sp.id) { ut.append(sp.id) }
        return ut
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av leken på én telefon (enVisning i rom.ts).
    /// Samme utregning som enData i rom.js. `lokal` er nedtellingen og bomba (telefonen holder dem selv),
    /// `sist` det nettsiden sendte sist (sluttknappene). Ingenting hvis rommet ikke viser en lek på én telefon.
    static func fraRom(_ t: RomTilstand, sist: [String: Any], lokal: EnLokal) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "en" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        // Navn: de med egen telefon og de som bare sitter i sofaen
        var sofaNavn: [String: String] = [:]
        for x in t.raa["stua"]?["sofa"]?.liste ?? [] { if let id = x["id"]?.tekst { sofaNavn[id] = x["navn"]?.tekst ?? "?" } }
        func navn(_ id: String?) -> String {
            if let sp = t.spiller(id) { return sp.navn }
            if let id, let n = sofaNavn[id] { return n }
            return "?"
        }
        func duNavn(_ id: String?) -> String { id == meg ? T("du", "you") : navn(id) }
        func stor(_ x: String) -> String { x.prefix(1).uppercased() + x.dropFirst() }

        let lek: String = s["lek"]?.tekst ?? ""
        let info = EnData.lekInfo(lek, en: en)
        let rundt: Bool = info?.rundt ?? false
        let lekNavn: String = info?.navn ?? (s["navn"]?.tekst ?? lek)
        let ferdig: Bool = s["ferdig"]?.bool ?? false
        let leser: String? = s["leser"]?.tekst, neste: String? = s["neste"]?.tekst
        let konger = Int(s["konger"]?.tall ?? 0)
        let nk = EnData.nokkel(t)
        let k: JSONVerdi? = s["kort"]?.objekt != nil ? s["kort"] : nil
        let kortTekst: String = k?["t"]?.tekst ?? ""

        var d: [String: Any] = [:]
        d["lek"] = lek; d["pos"] = NSNumber(value: Int(s["pos"]?.tall ?? 0)); d["runde"] = NSNumber(value: Int(s["runde"]?.tall ?? 1))
        d["ferdig"] = ferdig; d["naa"] = NSNumber(value: Date().timeIntervalSince1970 * 1000); d["rundt"] = rundt
        d["tittel"] = lekNavn + T(" · én telefon", " · one phone")
        var chip: String
        if ferdig { chip = T("Bunken er tom", "Deck done") }
        else if rundt { chip = stor(duNavn(leser)) + T(" har telefonen", " has the phone") }
        else { chip = navn(leser) + T(" leser", " reads") }
        d["gul"] = !ferdig; d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")

        if ferdig {
            d["chip"] = chip
            let fjerde: Bool = lek == "ring-of-fire" && konger >= 4
            d["regel"] = fjerde ? T("Fjerde konge er trukket – leken er over.", "The fourth king is drawn – the game is over.") : ""
            // Sluttknappene («Spill igjen» og kvelden) bygger nettsiden
            if (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
            return d
        }

        if lek == "kategorier" {
            let folk = EnData.folk(t)
            let antall = Swift.max(1, folk.count)
            let h: String = folk.isEmpty ? "" : folk[lokal.holder % antall]
            let hn: String = folk.isEmpty ? "" : folk[(lokal.holder + 1) % antall]
            let gjelder: Bool = lokal.bombeK == nk
            let fase: String = gjelder ? lokal.bombeFase : "klar"
            let gaar: Bool = fase == "gaar", bom: Bool = fase == "bom"
            var tittel: String, tekst: String, knapp: String, g: String
            if bom {
                chip = T("Bomba smalt!", "The bomb went off!")
                tittel = T("BOM!", "BOOM!"); tekst = navn(h) + T(" drikker 2", " drinks 2")
                knapp = T("Ny kategori", "New category"); g = "en-bom-neste"
            } else if gaar {
                chip = navn(h) + T(" har bomba", " has the bomb")
                tittel = chip
                tekst = T("Si et ord som passer, og gi telefonen videre. Ingen vet når den smeller.", "Say a word that fits and pass the phone on. Nobody knows when it blows.")
                knapp = T("Sagt! Gi til ", "Said it! Pass to ") + navn(hn) + " →"; g = "en-bombe-send"
            } else {
                chip = T("Les kategorien høyt", "Read the category out")
                tittel = T("Klar?", "Ready?")
                tekst = T("Les kategorien høyt, trykk start og gi telefonen til ", "Read the category out, tap start and pass the phone to ") + navn(h) + "."
                knapp = T("Start bomba", "Start the bomb"); g = "en-bombe-start"
            }
            d["chip"] = chip
            var kat: [String: Any] = [:]
            kat["etikett"] = T("Kategori", "Category"); kat["tekst"] = kortTekst
            d["kat"] = kat
            var bombe: [String: Any] = [:]
            bombe["fase"] = fase; bombe["start"] = NSNumber(value: gjelder ? lokal.start : 0); bombe["lengde"] = NSNumber(value: gjelder ? lokal.lengde : 0)
            bombe["holder"] = h; bombe["paa"] = h; bombe["tittel"] = tittel; bombe["tekst"] = tekst; bombe["knapp"] = knapp; bombe["g"] = g
            d["bombe"] = bombe
            return d
        }
        d["chip"] = chip

        // Kategorikongen: velg kategori, les høyt, 3 – 2 – 1, fasit (enQz i rom.js)
        if lek == "quiz", let q = s["qz"], q.objekt != nil {
            let fase: String = q["fase"]?.tekst ?? "trekk", type: String = q["type"]?.tekst ?? ""
            let droy: Bool = q["kat"]?["droy"]?.bool ?? false
            let pos = Int(s["pos"]?.tall ?? 0), antall = Int(s["antall"]?.tall ?? 0)
            d["chip"] = T("Spørsmål ", "Question ") + "\(pos + 1)" + T(" av ", " of ") + "\(antall) · " + navn(leser) + T(" leser", " reads")
            var x: [String: Any] = [:]
            x["fase"] = fase
            var hand: [[String: Any]] = []
            for k in q["hand"]?.liste ?? [] { hand.append(["id": k["id"]?.tekst ?? "", "navn": k["navn"]?.tekst ?? "", "droy": k["droy"]?.bool ?? false]) }
            x["hand"] = hand
            x["trekk"] = navn(leser) + T(" velger kategori for alle. Ett kort er drøyt – feil der koster 2.", " picks a category for everyone. One card is spicy – wrong there costs 2.")
            x["tilfeldig"] = T("Tilfeldig kategori", "Random category")
            if let kat = q["kat"], kat.objekt != nil { x["kat"] = ["navn": kat["navn"]?.tekst ?? "", "droy": droy] }
            x["les"] = T("Les høyt", "Read it out"); x["q"] = q["q"]?.tekst ?? ""
            x["alt"] = (q["alt"]?.liste ?? []).compactMap { $0.tekst }
            let nr = Int(q["nr"]?.tall ?? 0)
            x["nr"] = NSNumber(value: nr)
            let hvordan: String = type == "valg" ? T("Svar med fingrene: 1 – 4", "Answer with your fingers: 1 – 4") : type == "sant" ? T("Tommel opp = sant, ned = usant", "Thumb up = true, down = false")
                : type == "tall" ? T("Alle roper et tall", "Everyone shouts a number") : T("Alle roper svaret", "Everyone shouts the answer")
            x["hvordan"] = hvordan
            x["fasitEtikett"] = T("Riktig svar", "Right answer")
            x["fasit"] = (nr > 0 ? "\(nr) · " : "") + (q["fasit"]?.tekst ?? "")
            x["info"] = q["info"]?.tekst ?? ""
            let n = droy ? 2 : 1
            x["drikk"] = type == "tall" ? T("Lengst unna drikker \(n).", "Farthest off drinks \(n).") : T("Bommet du? Ta \(n) " + (n > 1 ? "slurker." : "slurk."), "Missed? Take \(n) " + (n > 1 ? "sips." : "sip."))
            x["visFasit"] = T("Vis fasit", "Show the answer")
            d["qz"] = x
            if fase == "spm" {
                let tf: String = lokal.tellK == nk ? lokal.tellFase : "klar"
                var tell: [String: Any] = [:]
                tell["fase"] = tf; tell["tall"] = NSNumber(value: lokal.tellK == nk ? lokal.tellTall : 3)
                tell["knapp"] = T("Les høyt, så tell ned", "Read it out, then count down")
                tell["si"] = type == "valg" || type == "sant" ? T("Vis nå!", "Show now!") : T("Si det!", "Say it!")
                tell["regel"] = hvordan
                d["tell"] = tell
            }
            d["klar"] = fase == "fasit"
            d["neste"] = pos + 1 >= antall ? T("Se slutten", "See the end") : T("Neste spørsmål – ", "Next question – ") + navn(neste) + T(" leser", " reads")
            return d
        }

        if lek == "ring-of-fire" {
            let siste: Bool = (k?["konge"]?.bool ?? false) && konger >= 4
            var kopp: [String: Any] = [:]
            kopp["etikett"] = T("Kongekoppen", "King’s cup"); kopp["konger"] = NSNumber(value: konger); kopp["tekst"] = "\(konger)" + T(" av 4 konger", " of 4 kings")
            d["kopp"] = kopp
            var regel: String = k?["regel"]?.tekst ?? "", tekst: String = k?["tekst"]?.tekst ?? "", em: String
            if siste {
                regel = T("Fjerde konge!", "Fourth king!")
                tekst = stor(duNavn(leser)) + T(" drikker opp koppen.", " finishes the cup.")
                em = T("Trykk for å avslutte", "Tap to finish")
            } else {
                em = T("Les regelen høyt – gi telefonen til ", "Read the rule out – pass the phone to ") + duNavn(neste) + T(", som trykker for neste kort", ", who taps for the next card")
            }
            var rof: [String: Any] = [:]
            rof["v"] = k?["v"]?.tekst ?? ""; rof["s"] = k?["s"]?.tekst ?? ""; rof["rod"] = k?["rod"]?.bool ?? false
            rof["regel"] = regel; rof["tekst"] = tekst; rof["em"] = em
            d["rof"] = rof
            return d
        }

        // Lese-lekene: kortet, så 3 – 2 – 1
        if lek == "enten-eller", let a = s["a"]?.tekst, !a.isEmpty {
            var ee: [String: Any] = [:]
            ee["enten"] = T("Enten", "Either"); ee["a"] = a; ee["eller"] = T("Eller", "Or"); ee["b"] = s["b"]?.tekst ?? ""
            d["ee"] = ee
        } else {
            var etikett: String = k?["k"]?.tekst ?? ""
            if etikett.isEmpty && lek == "samme" { etikett = T("Tenk som flokken", "Think like the herd") }
            var lest: [String: Any] = [:]
            lest["k"] = etikett; lest["t"] = kortTekst
            d["lest"] = lest
        }
        let tf: String = lokal.tellK == nk ? lokal.tellFase : "klar"
        var klar = true
        if let tell = EnData.tellTekst(lek, en: en) {
            var x: [String: Any] = [:]
            x["fase"] = tf; x["tall"] = NSNumber(value: lokal.tellK == nk ? lokal.tellTall : 3)
            x["knapp"] = T("Les høyt, så tell ned", "Read it out, then count down"); x["si"] = tell.si; x["regel"] = tell.regel
            d["tell"] = x
            klar = tf == "sagt"
        } else {
            d["regel"] = lek == "nodt-eller-sannhet" ? T("Den i stolen velger, og gjør det – eller drikker.", "Whoever is in the chair picks, and does it – or drinks.") : T("Les høyt.", "Read it out.")
        }
        d["klar"] = klar
        d["neste"] = T("Neste kort – ", "Next card – ") + navn(neste) + T(" leser", " reads")
        return d
    }
}

@MainActor
@Observable
final class EnModell {
    var d: EnData? = nil
    let blokker = KortModell()
    private let kobling = LekKobling("en")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappene
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Nedtellingen og bomba – telefonen holder dem selv når skjermen leser rommet
    @ObservationIgnored private var lokal = EnLokal()
    @ObservationIgnored private var tellTask: Task<Void, Never>? = nil
    @ObservationIgnored private var bombeTask: Task<Void, Never>? = nil
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    init() { kobling.endret = { [weak self] in self?.bygg() } }

    func sett(_ dict: [String: Any]) {
        sist = dict
        kobling.ta(dict) { _ in [] }   // sofa-lekene har ingen figurer
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() {
        kobling.slipp(); tellTask?.cancel(); tellTask = nil; bombeTask?.cancel(); bombeTask = nil
        d = nil; sist = [:]; lokal = EnLokal()
    }

    /// Rommet når det er hentet og viser en lek på én telefon – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("en") {
            // Nytt kort: nedtellingen og bomba begynner på nytt (den som holder bomba, fortsetter rundt)
            let nk = EnData.nokkel(t)
            if lokal.tellK != nk { tellTask?.cancel(); tellTask = nil; lokal.tellK = nk; lokal.tellFase = "klar"; lokal.tellTall = 3 }
            if lokal.bombeK != nk { bombeTask?.cancel(); bombeTask = nil; lokal.bombeK = nk; lokal.bombeFase = "klar"; lokal.start = 0; lokal.lengde = 0 }
            dict = EnData.fraRom(t, sist: sist, lokal: lokal)
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = EnData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": dict["naa"] ?? 0])
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { d = ny }
    }

    /// Appen spiller lyden selv (Lyd.swift)
    private func lyd(_ n: String, _ tall: Int? = nil) { Lyd.spill(n, tall: tall) }

    /// 3 – 2 – 1 – rop: telefonen teller selv
    private func tellNed() {
        tellTask?.cancel()
        lokal.tellFase = "teller"; lokal.tellTall = 3
        lyd("tell", 3); bygg()
        let k = lokal.tellK
        tellTask = Task { @MainActor [weak self] in
            for tall in [2, 1, 0] {
                try? await Task.sleep(nanoseconds: 800_000_000)
                guard let self, !Task.isCancelled, self.lokal.tellK == k else { return }
                if tall > 0 { self.lokal.tellTall = tall; self.lyd("tell", tall) }
                else { self.lokal.tellFase = "sagt"; self.lyd("naa"); Haptikk.trykk(.heavy) }
                self.bygg()
            }
        }
    }

    /// Bomba: smeller etter 20–50 sekunder, lunta tikker raskere mot slutten
    private func startBombe() {
        bombeTask?.cancel()
        lokal.bombeFase = "gaar"; lokal.holder = 0
        lokal.start = Date().timeIntervalSince1970 * 1000; lokal.lengde = 20000 + Double.random(in: 0...30000)
        bygg()
        let k = lokal.bombeK
        bombeTask = Task { @MainActor [weak self] in
            var sistTikk: Double = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 80_000_000)
                guard let self, !Task.isCancelled, self.lokal.bombeK == k, self.lokal.bombeFase == "gaar" else { return }
                let naa = Date().timeIntervalSince1970 * 1000
                let a = (naa - self.lokal.start) / self.lokal.lengde
                if a >= 1 {
                    self.lokal.bombeFase = "bom"; self.lyd("bom"); Haptikk.melding(.error); self.bygg()
                    return
                }
                let takt: Double = a < 0.5 ? 1000 : a < 0.8 ? 600 : 320
                if naa - sistTikk >= takt - 20 { sistTikk = naa; self.lyd("lunte") }
            }
        }
    }

    /// Nedtellingen, bomba og «neste kort» styres her når skjermen leser rommet. Stua, Mer og sluttknappene eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk(g == "en-tell" || g == "en-bombe-start" ? .medium : .light)
        guard kobling.direkte, kobling.tilstand("en") != nil else { kobling.trykkNett(g, attrs); return }
        if g == "en-tell" { tellNed() }
        else if g == "en-bombe-start" { startBombe() }
        else if g == "en-bombe-send" { lokal.holder += 1; bygg() }
        else if g == "en-bom-neste" {
            bombeTask?.cancel(); bombeTask = nil; lokal.bombeFase = "klar"
            var handling: [String: Any] = ["handling": "en-neste"]
            if let paa = attrs["paa"], !paa.isEmpty { handling["har"] = [paa]; handling["n"] = 2 }
            let h = handling
            Task { _ = await kobling.gjor(h, ellers: g, attrs) }
        } else if g == "en-qz-kat" || g == "en-qz-fasit" {
            // Kategorikongen: kategorikortet snus, eller fasiten vises (felles øyeblikk – telefonen ligger midt på bordet)
            tellTask?.cancel(); tellTask = nil
            lyd(g == "en-qz-kat" ? "kortsnu" : "qzfasit")
            var handling: [String: Any] = ["handling": g]
            if g == "en-qz-kat" { handling["kat"] = attrs["kat"] ?? "" }
            let h = handling
            Task { _ = await kobling.gjor(h, ellers: g, attrs) }
        } else if g == "en-neste" {
            tellTask?.cancel(); tellTask = nil
            let handling: [String: Any] = ["handling": "en-neste"]
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else {
            kobling.trykkNett(g, attrs)
        }
    }
}

struct SofaSkjerm: View {
    var m: EnModell
    @Environment(\.accessibilityReduceMotion) private var roligere
    @State private var puls = false
    private let rust = Color(red: 0.722, green: 0.22, blue: 0.039)
    private let kortRod = Color(red: 0.85, green: 0.16, blue: 0.16)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 12) {
                            if d.ferdig { ferdig(d) }
                            else if let b = d.bombe, let kat = d.kat { kategorier(d, kat, b) }
                            else if let r = d.rof, let kopp = d.kopp { ring(d, r, kopp) }
                            else if let q = d.qz { quiz(d, q) }
                            else { leser(d) }
                        }
                        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: EnData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.gul, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }
    private func storKnapp(_ t: String, farge: Color? = nil, svak: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(19, vekt: 900)).foregroundColor(morkBlekk).multilineTextAlignment(.center).padding(.horizontal, 10)
                .frame(maxWidth: .infinity).frame(minHeight: 64)
                .background(RoundedRectangle(cornerRadius: 14).fill(farge ?? gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
                .opacity(svak ? 0.55 : 1)
        }.buttonStyle(TastTrykk())
    }

    // MARK: Lese-lekene – kortet, 3–2–1, «Si det!» og neste kort
    private func leser(_ d: EnData) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if let e = d.ee {
                    HStack(spacing: 10) {
                        side(e.enten, e.a, mint)
                        side(e.eller, e.b, rosa)
                    }
                } else if let l = d.lest {
                    VStack(alignment: .leading, spacing: 6) {
                        if !l.k.isEmpty { Text(l.k.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6) }
                        Text(l.t).font(.archivo(l.t.count > 90 ? 22 : 28, vekt: 900)).fixedSize(horizontal: false, vertical: true).lineSpacing(1)
                    }
                    .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 18).stroke(blekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 18).fill(blekk).offset(x: 5, y: 5))
                }
            }
            .id("kort-\(d.runde)-\(d.pos)")
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
            tellBlokk(d)
            storKnapp(d.neste, svak: !d.klar) { m.trykk("en-neste") }
        }
    }
    /// 3 – 2 – 1 og ropet (lese-lekene og Kategorikongen)
    private func tellBlokk(_ d: EnData) -> some View {
            ZStack {
                if let t = d.tell {
                    if t.fase == "klar" {
                        storKnapp(t.knapp, farge: kortFarge) { m.trykk("en-tell") }
                    } else if t.fase == "teller" {
                        Text("\(t.tall)").font(.archivo(120, vekt: 900)).foregroundColor(rust).frame(maxWidth: .infinity).frame(height: 150)
                            .id("tall-\(t.tall)")
                            .transition(.scale(scale: 1.6).combined(with: .opacity))
                    } else {
                        VStack(spacing: 6) {
                            Text(t.si.uppercased()).font(.archivo(56, vekt: 900)).foregroundColor(morkBlekk).lineLimit(1).minimumScaleFactor(0.5)
                            Text(t.regel).font(.archivo(14, vekt: 700)).foregroundColor(morkBlekk).opacity(0.85).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16).frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 16).fill(gul)).overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                    }
                } else {
                    Text(d.regel).font(.archivo(15, vekt: 600)).opacity(0.75).frame(maxWidth: .infinity).multilineTextAlignment(.center)
                }
            }
            .animation(roligere ? nil : .spring(response: 0.35, dampingFraction: 0.7), value: d.tell?.fase)
            .animation(roligere ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: d.tell?.tall)
    }

    // MARK: Kategorikongen – velg kategori, les høyt, 3–2–1, fasit
    private func quiz(_ d: EnData, _ q: EnQz) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if q.fase == "trekk" {
                Text(q.trekk).font(.archivo(15, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(Array(q.hand.enumerated()), id: \.element.id) { i, k in
                        Button(action: { m.trykk("en-qz-kat", ["kat": k.id]) }) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(k.navn).font(.archivo(18, vekt: 900)).foregroundColor(morkBlekk).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if k.droy { Text("Drøy · feil = 2").font(.archivo(11, vekt: 900)).foregroundColor(morkBlekk).opacity(0.75) }
                            }
                            .padding(12).frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(k.droy ? rosa : [Tema.blaa, mint, gul, kortFarge][i % 4]))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                            .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
                        }
                        .buttonStyle(TastTrykk())
                        .accessibilityLabel(k.navn + (k.droy ? ", drøy" : ""))
                    }
                }
                storKnapp(q.tilfeldig, farge: kortFarge) { m.trykk("en-qz-kat") }
            } else {
                if !q.katNavn.isEmpty {
                    Text(q.katNavn + (q.katDroy ? " · drøy" : "")).font(.archivo(13, vekt: 900)).foregroundColor(morkBlekk)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(q.katDroy ? rosa : mint)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2.5))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(q.les.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
                    Text(q.q).font(.archivo(q.q.count > 90 ? 21 : 26, vekt: 900)).fixedSize(horizontal: false, vertical: true).lineSpacing(1)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 18).stroke(blekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 18).fill(blekk).offset(x: 5, y: 5))
                .id("qz-\(d.runde)-\(d.pos)")
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                if !q.alt.isEmpty {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(Array(q.alt.enumerated()), id: \.offset) { i, a in
                            HStack(spacing: 8) {
                                Text("\(i + 1)").font(.archivo(13, vekt: 900)).foregroundColor(lys).frame(width: 26, height: 26).background(Circle().fill(morkBlekk))
                                Text(a).font(.archivo(15, vekt: 800)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(10).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12).fill(q.nr == i + 1 ? mint : Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 2.5))
                        }
                    }
                }
                if q.fase == "fasit" {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(q.fasitEtikett.uppercased()).font(.archivo(11, vekt: 900)).foregroundColor(morkBlekk).opacity(0.7)
                        Text(q.fasit).font(.archivo(30, vekt: 900)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
                        if !q.info.isEmpty { Text(q.info).font(.archivo(14, vekt: 600)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true) }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(mint)).overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 4, y: 4))
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                    Text(q.drikk).font(.archivo(16, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                    storKnapp(d.neste) { m.trykk("en-neste") }
                } else {
                    tellBlokk(d)
                    storKnapp(q.visFasit, svak: d.tell?.fase != "sagt") { m.trykk("en-qz-fasit") }
                }
            }
        }
        .animation(roligere ? nil : .spring(response: 0.4, dampingFraction: 0.8), value: q.fase)
    }
    private func side(_ etikett: String, _ tekst: String, _ farge: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(etikett.uppercased()).font(.archivo(11, vekt: 900)).foregroundColor(morkBlekk).opacity(0.7)
            Text(tekst).font(.archivo(18, vekt: 900)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14).frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16).fill(farge)).overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 4, y: 4))
    }

    // MARK: Kategorier – telefonen er bomba
    private func kategorier(_ d: EnData, _ kat: EnKat, _ b: EnBombe) -> some View {
        let gaar = b.fase == "gaar", bom = b.fase == "bom"
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(kat.etikett.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
                Text(kat.tekst).font(.archivo(26, vekt: 900)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 16).fill(blekk).offset(x: 4, y: 4))
            VStack(spacing: 10) {
                if bom {
                    Text(b.tittel).font(.archivo(72, vekt: 900)).foregroundColor(lys).lineLimit(1).minimumScaleFactor(0.5)
                        .transition(.scale(scale: 2).combined(with: .opacity))
                    Text(b.tekst).font(.archivo(20, vekt: 900)).foregroundColor(gul)
                } else {
                    TimelineView(.periodic(from: .now, by: 0.08)) { tid in
                        let a = gaar && b.lengde > 0 ? min(1, (tid.date.timeIntervalSince1970 * 1000 - b.start) / b.lengde) : 0
                        let takt: Double = a < 0.5 ? 1.0 : a < 0.8 ? 0.6 : 0.32
                        let fase = gaar ? (tid.date.timeIntervalSince1970.truncatingRemainder(dividingBy: takt)) / takt : 0
                        Bombe(gnist: gaar, lunte: 1 - a, glod: fase < 0.3 ? 1 - fase / 0.3 : 0)
                            .frame(width: 190, height: 190)
                            .scaleEffect(gaar ? 1 + 0.05 * (1 - fase) : 1)
                    }
                    Text(b.tittel).font(.archivo(22, vekt: 900)).foregroundColor(gaar ? lys : morkBlekk)
                    Text(b.tekst).font(.archivo(14, vekt: 600)).foregroundColor(gaar ? lys : morkBlekk).opacity(0.85).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(18).frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 18).fill(bom ? oransje : gaar ? morkBlekk : gul)).overlay(RoundedRectangle(cornerRadius: 18).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 18).fill(morkBlekk).offset(x: 5, y: 5))
            .animation(roligere ? nil : .spring(response: 0.4, dampingFraction: 0.7), value: b.fase)
            storKnapp(b.knapp, farge: bom ? kortFarge : gaar ? mint : gul) { m.trykk(b.g, b.g == "en-bom-neste" ? ["paa": b.paa] : [:]) }
        }
    }

    // MARK: Ring of Fire – kongekoppen og kortet du trekker selv
    private func ring(_ d: EnData, _ r: EnRof, _ kopp: EnKopp) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Text(kopp.etikett).font(.archivo(13, vekt: 800)).opacity(0.7)
                HStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { i in Circle().fill(i < kopp.konger ? oransje : Color.clear).overlay(Circle().stroke(blekk, lineWidth: 2)).frame(width: 14, height: 14) }
                }
                Spacer()
            }.accessibilityElement(children: .ignore).accessibilityLabel(kopp.tekst)
            Button(action: { m.trykk("en-neste") }) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(r.v).font(.archivo(40, vekt: 900)); Text(r.s).font(.system(size: 30))
                        Spacer()
                    }.foregroundColor(r.rod ? kortRod : morkBlekk)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(r.regel).font(.archivo(28, vekt: 900)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
                        Text(r.tekst).font(.archivo(16, vekt: 600)).foregroundColor(morkBlekk).opacity(0.85).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 20)
                    Text(r.em).font(.archivo(13, vekt: 700)).foregroundColor(morkBlekk).opacity(0.7).fixedSize(horizontal: false, vertical: true)
                }
                .padding(20).frame(maxWidth: .infinity, minHeight: 360, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 20).stroke(morkBlekk, lineWidth: 3.5))
                .background(RoundedRectangle(cornerRadius: 20).fill(morkBlekk).offset(x: 5, y: 5))
            }
            .buttonStyle(TastTrykk())
            .id("rof-\(d.runde)-\(d.pos)")
            .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .opacity))
        }
    }

    private func ferdig(_ d: EnData) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if !d.regel.isEmpty { Text(d.regel).font(.archivo(17, vekt: 800)).fixedSize(horizontal: false, vertical: true) }
            BlokkListe(m: m.blokker).padding(.top, 6)
        }
    }
}

/// Bomba med lunte og gnist, som nettsidens `.en-bombe`
struct Bombe: View {
    let gnist: Bool, lunte: Double, glod: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                // Lunta: forkortes etter hvor langt bomba er kommet
                Path { p in
                    p.move(to: CGPoint(x: w * 0.61, y: h * 0.25))
                    p.addCurve(to: CGPoint(x: w * 0.84, y: h * 0.11), control1: CGPoint(x: w * 0.67, y: h * 0.14), control2: CGPoint(x: w * 0.76, y: h * 0.1))
                }
                .trimmedPath(from: 0, to: CGFloat(max(0.05, lunte)))
                .stroke(morkBlekk, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                RoundedRectangle(cornerRadius: 6).fill(morkBlekk).frame(width: w * 0.16, height: h * 0.12).rotationEffect(.degrees(30)).position(x: w * 0.58, y: h * 0.27)
                Circle().fill(Color(red: 0.16, green: 0.15, blue: 0.17)).frame(width: w * 0.67, height: w * 0.67).position(x: w * 0.46, y: h * 0.59)
                Circle().stroke(morkBlekk, lineWidth: 4).frame(width: w * 0.67, height: w * 0.67).position(x: w * 0.46, y: h * 0.59)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.28, y: h * 0.47))
                    p.addQuadCurve(to: CGPoint(x: w * 0.48, y: h * 0.33), control: CGPoint(x: w * 0.33, y: h * 0.34))
                }.stroke(lys.opacity(0.7), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                if gnist {
                    ZStack {
                        Circle().fill(gul).frame(width: 20 + 10 * glod, height: 20 + 10 * glod)
                        Circle().fill(oransje).frame(width: 10 + 6 * glod, height: 10 + 6 * glod)
                        ForEach(0..<4, id: \.self) { i in
                            Capsule().fill(gul).frame(width: 3, height: 10 + 8 * glod).offset(y: -(16 + 8 * glod)).rotationEffect(.degrees(Double(i) * 90 + 45 * glod))
                        }
                    }
                    .position(x: w * (0.61 + 0.23 * max(0.05, lunte)), y: h * (0.25 - 0.14 * max(0.05, lunte)))
                }
            }
        }
    }
}
