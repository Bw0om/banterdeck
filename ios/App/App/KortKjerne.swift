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
    /// Lekelista rommet sendte (navn, moduser, kortregler) – til kveldsplanen og Kortregler
    var leker: JSONVerdi? = nil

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

    /// Skriveknappen: åpner iPhonens dialog, og svaret går rett til rommet som `g` med teksten i `felt`.
    /// `liten`: bare en lenke (teksten i `lenke`, ellers knappeteksten). `fast`: faste felt som følger med. `ekstra`: flere felt i samme dialog ([{felt, plass, maks}]).
    static func skriv(_ g: String, felt: String = "tekst", tekst: String, knapp: String, plass: String = "", maks: Int = 120, verdi: String = "", liten: Bool = false,
                      lenke: String = "", fast: [String: String] = [:], ekstra: [[String: Any]] = []) -> [String: Any] {
        ["type": "skjema", "id": "", "g": g, "felt": felt, "tekst": tekst, "knapp": knapp, "plass": plass, "maks": maks, "verdi": verdi, "liten": liten, "lenke": lenke, "fast": fast, "ekstra": ekstra]
    }

    /// Neste lek i kveldsplanen: den første som ikke er spilt ennå (nestePlan i rom.js)
    static func nestePlan(_ k: LekKontekst) -> (id: String, navn: String, modus: String, pluss: Bool)? {
        let plan: [String] = k.ider(k.t.raa["plan"])
        guard !plan.isEmpty else { return nil }
        var leker: [(id: String, navn: String, modus: String, pluss: Bool)] = []
        for id in plan where id != "bors" {
            for l in k.leker?.liste ?? [] where l["id"]?.tekst == id {
                var modus: String = "*"
                if l["type"]?.tekst == "nyhetsrunden", let forste = l["moduser"]?.liste?.first?["v"]?.tekst { modus = forste }
                leker.append((id, l["navn"]?.tekst ?? "", modus, l["pluss"]?.bool == true))
            }
        }
        var spilt: [String] = []
        for x in k.t.raa["historikk"]?.liste ?? [] { if let n = x.tekst { spilt.append(n) } }
        let naa: String = k.s["navn"]?.tekst ?? ""
        for l in leker where !spilt.contains(l.navn) && l.navn != naa { return l }
        // Alt er spilt: start runden på nytt, men ikke samme lek som nå
        for l in leker where l.navn != naa { return l }
        return nil
    }

    /// Rekkefølgen leker foreslås i (lekvelgerens anbefalte kort og «Hva nå?»): den første som passer antallet og ikke er spilt i kveld
    static let forslagRekke: [String] = ["nyhetsrunden", "quiz", "gjettaret", "skal", "powerhour", "tjueen", "overunder", "ring-of-fire", "dealer", "veddelopet", "gris", "forraeder"]

    /// Lekene verten kan starte rett fra «Hva nå?»: passer antallet, er ikke spilt i kveld, og krever ikke Pluss rommet ikke har
    static func forslag(_ k: LekKontekst, antall: Int) -> [(id: String, navn: String, modus: String)] {
        var spilt: [String] = []
        for x in k.t.raa["historikk"]?.liste ?? [] { if let n = x.tekst { spilt.append(n) } }
        let naa: String = k.s["navn"]?.tekst ?? ""
        let harPluss: Bool = k.t.raa["pluss"]?.objekt != nil
        let n: Int = k.t.spillere.count
        var ut: [(id: String, navn: String, modus: String)] = []
        for id in forslagRekke {
            for l in k.leker?.liste ?? [] where l["id"]?.tekst == id {
                let navn: String = l["navn"]?.tekst ?? ""
                if navn.isEmpty || navn == naa || spilt.contains(navn) || l["skjult"]?.bool == true { continue }
                if l["pluss"]?.bool == true && !harPluss { continue }
                if LekeData.romMin(id) > n { continue }
                let modus: String = l["moduser"]?.liste?.first?["v"]?.tekst ?? "*"
                ut.append((id, navn, modus))
            }
            if ut.count >= antall { break }
        }
        return ut
    }

    /// «Hva nå?» når leken er over (lekSlutt i rom.js): verten velger spill igjen, neste i planen, en annen lek eller å avslutte kvelden.
    /// `igjen`: (trykk, tittel, undertekst) for «Spill igjen»/«Nye kort». Uten kveldsplan står to forslag til neste lek her (ett trykk starter).
    /// «Velg en annen lek» går rett til lekene (leken er over, ingenting går tapt); «Avslutt kvelden» må trykkes to ganger.
    static func slutt(_ k: LekKontekst, igjen: (g: String, tittel: String, under: String)?) -> [[String: Any]] {
        let T = k.T
        guard k.vert else { return [tekst(k.navn(k.t.vert) + T(" velger hva dere gjør nå …", " is choosing what to do next …"))] }
        var ut: [[String: Any]] = [tekst(T("Hva nå?", "What now?"), "etikett")]
        let neste = nestePlan(k)
        if let neste { ut.append(knapp("plan-start", T("Neste i planen", "Next in the plan"), under: neste.navn, stil: "stor")) }
        if let igjen { ut.append(knapp(igjen.g, igjen.tittel, under: igjen.under, stil: neste == nil ? "stor" : "kort")) }
        let gjeng: Bool = k.t.raa["gjeng"]?.objekt != nil
        let sikkerKveld: Bool = k.merker.contains("sikker:avslutt-kvelden")
        if neste == nil {
            for f in forslag(k, antall: 2) {
                ut.append(knapp("forslag-start", f.navn, under: T("Start med én gang", "Starts right away"), attrs: ["lek": f.id, "modus": f.modus], stil: "kort"))
            }
        }
        let lekUnder: String = neste != nil ? T("Utenom planen", "Outside the plan") : T("Se alle lekene", "See all the games")
        ut.append(knapp("avslutt", T("Velg en annen lek", "Pick another game"), under: lekUnder, stil: "kort"))
        var kveldTekst: String = gjeng ? T("Avslutt gjengkvelden", "End the crew night") : T("Avslutt kvelden", "End the night")
        if sikkerKveld { kveldTekst = T("Trykk igjen – avslutt kvelden", "Tap again – end the night") }
        let kveldUnder: String = gjeng ? T("Lagres i gjengens sesong", "Saved to the crew’s season") : T("Kåringer og oppsummering", "Awards and recap")
        ut.append(knapp("avslutt-kvelden", kveldTekst, under: kveldUnder, stil: sikkerKveld ? "nei" : "kort"))
        return ut
    }

    /// Søylene i en kåring, med fargen til hver (pk-soyler i rom.js)
    static func soyler(_ k: LekKontekst, _ rader: [(id: String, n: Int)], maks: Int) -> [String: Any] {
        var ut: [[String: Any]] = []
        for x in rader {
            let andel: Double = Double(x.n) / Double(max(1, maks))
            ut.append(["navn": k.duNavn(x.id), "farge": k.farge(x.id), "andel": NSNumber(value: andel), "n": "\(x.n)"])
        }
        return ["type": "stolper", "rader": ut]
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
/// `handling` oversetter et knappetrykk til det rommet skal få (nil = fellestrykkene, og til slutt rommets egne knapper).
/// Noen nøkler i svaret er til skjermen, ikke rommet: «_lyd» (nettsidens lyd for et eget, åpent trykk),
/// «_merk» (noe skjermen skal huske for dette kortet – da sendes ingenting), «_glem» (fjerner merkene som begynner slik)
/// og «_forst» (en handling som sendes rett før denne).
protocol KortLek {
    static func blokker(_ k: LekKontekst) -> [[String: Any]]?
    static func handling(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]?
}

enum KortLeker {
    /// Lekene som leser rommet selv. Resten av kortlekene tegnes fortsatt av blokkene nettsiden sender.
    static let alle: [KortLek.Type] = [KortFerdig.self, JegHarAldri.self, EntenEller.self, RyggMotRygg.self, NodtEllerSannhet.self, Kategorier.self, Latbekjennelsen.self, RingOfFire.self, VanligKort.self, UkjentAvsender.self, Skrona.self, Saueflokken.self, Muldvarpen.self, Lognhalsen.self]
    /// Romtypene fellesskjermen tegner (`type` i rom.ts)
    static let typer: [String] = ["kort", "hvemskrev", "bloff", "samme", "spion", "forraeder"]

    static func finn(_ k: LekKontekst) -> (lek: KortLek.Type, blokker: [[String: Any]])? {
        for lek in alle { if let b = lek.blokker(k) { return (lek, b) } }
        return nil
    }

    /// Trykkene alle kortlekene deler: neste kort, vis svarene, skrivedialogen og vertens valg når leken er over
    static func felles(_ g: String, _ attrs: [String: String], _ k: LekKontekst) -> [String: Any]? {
        switch g {
        case "runde": return k.vert ? ["handling": "runde"] : nil
        case "kort-igjen", "aldri-igjen":
            // Kortene telefonen har sett følger med, så de nye kortene er nye
            let sett: [String] = SetteKort.liste(k.s["lek"]?.tekst ?? "")
            return k.vert ? ["handling": "kort-igjen", "sett": sett] : nil
        case "avslutt":
            // Leken er over: rett tilbake til lekene
            return k.vert ? ["handling": "avslutt"] : nil
        case "forslag-start":
            // Et forslag i «Hva nå?»: serveren avslutter leken som er ferdig og starter den nye
            guard k.vert, let lek = attrs["lek"], !lek.isEmpty else { return nil }
            return ["handling": "start", "lek": lek, "modus": attrs["modus"] ?? "*", "sett": SetteKort.liste(lek)]
        case "avslutt-kvelden":
            guard k.vert else { return nil }
            // Trykk to ganger: det første spør, det andre gjør det
            if !k.merker.contains("sikker:" + g) { return ["_glem": "sikker:", "_merk": "sikker:" + g] }
            return ["handling": g]
        case "plan-start":
            guard k.vert, let neste = Blokk.nestePlan(k) else { return nil }
            // Pluss-lek uten Pluss: rommets Pluss-tilbud ligger på nettsiden
            let harPluss: Bool = k.t.raa["pluss"]?.bool == true || k.t.raa["pluss"]?.objekt != nil
            if neste.pluss && !harPluss { return nil }
            var h: [String: Any] = ["handling": "start", "lek": neste.id, "modus": neste.modus]
            // Vorsbørsen i bakgrunnen første gang, hvis den er med i planen
            let harBors: Bool = k.t.raa["bors"]?.bool == true || k.t.raa["bors"]?.objekt != nil
            if k.ider(k.t.raa["plan"]).contains("bors"), !harBors, k.t.spillere.count >= 3 {
                let bors: [String: Any] = ["handling": "bs-start", "fokus": false]
                h["_forst"] = bors
            }
            return h
        case "skriv":
            // Svaret fra skrivedialogen: «g» er handlingen, «felt:<navn>» feltene og «fast:<navn>» det som alltid følger med
            guard let hd = attrs["g"], !hd.isEmpty else { return nil }
            var h: [String: Any] = ["handling": hd, "_lyd": "pop"]
            for (n, v) in attrs where n.hasPrefix("felt:") { h[String(n.dropFirst(5))] = v }
            for (n, v) in attrs where n.hasPrefix("fast:") { h[String(n.dropFirst(5))] = v }
            return h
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
    /// Klokkene som ber rommet gå videre når tiden er ute
    private let vakt = RomVakt()
    weak var nett: WKWebView? { didSet { kort.nett = nett; kobling.nett = nett } }

    init() {
        kobling.endret = { [weak self] in self?.bygg(fraNett: false) }
        kort.rom = { [weak self] g, attrs in
            let rom = self
            Task { @MainActor in rom?.trykk(g, attrs) }
        }
        kort.skriv = { [weak self] b in
            let rom = self
            Task { @MainActor in rom?.skriv(b) }
        }
    }

    /// Skriving: iPhonens dialog, og svaret går rett til rommet (ingen skjema på nettsiden)
    private func skriv(_ b: [String: Any]) {
        guard let g = b["g"] as? String, !g.isEmpty, let k = kontekst() else { return }
        var felter: [SkriveDialog.Felt] = [SkriveDialog.Felt(navn: b["felt"] as? String ?? "tekst", plass: b["plass"] as? String ?? "", maks: b["maks"] as? Int ?? 120, verdi: b["verdi"] as? String ?? "")]
        for e in b["ekstra"] as? [[String: Any]] ?? [] {
            felter.append(SkriveDialog.Felt(navn: e["felt"] as? String ?? "", plass: e["plass"] as? String ?? "", maks: e["maks"] as? Int ?? 120, verdi: ""))
        }
        let fast: [String: String] = b["fast"] as? [String: String] ?? [:]
        let alle: [SkriveDialog.Felt] = felter
        SkriveDialog.vis(tittel: b["tekst"] as? String ?? "", felter: alle, knapp: b["knapp"] as? String ?? "Send", avbryt: k.T("Avbryt", "Cancel")) { [weak self] svar in
            var attrs: [String: String] = ["g": g]
            for f in alle {
                let v: String = svar[f.navn] ?? ""
                if v.isEmpty { return }   // tomt felt: ingenting sendes
                attrs["felt:" + f.navn] = v
            }
            for (n, v) in fast { attrs["fast:" + n] = v }
            self?.trykk("skriv", attrs)
        }
    }

    private func serverNaa() -> Double { Date().timeIntervalSince1970 * 1000 + kort.avvik }

    /// Fristen i leken (klokka viser 0 halvannet sekund før; serveren godtar «tid ute» fra 0,8 s før) og bomba i Kategorier
    private func stillVakter(_ k: LekKontekst?) {
        let frist: Double = k?.s["frist"]?.tall ?? 0
        vakt.frist(frist, naa: serverNaa())
        let kb: JSONVerdi? = k?.s["kb"]
        let smell: Double = kb?["fase"]?.tekst == "gaar" ? (kb?["smell"]?.tall ?? 0) : 0
        vakt.pass("kb-smell", ved: smell, naa: serverNaa(), slingring: 250...850)
    }

    func sett(_ dict: [String: Any]) {
        sist = dict
        kobling.ta(dict) { _ in [] }   // figurene kommer i «hoder»
        bygg(fraNett: true)
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); sist = [:]; klokkeVersjon = -1; merker = []; merkerPos = ""; stillVakter(nil) }

    private func kontekst() -> LekKontekst? {
        var funnet: RomTilstand? = nil
        for type in KortLeker.typer where funnet == nil { funnet = kobling.tilstand(type) }
        guard let t = funnet, let s = t.spill else { return nil }
        // Nytt kort, ny runde eller sammenslåtte svar: det skjermen husket, gjelder ikke lenger
        let pos: String = "\(Int(s["pos"]?.tall ?? 0)):\(Int(s["runde"]?.tall ?? 0)):\(Int(s["nr"]?.tall ?? 0)):\(Int(s["slaatt"]?.tall ?? 0)):" + (s["fase"]?.tekst ?? "")
        if pos != merkerPos { merkerPos = pos; merker = [] }
        return LekKontekst(t: t, s: s, hoder: kobling.hoder, merker: merker, leker: kobling.rom.leker)
    }

    private func bygg(fraNett: Bool) {
        guard !sist.isEmpty else { return }
        var d = sist
        // Klokka stilles bare med fersk tid: nettsidens idet den sender, rommets idet et nytt svar kommer
        if !fraNett { d["naa"] = nil }
        let k: LekKontekst? = kontekst()
        if let k, let funn = KortLeker.finn(k) {
            d["blokker"] = funn.blokker
            if k.t.versjon != klokkeVersjon {
                klokkeVersjon = k.t.versjon
                if !fraNett, k.t.naa > 0 { d["naa"] = NSNumber(value: k.t.naa) }
            }
        } else if !fraNett {
            stillVakter(nil)
            return   // ingenting nytt å vise: nettsidens blokker står
        }
        kort.sett(d)
        stillVakter(kobling.direkte ? k : nil)
    }

    private func trykk(_ g: String, _ attrs: [String: String]) {
        if kobling.direkte, let k = kontekst(), let funn = KortLeker.finn(k),
           var h = funn.lek.handling(g, attrs, k) ?? KortLeker.felles(g, attrs, k) {
            if let glem = h["_glem"] as? String {
                merker = merker.filter { !$0.hasPrefix(glem) }
                if let merk = h["_merk"] as? String { merker.insert(merk) }
                bygg(fraNett: false); return
            }
            if let merk = h["_merk"] as? String { merker.insert(merk); bygg(fraNett: false); return }
            if let lyd = h["_lyd"] as? String { kobling.lyd(lyd); h["_lyd"] = nil }
            let forst: [String: Any]? = h["_forst"] as? [String: Any]
            h["_forst"] = nil
            // Et trykk som sendes, rydder «trykk igjen»-spørsmålene
            merker = merker.filter { !$0.hasPrefix("sikker:") }
            let handling = h
            Task {
                if let forst { _ = await kobling.gjor(forst, ellers: "") }
                _ = await kobling.gjor(handling, ellers: g, attrs)
            }
        } else {
            // Rommets egne knapper (Stua, Mer, Del ut, Pluss-tilbudet) – og leker uten egen KortLek
            kobling.trykkNett(g, attrs)
        }
    }
}

// MARK: - Delt av alle lekene som leser rommet selv

/// Ber rommet gå videre når en klokke er ute («tid-ute», bomba i Kategorier …), slik nettsidens fristTikk gjorde.
/// Serveren sjekker selv før den gjør noe, så det gjør ingenting om flere telefoner spør. Litt tilfeldig ventetid, så
/// ikke alle spør i samme øyeblikk – og bare én gang per klokke.
@MainActor
final class RomVakt {
    /// handling → (tidspunktet den gjelder, jobben som venter)
    private var vakter: [String: (maal: Double, jobb: Task<Void, Never>)] = [:]

    /// nonisolated: lekemodellene lager den som standardverdi for en egenskap
    nonisolated init() {}

    /// `maal`: servertid i millisekunder (0 = ingen klokke går). `naa`: servertiden nå.
    func pass(_ handling: String, ved maal: Double, naa: Double, slingring: ClosedRange<Double>) {
        if maal <= 0 { vakter[handling]?.jobb.cancel(); vakter[handling] = nil; return }
        if vakter[handling]?.maal == maal { return }
        vakter[handling]?.jobb.cancel()
        let vent: Double = max(0, maal - naa) + Double.random(in: slingring)
        let jobb: Task<Void, Never> = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int(vent)))
            guard !Task.isCancelled, RomKlient.delt.meg != nil else { return }
            SjekkLogg.skriv("vakt: \(handling) sendt fra Swift")
            let h: [String: Any] = ["handling": handling]
            _ = try? await RomKlient.delt.gjor(h)
        }
        vakter[handling] = (maal, jobb)
    }

    /// Fristen i en lek: klokka viser 0 halvannet sekund før, og serveren godtar «tid ute» fra 0,8 s før
    func frist(_ frist: Double, naa: Double) { pass("tid-ute", ved: frist > 0 ? frist - 600 : 0, naa: naa, slingring: 0...900) }
    /// Som over, med telefonens avvik fra servertiden
    func frist(_ frist: Double, avvik: Double) { self.frist(frist, naa: Date().timeIntervalSince1970 * 1000 + avvik) }

    func stopp() {
        for (_, v) in vakter { v.jobb.cancel() }
        vakter = [:]
    }
}

