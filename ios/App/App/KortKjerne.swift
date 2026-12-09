import SwiftUI
import UIKit
import WebKit

/// Kjernen for kortlekene. Én felles skjerm (KortSkjerm/BlokkListe) tegner alle lekene av de samme blokkene;
/// hver lek er bare domenet sitt: rommet → blokker (`blokker`) og knapp → handling (`handling`). Ingen lek har egen
/// skjerm eller modell. En ny lek = én liten `KortLek` i KortLeker.swift, lagt til i `KortLeker.alle`.

/// Det en lek trenger for å lese rommet: tilstanden, språket, navnene og figurene
struct LekKontekst {
    let t: RomTilstand
    /// Rommets spill (serverens visning)
    let s: JSONVerdi
    /// Figurene fra nettsiden: id → {n, oi, flat}
    let hoder: [String: [String: String]]
    /// Det skjermen selv husker for dette kortet (f.eks. «velger hvem som byttet side») – nullstilles på neste kort
    var merker: Set<String> = []

    var en: Bool { t.lang == "en" }
    var meg: String { t.meg ?? "" }
    var vert: Bool { t.jegErVert }
    var pos: Int { Int(s["pos"]?.tall ?? 0) }
    var antall: Int { Int(s["antall"]?.tall ?? 0) }
    func T(_ no: String, _ eng: String) -> String { en ? eng : no }
    func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
    /// «Du» for deg selv, ellers navnet
    func duNavn(_ id: String?) -> String { id == meg ? T("Du", "You") : navn(id) }
    func png(_ id: String, _ uttrykk: String = "") -> String { figurPng(hoder, id, uttrykk: uttrykk) }
    func ider(_ v: JSONVerdi?) -> [String] {
        var ut: [String] = []
        for x in v?.liste ?? [] { if let id = x.tekst { ut.append(id) } }
        return ut
    }
    /// Fargen til en spiller (nrFarge i rom.js) og initialene i de små rundingene
    func farge(_ id: String) -> String {
        let farger: [String] = ["#FF9CC2", "#63E2A8", "#FFD23F", "#7CC6FE", "#FF5B1F", "#C9B3FF", "#FFB38A", "#B8E986"]
        let i = t.spillere.firstIndex { $0.id == id } ?? 0
        return farger[i % farger.count]
    }
    func initialer(_ id: String) -> String { id == meg ? T("Du", "You") : String(navn(id).prefix(2)) }
    /// «slurk»/«slurker» – eller straffepoeng i alkoholfri kveld
    func slurkOrd(_ n: Int) -> String {
        if t.raa["alkoholfri"]?.bool == true { return T("straffepoeng", n == 1 ? "penalty point" : "penalty points") }
        return n == 1 ? T("slurk", "sip") : T("slurker", "sips")
    }
}

/// Byggeklossene BlokkListe tegner. Samme felt som nettsidens skjermBlokker lager, så begge kildene ser like ut.
enum Blokk {
    static func topp(_ tekst: String, _ chip: String, gul: Bool = false, frist: Double = 0) -> [String: Any] {
        ["type": "topp", "tekst": tekst, "chip": chip, "gul": gul, "frist": NSNumber(value: frist)]
    }
    static func kort(_ tekst: String, pre: String = "", tag: String = "", under: String = "", stil: String = "", liten: Bool = false) -> [String: Any] {
        ["type": "kort", "tekst": tekst, "pre": pre, "tag": tag, "under": under, "stil": stil, "liten": liten]
    }
    static func knapp(_ g: String, _ tekst: String, under: String = "", attrs: [String: String] = [:], stil: String = "vanlig", paa: Bool = false, av: Bool = false) -> [String: Any] {
        ["type": "knapp", "g": g, "tekst": tekst, "under": under, "attrs": attrs, "stil": stil, "paa": paa, "av": av]
    }
    static func rad(_ knapper: [[String: Any]]) -> [String: Any] { ["type": "rad", "knapper": knapper] }
    /// stil: «vent» (dempet), «dom», «merk», «etikett», «stor»
    static func tekst(_ tekst: String, _ stil: String = "vent") -> [String: Any] { ["type": "tekst", "tekst": tekst, "stil": stil] }
    static func dom(_ tittel: String, stil: String = "enige", over: String = "", under: String = "") -> [String: Any] {
        ["type": "dom", "tittel": tittel, "stil": stil, "over": over, "under": under]
    }