/// «Hva nå?» for lekene med egen skjerm (Over eller under, Gris, Dealer, Quiz, Skålsprinten): de samme knappene og
/// handlingene som kortlekene (Blokk.slutt og KortLeker.felles), vist i lekens egen blokkliste. De to avslutt-knappene
/// må trykkes to ganger; det første trykket glemmes etter fire sekunder.
@MainActor
final class HvaNaa {
    private let type: String
    private let igjenNo: String, igjenEn: String, underNo: String, underEn: String
    /// Blokklista leken viser sluttknappene i
    weak var blokker: KortModell?
    private var koblet: Bool = false
    private var merker: Set<String> = []
    private var merketVed: Date = .distantPast
    private var glem: Task<Void, Never>? = nil
    private var sender: Bool = false
    private var rom: RomKlient { RomKlient.delt }

    /// nonisolated: lekemodellene lager den som standardverdi for en egenskap
    nonisolated init(_ type: String, igjen: (String, String), under: (String, String)) {
        self.type = type
        igjenNo = igjen.0; igjenEn = igjen.1; underNo = under.0; underEn = under.1
    }

    private func kontekst() -> LekKontekst? {
        guard koblet, rom.meg != nil, let t = rom.tilstand, let s = t.spill, s["type"]?.tekst == type else { return nil }
        return LekKontekst(t: t, s: s, hoder: [:], merker: merker, leker: rom.leker)
    }

    /// Kalles hver gang leken bygger skjermen. `koblet`: leken følger rommet selv (ellers står nettsidens knapper).
    func oppdater(koblet: Bool) {
        self.koblet = koblet
        guard let b = blokker else { return }
        guard let k = kontekst() else { b.rom = nil; return }
        if b.rom == nil {
            b.rom = { [weak self] g, attrs in
                let h = self
                Task { @MainActor in h?.trykk(g, attrs) }
            }
        }
        let igjen: (g: String, tittel: String, under: String) = (g: "runde", tittel: k.T(igjenNo, igjenEn), under: k.T(underNo, underEn))
        b.sett(["blokker": Blokk.slutt(k, igjen: igjen)])
    }

    func nullstill() { glem?.cancel(); glem = nil; merker = []; sender = false; koblet = false; blokker?.rom = nil }

    /// Rommets egen knapp på nettsiden: bare for det som trenger noe nettsiden har (Pluss-tilbudet)
    private func nettTrykk(_ g: String, _ attrs: [String: String]) {
        romTrykk(blokker?.nett, g, attrs)
    }

    private func trykk(_ g: String, _ attrs: [String: String]) {
        guard let k = kontekst(), var h = KortLeker.felles(g, attrs, k) else { nettTrykk(g, attrs); return }
        if let merk = h["_merk"] as? String {
            // Første trykk: knappen spør. Den glemmer det igjen etter fire sekunder.
            merker = [merk]; merketVed = Date()
            Haptikk.trykk(.medium)
            glem?.cancel()
            glem = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, let hva = self else { return }
                hva.merker = []
                hva.oppdater(koblet: hva.koblet)
            }
            oppdater(koblet: koblet)
            return
        }
        if !merker.isEmpty, Date().timeIntervalSince(merketVed) < 0.4 { return }   // et dobbelttrykk er ikke en bekreftelse
        glem?.cancel(); glem = nil; merker = []
        guard !sender else { return }
        let forst: [String: Any]? = h["_forst"] as? [String: Any]
        h["_forst"] = nil; h["_lyd"] = nil
        let handling: [String: Any] = h
        sender = true
        SjekkLogg.skriv("\(type): \(handling["handling"] ?? "?") sendt fra Swift (hva nå)")
        Task { @MainActor [weak self] in
            if let forst { _ = try? await RomKlient.delt.gjor(forst) }
            do { _ = try await RomKlient.delt.gjor(handling) }
            catch { SjekkLogg.skriv("hva nå: \(handling["handling"] ?? "?") kom ikke fram – \(error)"); Haptikk.melding(.error) }
            self?.sender = false
        }
    }
}