    /// Benken med alle i rommet. `oppe`: hvem som har rukket opp hånda (nil = alle). `oi` får det overraskede fjeset,
    /// og med `flat` ser de andre uimponert ut. `tall`: merkelappen over hodet.
    /// `oier`: flere overraskede på én gang. `bombe`: {id, bom, start, smell} – bomba over hodet til den som har den.
    static func benk(_ k: LekKontekst, status: String = "", oppe: Set<String>? = nil, oi: String? = nil, flat: Bool = false, tall: [String: String] = [:], stol: String? = nil,
                     oier: [String] = [], bombe: [String: Any]? = nil) -> [String: Any] {
        var alleOi: Set<String> = Set(oier)
        if let oi { alleOi.insert(oi) }
        var folk: [[String: Any]] = []
        for p in k.t.spillere {
            let erOi: Bool = alleOi.contains(p.id)
            let uttrykk: String = erOi ? "oi" : (flat && !alleOi.isEmpty ? "flat" : "")
            let erOppe: Bool = oppe == nil || oppe?.contains(p.id) == true || p.id == stol
            var f: [String: Any] = [:]
            f["id"] = p.id; f["navn"] = k.duNavn(p.id); f["oppe"] = erOppe; f["stol"] = p.id == stol; f["oi"] = erOi
            f["tall"] = tall[p.id] ?? ""; f["png"] = k.png(p.id, uttrykk)
            folk.append(f)
        }
        var b: [String: Any] = ["type": "benk", "status": status, "folk": folk]
        if let bombe { b["bombe"] = bombe }
        return b
    }
    /// Én linje per person: navn, hva hen gjorde, og utfallet (grønt når `rett`)
    static func liste(_ rader: [(navn: String, mellom: String, tekst: String, rett: Bool)]) -> [String: Any] {
        var ut: [[String: Any]] = []
        for r in rader { ut.append(["navn": r.navn, "mellom": r.mellom, "tekst": r.tekst, "rett": r.rett]) }
        return ["type": "liste", "rader": ut]
    }

    /// To sider mot hverandre, med hvem som står på hver (Enten eller)
    static func sider(_ k: LekKontekst, a: (tekst: String, valg: String, folk: [String]), b: (tekst: String, valg: String, folk: [String])) -> [String: Any] {
        func side(_ x: (tekst: String, valg: String, folk: [String])) -> [String: Any] {
            var folk: [[String: Any]] = []
            for id in x.folk { folk.append(["init": k.initialer(id), "farge": k.farge(id), "meg": id == k.meg]) }
            return ["tekst": x.tekst, "valg": x.valg, "folk": folk]
        }
        return ["type": "sider", "a": side(a), "b": side(b)]
    }
    /// Søkelyset på én person (den ensomme ulven, den som står alene)
    static func ulv(etikett: String, navn: String, be: String, tekst: String, png: String = "", knapp: [String: Any]? = nil) -> [String: Any] {
        var b: [String: Any] = ["type": "ulv", "etikett": etikett, "navn": navn, "be": be, "tekst": tekst, "png": png]
        if let knapp { b["knapp"] = knapp }
        return b
    }

    /// «Neste kort» for den som kan gå videre – ellers hvem vi venter på (videreKnapp i rom.js)
    static func videre(_ k: LekKontekst, _ tekst: String) -> [String: Any] {
        let kan = k.ider(k.s["videre"])
        if k.s["videre"]?.liste == nil || kan.contains(k.meg) { return knapp("neste", tekst, attrs: ["pos": "\(k.pos)"], stil: "stor") }
        var navnene: [String] = []
        for id in kan where !navnene.contains(k.navn(id)) { navnene.append(k.navn(id)) }
        return Blokk.tekst(navnene.joined(separator: k.T(" eller ", " or ")) + k.T(" går videre.", " moves on."))
    }

    /// Vertens bryter mellom «alle svarer på telefonen» og «bare trekk kort» (aldriBryter i rom.js)
    static func bryter(_ k: LekKontekst) -> [String: Any]? {
        guard k.vert, k.s["kanSvar"]?.bool == true, k.s["ferdig"]?.bool != true else { return nil }
        let paa: Bool = k.s["svarPaa"]?.bool ?? false
        let tekst: String = paa ? k.T("Bare trekk kort, uten svar", "Just draw cards, no answers") : k.T("La alle svare på telefonen", "Let everyone answer on their phone")
        return knapp("aldri-modus", tekst, attrs: ["paa": paa ? "0" : "1"], stil: "link")
    }
}

/// En kortlek: bare domenet. `blokker` gir skjermen når rommet viser denne leken (ellers nil),
/// `handling` oversetter et knappetrykk til det rommet skal få (nil = nettsiden tar trykket).
/// To nøkler i svaret er til skjermen, ikke rommet: «_lyd» (nettsidens lyd for et eget, åpent trykk) og
/// «_merk» (noe skjermen skal huske for dette kortet – da sendes ingenting). «_glem» fjerner merkene som begynner slik.
protocol KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]?
    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]?
}

enum KortLeker {
    /// Lekene som leser rommet selv. Resten av kortlekene tegnes fortsatt av blokkene nettsiden sender.
    static let alle: [KortLek.Type] = [JegHarAldri.self, EntenEller.self, RyggMotRygg.self, NodtEllerSannhet.self, Kategorier.self, Latbekjennelsen.self, RingOfFire.self, VanligKort.self, UkjentAvsender.self, Skrona.self, Saueflokken.self, Muldvarpen.self, Lognhalsen.self, MestSannsynlig.self]
    /// Romtypene fellesskjermen tegner (`type` i rom.ts)
    static let typer: [String] = ["kort", "hvemskrev", "bloff", "samme", "spion", "forraeder", "mest"]

    static func finn(_ k: LekKontekst) -> (lek: KortLek.Type, blokker: [[String: Any]])? {
        // Slutten på bunken (oppsummering og «Hva nå?») bygger nettsiden
        if k.s["ferdig"]?.bool == true { return nil }
        for lek in alle { if let b = lek.blokker(k) { return (lek, b) } }
        return nil
    }

    /// Trykkene alle kortlekene deler
    static func felles(_ g: String, _ attrs: [String: String]) -> [String: Any]? {
        switch g {
        case "neste":
            guard let pos = Int(attrs["pos"] ?? "") else { return nil }
            return ["handling": "neste", "pos": pos]
        case "avslor": return ["handling": "avslor"]
        case "aldri-modus": return ["handling": "aldri-modus", "paa": attrs["paa"] == "1"]
        default: return nil
        }
    }
}

/// Kobler fellesskjermen til rommet: leser rommet, lar leken bygge blokkene, og sender trykkene rett dit.
/// Finnes det ingen lek for det rommet viser, vises blokkene nettsiden sendte – som før.
@MainActor
final class KortRom {
    /// Fellesskjermens modell (den samme som KortSkjerm tegner)
    let kort = KortModell()
    private let kobling = LekKobling("kort")
    /// Det nettsiden sendte sist – reserven, og kilden til lekene uten egen KortLek
    private var sist: [String: Any] = [:]
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    private var klokkeVersjon = -1
    /// Det skjermen husker for kortet som vises nå (LekKontekst.merker)
    private var merker: Set<String> = []
    private var merkerPos = ""
    weak var nett: WKWebView? { didSet { kort.nett = nett; kobling.nett = nett } }

    init() {
        kobling.endret = { [weak self] in self?.bygg(fraNett: false) }
        kort.rom = { [weak self] g, attrs in
            let rom = self
            Task { @MainActor in rom?.trykk(g, attrs) }
        }
    }

    func sett(_ dict: [String: Any]) {
        sist = dict
        kobling.ta(dict) { _ in [] }   // figurene kommer i «hoder»
        bygg(fraNett: true)
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); sist = [:]; klokkeVersjon = -1; merker = []; merkerPos = "" }

    private func kontekst() -> LekKontekst? {
        var funnet: RomTilstand? = nil
        for type in KortLeker.typer where funnet == nil { funnet = kobling.tilstand(type) }
        guard let t = funnet, let s = t.spill else { return nil }
        // Nytt kort, ny runde eller sammenslåtte svar: det skjermen husket, gjelder ikke lenger
        let pos: String = "\(Int(s["pos"]?.tall ?? 0)):\(Int(s["runde"]?.tall ?? 0)):\(Int(s["nr"]?.tall ?? 0)):\(Int(s["slaatt"]?.tall ?? 0)):" + (s["fase"]?.tekst ?? "")
        if pos != merkerPos { merkerPos = pos; merker = [] }
        return LekKontekst(t: t, s: s, hoder: kobling.hoder, merker: merker)
    }

    private func bygg(fraNett: Bool) {
        guard !sist.isEmpty else { return }
        var d = sist
        // Klokka stilles bare med fersk tid: nettsidens idet den sender, rommets idet et nytt svar kommer
        if !fraNett { d["naa"] = nil }
        if let k = kontekst(), let funn = KortLeker.finn(k) {
            d["blokker"] = funn.blokker
            if k.t.versjon != klokkeVersjon {
                klokkeVersjon = k.t.versjon
                if !fraNett, k.t.naa > 0 { d["naa"] = NSNumber(value: k.t.naa) }
            }
        } else if !fraNett {
            return   // ingenting nytt å vise: nettsidens blokker står
        }
        kort.sett(d)
    }

    private func trykk(_ g: String, _ attrs: [String: String]) {
        if kobling.direkte, let k = kontekst(), let funn = KortLeker.finn(k),
           var h = KortLeker.felles(g, attrs) ?? funn.lek.handling(g, attrs, k) {
            if let glem = h["_glem"] as? String {
                merker = merker.filter { !$0.hasPrefix(glem) }
                if let merk = h["_merk"] as? String { merker.insert(merk) }
                bygg(fraNett: false); return
            }
            if let merk = h["_merk"] as? String { merker.insert(merk); bygg(fraNett: false); return }
            if let lyd = h["_lyd"] as? String { kobling.lyd(lyd); h["_lyd"] = nil }
            let handling = h
            Task { _ = await kobling.gjor(handling, ellers: g, attrs) }
        } else {
            kobling.trykkNett(g, attrs)
        }
    }
}