/// Klokkene nettsiden drev for de native lekene (pyDriv, prDriv, brDriv, vlDriv og «tid ute» i rom.js): den telefonen
/// som er våken, ber rommet gå videre. Serveren holder takten selv, så det gjør ingenting om flere telefoner spør.
@MainActor
final class LekKlokke {
    private var jobb: Task<Void, Never>? = nil
    private var fristSendt: Double = 0
    private var fristSendtVed: Double = 0

    /// nonisolated: lekemodellene lager den som standardverdi for en egenskap
    nonisolated init() {}

    /// Kaller `tikk` hvert `sek` sekund til `stopp()`. Går klokka allerede, skjer ingenting.
    func start(hvert sek: Double, _ tikk: @escaping @MainActor () -> Void) {
        guard jobb == nil else { return }
        let nano: UInt64 = UInt64(sek * 1_000_000_000)
        jobb = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: nano)
                if Task.isCancelled { return }
                tikk()
            }
        }
    }

    func stopp() { jobb?.cancel(); jobb = nil; fristSendt = 0; fristSendtVed = 0 }

    /// «Tid ute» skal sendes nå: klokka viser 0 halvannet sekund før fristen, og serveren godtar spørsmålet fra 0,8 s før.
    /// Står fristen fortsatt et par sekunder etterpå (spurte for tidlig, eller svaret kom ikke fram), spørres det igjen.
    func fristUte(_ frist: Double, naaMs: Double) -> Bool {
        guard frist > 0, naaMs >= frist - 600 else { return false }
        if frist == fristSendt, naaMs - fristSendtVed < 2500 { return false }
        fristSendt = frist; fristSendtVed = naaMs
        return true
    }
}

/// Sluttknappene («Hva nå?») som er lekens egne og går rett til rommet: «Spill igjen»/«Neste runde» og variantene
/// («Ny skriverunde», «Samme bunke igjen»). nil = rommets valg (planen, «Velg en annen lek», «Avslutt kvelden»).
func sluttHandling(_ g: String) -> [String: Any]? {
    switch g {
    case "runde", "nytt", "rf-igjen": return ["handling": g]
    default: return nil
    }
}
