import SwiftUI
import UIKit
import WebKit

/// Pekeleken som native skjerm: kortet, nedtellingen 3 · 2 · 1 · PEK!, «hvor mange pekte på deg?», forsvarstalen og resultatet.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut tekstene som rom.js pkData gjør, og sender
/// nedtellingen, fingrene, forsvarstalen og «Neste kort» rett til rommet. Nettsiden gir plassen i rommet og holder lyden
/// og vibrasjonen. Med eldre rom.js (eller før rommet er hentet) brukes skjermen nettsiden sendte, som før.
struct PekSpiller: Identifiable { let id: String, navn: String, meg: Bool, farge: String, init_: String }

struct PekData {
    let fase: String, kan: Bool, duo: Bool, start: Double, tell: Double, naa: Double
    let toppKort: String, toppLeser: String, jegLeser: Bool
    let pre: String, tekst: String, vriNavn: String, vriTekst: String
    let spillere: [PekSpiller], pek: String, stua: String, mer: String
    let klar: [String: Any], fingre: [String: Any], forsvar: [String: Any], resultat: [String: Any]

    init(_ d: [String: Any]) {
        fase = d["fase"] as? String ?? ""; kan = d["kan"] as? Bool ?? false; duo = d["duo"] as? Bool ?? false
        start = (d["start"] as? NSNumber)?.doubleValue ?? 0; tell = (d["tell"] as? NSNumber)?.doubleValue ?? 2400; naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        let t = d["topp"] as? [String: Any] ?? [:]
        toppKort = t["kort"] as? String ?? ""; toppLeser = t["leser"] as? String ?? ""; jegLeser = t["jegLeser"] as? Bool ?? false
        let k = d["kort"] as? [String: Any] ?? [:]
        pre = k["pre"] as? String ?? ""; tekst = k["tekst"] as? String ?? ""; vriNavn = k["vriNavn"] as? String ?? ""; vriTekst = k["vriTekst"] as? String ?? ""
        spillere = (d["spillere"] as? [[String: Any]] ?? []).compactMap { p in
            guard let id = p["id"] as? String else { return nil }
            return PekSpiller(id: id, navn: p["navn"] as? String ?? "", meg: p["meg"] as? Bool ?? false, farge: p["farge"] as? String ?? "#FFD23F", init_: p["init"] as? String ?? "")
        }
        pek = d["pek"] as? String ?? "Pek!"; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
        klar = d["klar"] as? [String: Any] ?? [:]; fingre = d["fingre"] as? [String: Any] ?? [:]
        forsvar = d["forsvar"] as? [String: Any] ?? [:]; resultat = d["resultat"] as? [String: Any] ?? [:]
    }

    private static let farger = ["#FF9CC2", "#63E2A8", "#FFD23F", "#7CC6FE", "#FF5B1F", "#C9B3FF", "#FFB38A", "#B8E986"]

    /// Vriene: navn og forklaring (PK_VRI i rom.js)
    private static func vriTekst(_ vri: String, en: Bool) -> (String, String)? {
        switch vri {
        case "lukk": return en ? ("Close your eyes and point", "Nobody sees who you point at until everyone opens at once.") : ("Lukk øynene og pek", "Ingen ser hvem du peker på før alle åpner samtidig.")
        case "flertall": return en ? ("Point where the majority points", "Not who it fits – who you think the others pick. Miss and you drink one.") : ("Pek der flertallet peker", "Ikke hvem det passer på – hvem du tror de andre velger. De som bommer, drikker én.")
        case "forsvar": return en ? ("Defence speech", "Most fingers gets 15 seconds. Turn one person and you are off the hook.") : ("Forsvarstale", "Den med flest fingre får 15 sekunder. Får du én til å snu, slipper du.")
        case "selv": return en ? ("Point at yourself if it is true", "Honesty pays: hand out one.") : ("Pek på deg selv hvis det stemmer", "Ærlighet lønner seg: del ut én.")
        case "dobbel": return en ? ("Double", "Fingers count double this round.") : ("Dobbel", "Fingrene teller dobbelt denne runden.")
        default: return nil
        }
    }

    /// Skjermen bygd rett fra rommet: `spill.pek` er serverens visning av runden (pekVisning i rom.ts).
    /// Samme utregning som pkData i rom.js. Ingenting hvis rommet ikke viser et Pekeleken-kort akkurat nå.
    init?(rom t: RomTilstand) {
        guard let s = t.spill, s["type"]?.tekst == "kort", let pk = s["pek"], let fase = pk["fase"]?.tekst else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        let alle = t.spillere
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func duNavn(_ id: String) -> String { id == meg ? T("Du", "You") : navn(id) }
        func farge(_ id: String) -> String {
            let i = alle.firstIndex { $0.id == id } ?? 0
            return PekData.farger[i % PekData.farger.count]
        }
        func tall(_ v: JSONVerdi?) -> Int { Int(v?.tall ?? 0) }
        func ider(_ v: JSONVerdi?) -> [String] { (v?.liste ?? []).compactMap { $0.tekst } }

        let leser = pk["leser"]?.tekst
        let jegLeser = leser != nil && leser == meg
        let kan = jegLeser || t.jegErVert
        let duo = pk["duo"]?.bool ?? false
        let vri = pk["vri"]?.tekst ?? ""
        let pos = tall(s["pos"])

        // Kortet: «Hvem er mest sannsynlig til å» står lite over selve setningen
        let tekst = s["kort"]?["t"]?.tekst ?? ""
        let monster = duo ? "^(Hvem hadde|Which two would)\\s+" : "^(Hvem er mest sannsynlig til å|Who's most likely to|Who is most likely to)\\s+"
        var pre = "", rest = tekst
        if let r = tekst.range(of: monster, options: [.regularExpression, .caseInsensitive]) {
            pre = tekst[r].trimmingCharacters(in: .whitespacesAndNewlines) + " …"
            rest = String(tekst[r.upperBound...])
        }
        let v: (String, String)? = duo ? (T("Pek på to", "Point at two"), T("Én hånd på hver.", "One hand on each.")) : PekData.vriTekst(vri, en: en)
        let vriNavn: String = v.map { (duo ? "Duo" : T("Vri", "Twist")) + " · " + $0.0 } ?? ""

        var spillere: [[String: Any]] = []
        for p in alle {
            let erMeg: Bool = p.id == meg
            let forbokstaver: String = erMeg ? T("Du", "You") : String((p.navn.isEmpty ? "?" : p.navn).prefix(2))
            var x: [String: Any] = [:]
            x["id"] = p.id; x["navn"] = p.navn; x["meg"] = erMeg; x["farge"] = farge(p.id); x["init"] = forbokstaver
            spillere.append(x)
        }

        let start: Double = pk["start"]?.tall ?? 0, tell: Double = pk["tell"]?.tall ?? 2400
        let pekTekst: String = duo ? T("Pek på to!", "Point at two!") : T("Pek!", "Point!")
        var d: [String: Any] = [:]
        d["fase"] = fase; d["kan"] = kan; d["duo"] = duo
        d["start"] = NSNumber(value: start); d["tell"] = NSNumber(value: tell); d["naa"] = NSNumber(value: t.naa)
        d["pek"] = pekTekst; d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        d["spillere"] = spillere
        let toppLeser: String = jegLeser ? T("Du leser", "You read") : navn(leser) + T(" leser", " reads")
        let toppKort: String = T("Pekeleken · kort ", "Most likely to · card ") + "\(pos + 1)"
        let vriForklaring: String = v?.1 ?? ""
        var topp: [String: Any] = [:]
        topp["kort"] = toppKort; topp["leser"] = toppLeser; topp["jegLeser"] = jegLeser
        d["topp"] = topp
        var kortet: [String: Any] = [:]
        kortet["pre"] = pre; kortet["tekst"] = rest; kortet["vriNavn"] = vriNavn; kortet["vriTekst"] = vriForklaring
        d["kort"] = kortet

        if fase == "klar" {
            d["klar"] = PekData.klarDel(kan: kan, jegLeser: jegLeser, leser: navn(leser), en: en)
        } else if fase == "teller" {
            let har = ider(pk["harTalt"])
            let maks = max(1, min(6, alle.count - 1)), mangler = alle.count - har.count
            var mine = -1
            if let m = pk["mine"]?.tall { mine = Int(m) }
            let pluss: Bool = alle.count - 1 > maks
            let sporsmal: String = vri == "dobbel" ? T("Hvor mange pekte på deg? (Teller dobbelt)", "How many pointed at you? (Counts double)") : T("Hvor mange pekte på deg?", "How many pointed at you?")
            let videre: String = kan && mangler > 0 ? T("Gå videre uten de siste", "Move on without the rest") : ""
            let venter: String = mangler > 0 ? "\(mangler)" + T(" har ikke svart ennå", " haven’t answered yet") : T("Alle har svart", "Everyone has answered")
            var f: [String: Any] = [:]
            f["mine"] = mine; f["maks"] = maks; f["pluss"] = pluss; f["mangler"] = mangler
            f["sporsmal"] = sporsmal; f["videre"] = videre; f["venter"] = venter
            if vri == "selv" {
                let av: Bool = ider(pk["selv"]).contains(meg)
                let selvTekst: String = av ? T("Ærlig – du deler ut én", "Honest – you hand out one") : T("Det stemmer – jeg peker på meg selv", "It’s true – I point at myself")
                var selv: [String: Any] = [:]
                selv["tekst"] = selvTekst; selv["av"] = av
                f["selv"] = selv
            }
            d["fingre"] = f
        } else {
            let r = pk["resultat"] ?? .null
            let flest: [String] = ider(r["topp"])
            let navnene: String = flest.map { duNavn($0) }.joined(separator: T(" og ", " and "))
            let slurker = tall(r["slurker"])
            if fase == "forsvar" {
                let fra = pk["forsvarFra"]?.tall ?? 0
                let igjen = fra > 0 ? max(0, 15 - Int((t.naa - fra) / 1000)) : 15
                let tittel: String = navnene + T(" – forsvar deg!", " – defend yourself!")
                let forklaring: String = T("15 sekunder. Får du én til å snu, slipper du ", "15 seconds. Turn one person and you skip ") + "\(slurker)" + T(" slurker.", " sips.")
                var f: [String: Any] = [:]
                f["tittel"] = tittel; f["tekst"] = forklaring; f["igjen"] = igjen; f["fra"] = NSNumber(value: fra); f["kan"] = kan
                f["slapp"] = T("Slapp unna", "Got away"); f["drikk"] = T("Drikk", "Drink"); f["topp"] = flest
                d["forsvar"] = f
            } else {
                d["resultat"] = PekData.resultatDel(t: t, s: s, r: r, vri: vri, leser: leser, pos: pos, topp: flest, navnene: navnene, slurker: slurker, farge: farge, duNavn: duNavn)
            }
        }
        self.init(d)
    }

    private static func klarDel(kan: Bool, jegLeser: Bool, leser: String, en: Bool) -> [String: Any] {
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let vent: String
        if jegLeser { vent = T("Les kortet høyt først. Alle telefonene teller ned samtidig.", "Read the card out loud first. All the phones count down together.") }
        else if kan { vent = T("Du kan starte for ", "You can start for ") + leser + "." }
        else { vent = leser + T(" leser høyt og starter nedtellingen. Gjør deg klar til å peke.", " reads it out and starts the countdown. Get ready to point.") }
        let knapp: String = kan ? T("Tell ned – 3 · 2 · 1", "Count down – 3 · 2 · 1") : ""
        var ut: [String: Any] = [:]
        ut["knapp"] = knapp; ut["vent"] = vent
        return ut
    }

    /// Resultatet: tittel, søylene og hvem som går videre (siste gren i pkData)
    private static func resultatDel(t: RomTilstand, s: JSONVerdi, r: JSONVerdi, vri: String, leser: String?, pos: Int, topp: [String], navnene: String, slurker: Int,
                                    farge: (String) -> String, duNavn: (String) -> String) -> [String: Any] {
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? "", alle = t.spillere
        func antall(_ id: String) -> Int { Int(r["fordeling"]?[id]?.tall ?? 0) }
        let maks = Int(r["maks"]?.tall ?? 0), maksN = max(1, maks)
        let erDuo = r["duo"]?.bool ?? false, slapp = r["slapp"]?.bool ?? false

        let tittel: String
        if erDuo { tittel = topp.map { duNavn($0) }.joined(separator: " & ") + T(" – skål sammen!", " – cheers together!") }
        else if topp.isEmpty { tittel = T("Ingen fikk fingre", "Nobody got any fingers") }
        else if slapp { tittel = navnene + T(" slapp unna!", " got away!") }
        else { tittel = navnene + T(" – drikk ", " – drink ") + "\(slurker)" }

        let linje: String
        if erDuo {
            var deler: [String] = []
            for id in topp { let n = Int(r["hver"]?[id]?.tall ?? 0); deler.append(duNavn(id) + " \(n)") }
            linje = deler.joined(separator: " · ")
        }
        else if topp.isEmpty { linje = "" }
        else { linje = "\(maks)" + (maks == 1 ? T(" finger pekte", " finger pointed") : T(" fingre pekte", " fingers pointed")) }

        // Flest fingre øverst; de uten fingre vises ikke (utenom deg selv). Lik rekkefølge som i rommet ved likt antall.
        var nummerert: [(plass: Int, p: RomSpiller, n: Int)] = []
        for (i, p) in alle.enumerated() { nummerert.append((plass: i, p: p, n: antall(p.id))) }
        nummerert.sort { (a, b) -> Bool in
            if a.n != b.n { return a.n > b.n }
            return a.plass < b.plass
        }
        var rader: [[String: Any]] = []
        for x in nummerert where x.n > 0 || x.p.id == meg {
            let radNavn: String = x.p.id == meg ? T("Du", "You") : x.p.navn
            var rad: [String: Any] = [:]
            rad["navn"] = radNavn; rad["n"] = x.n; rad["andel"] = NSNumber(value: Double(x.n) / Double(maksN)); rad["farge"] = farge(x.p.id)
            rader.append(rad)
        }

        // «Neste kort»: verten, leseren og neste leser (kortVidere i rom.ts) – resten kan legge bort telefonen
        var videreIder: [String]? = nil
        if let l = s["videre"]?.liste { videreIder = l.compactMap { $0.tekst } }
        let kanVidere: Bool = videreIder?.contains(meg) ?? true
        var videre = "", vent = ""
        if kanVidere {
            videre = T("Neste kort", "Next card")
            if !alle.isEmpty {
                let i = alle.firstIndex { $0.id == leser } ?? -1
                let neste = alle[(i + 1) % alle.count]
                videre += " – " + (neste.id == meg ? T("du leser", "you read") : neste.navn + T(" leser", " reads"))
            }
        } else {
            var sett: [String] = []
            for id in videreIder ?? [] where !sett.contains(id) { sett.append(id) }
            vent = sett.map { t.spiller($0)?.navn ?? "?" }.joined(separator: T(" eller ", " or ")) + T(" går videre.", " moves on.")
        }
        let merk: String = vri == "flertall" && !topp.isEmpty ? T("Pekte du ikke på ", "Didn’t point at ") + navnene + T("? Drikk én.", "? Drink one.") : ""
        let drikk: Bool = !topp.isEmpty && !slapp
        var ut: [String: Any] = [:]
        ut["tittel"] = tittel; ut["linje"] = linje; ut["drikk"] = drikk; ut["topp"] = topp; ut["merk"] = merk
        ut["rader"] = rader; ut["videre"] = videre; ut["vent"] = vent; ut["pos"] = pos
        return ut
    }
}

@MainActor
@Observable
final class PekModell {
    var d: PekData? = nil
    /// Forskjellen mellom telefonens klokke og serverens (fra siste melding), så nedtellingen går i takt på alle telefonene
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("pek")
    /// Det nettsiden sendte sist – reserven til rommet er hentet (eller når rommet ikke viser et Pekeleken-kort)
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Rommet klokka sist ble stilt etter: servertiden i et svar gjelder bare idet svaret kommer
    @ObservationIgnored private var klokkeVersjon = -1
    @ObservationIgnored weak var nett: WKWebView? { didSet { kobling.nett = nett } }

    init() { kobling.endret = { [weak self] in self?.bygg() } }

    func sett(_ dict: [String: Any]) {
        sist = dict
        // Nettsidens klokke er fersk akkurat nå
        if let naa = (dict["naa"] as? NSNumber)?.doubleValue, naa > 0 { avvik = naa - Date().timeIntervalSince1970 * 1000 }
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); d = nil; sist = [:]; klokkeVersjon = -1 }

    /// Rommet når det er hentet og viser et Pekeleken-kort – ellers skjermen nettsiden sendte
    private func bygg() {
        if let t = kobling.tilstand("kort"), let ny = PekData(rom: t) {
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            d = ny
        } else if !sist.isEmpty {
            d = PekData(sist)
        }
    }

    /// Millisekunder siden nedtellingen startet (servertid)
    func tid() -> Double { naaMs() - (d?.start ?? 0) }
    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }

    /// Lekens egne knapper går rett til rommet. Stua og Mer er nettsidens knapper.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        switch g {
        case "pek-start", "pek-selv", "pek-tell-ferdig": h = ["handling": g]
        case "pek-fingre": h = ["handling": g, "n": Int(attrs["n"] ?? "") ?? 0]
        case "pek-forsvar": h = ["handling": g, "slapp": attrs["slapp"] == "1"]
        case "neste": h = ["handling": g, "pos": Int(attrs["pos"] ?? "") ?? 0]
        default: kobling.trykkNett(g, attrs); return
        }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
}

struct PekelekenSkjerm: View {
    var m: PekModell
    private var kort: Color { Tema.kort }

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 14) {
                            kortet(d)
                            switch d.fase {
                            case "klar": klar(d)
                            case "teller": teller(d)
                            case "forsvar": forsvar(d)
                            default: resultat(d)
                            }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
        }
        .foregroundColor(blekk)
        .animation(.easeOut(duration: 0.2), value: m.d?.fase)
    }

    // Toppen: kort nr, hvem som leser, og veien til stua og «Mer»
    private func topp(_ d: PekData) -> some View {
        Topplinje(tittel: d.toppKort, chip: d.toppLeser, uthevet: d.jegLeser, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }

    // Kortet: «Hvem er mest sannsynlig til å …» lite, selve setningen stort, vri-merke om det er en vri
    private func kortet(_ d: PekData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !d.vriNavn.isEmpty {
                Text(d.vriNavn.uppercased()).font(.archivo(12, vekt: 900)).padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(oransje)).foregroundColor(morkBlekk)
            }
            if !d.pre.isEmpty { Text(d.pre).font(.archivo(15, vekt: 700)).opacity(0.6) }
            Text(d.tekst).font(.archivo(d.tekst.count > 70 ? 24 : 30, vekt: 900)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            if !d.vriTekst.isEmpty { Text(d.vriTekst).font(.archivo(14, vekt: 500)).opacity(0.75) }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(kort))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.black).offset(x: 5, y: 5))
    }

    @ViewBuilder private func klar(_ d: PekData) -> some View {
        if let k = d.klar["knapp"] as? String, !k.isEmpty { stor(k) { m.trykk("pek-start") } }
        Text(d.klar["vent"] as? String ?? "").font(.archivo(15, vekt: 500)).opacity(0.75)
        hoder(d)
    }

    // Nedtellingen: 3 · 2 · 1 à 800 ms, så PEK! – i takt med alle de andre telefonene (servertid)
    @ViewBuilder private func teller(_ d: PekData) -> some View {
        TimelineView(.periodic(from: .now, by: 0.05)) { _ in
            let t = m.tid()
            let trinn = t < 800 ? 3 : t < 1600 ? 2 : t < d.tell ? 1 : 0
            if t <= d.tell + 1400 {
                ZStack {
                    RoundedRectangle(cornerRadius: 22).fill(trinn == 0 ? oransje : gul)
                    RoundedRectangle(cornerRadius: 22).stroke(morkBlekk, lineWidth: 3)
                    if trinn > 0 {
                        Text("\(trinn)").font(.archivo(140, vekt: 900)).foregroundColor(morkBlekk).id(trinn).transition(.scale(scale: 1.4).combined(with: .opacity))
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: "hand.point.right.fill").font(.system(size: 70, weight: .bold))
                            Text(d.pek.uppercased()).font(.archivo(44, vekt: 900))
                        }.foregroundColor(morkBlekk)
                    }
                }
                .frame(height: 260).animation(.spring(response: 0.25, dampingFraction: 0.6), value: trinn)
            } else {
                fingre(d)
            }
        }
    }

    // «Hvor mange pekte på deg?»
    @ViewBuilder private func fingre(_ d: PekData) -> some View {
        let f = d.fingre
        let maks = max(0, f["maks"] as? Int ?? 1), mine = f["mine"] as? Int ?? -1, pluss = f["pluss"] as? Bool ?? false
        VStack(alignment: .leading, spacing: 12) {
            Text(f["sporsmal"] as? String ?? "").font(.archivo(20, vekt: 900))
            HStack(spacing: 8) {
                ForEach(0...maks, id: \.self) { n in
                    Button(action: { m.trykk("pek-fingre", ["n": String(n)]) }) {
                        Text(n == maks && pluss ? "\(n)+" : "\(n)").font(.archivo(22, vekt: 900))
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .background(RoundedRectangle(cornerRadius: 12).fill(mine == n ? gul : kort))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(blekk, lineWidth: mine == n ? 3 : 2))
                            .foregroundColor(mine == n ? morkBlekk : blekk)
                    }.buttonStyle(.plain)
                }
            }
            if let s = f["selv"] as? [String: Any], let t = s["tekst"] as? String {
                let av = s["av"] as? Bool ?? false
                Button(action: { if !av { m.trykk("pek-selv") } }) {
                    Text(t).font(.archivo(15, vekt: 800)).padding(.horizontal, 14).frame(height: 44)
                        .background(Capsule().fill(av ? mint.opacity(0.5) : mint)).overlay(Capsule().stroke(morkBlekk, lineWidth: 2)).foregroundColor(morkBlekk)
                }.buttonStyle(.plain).disabled(av)
            }
            Text(f["venter"] as? String ?? "").font(.archivo(14, vekt: 500)).opacity(0.7)
            if let v = f["videre"] as? String, !v.isEmpty {
                Button(action: { m.trykk("pek-tell-ferdig") }) { Text(v).font(.archivo(14, vekt: 700)).underline() }.buttonStyle(.plain).opacity(0.75)
            }
        }
    }

    // Forsvarstalen: 15 sekunder fra serveren sa «forsvar» (ikke fra skjermen ble tegnet – den tegnes på nytt for hver melding)
    @ViewBuilder private func forsvar(_ d: PekData) -> some View {
        let f = d.forsvar
        let fra = (f["fra"] as? NSNumber)?.doubleValue ?? 0
        VStack(alignment: .leading, spacing: 10) {
            piller(d, f["topp"] as? [String] ?? [])
            Text(f["tittel"] as? String ?? "").font(.archivo(22, vekt: 900))
            Text(f["tekst"] as? String ?? "").font(.archivo(15, vekt: 500)).opacity(0.8)
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                let igjen = fra > 0 ? max(0, 15 - Int((m.naaMs() - fra) / 1000)) : max(0, f["igjen"] as? Int ?? 15)
                HStack(spacing: 10) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(blekk.opacity(0.15))
                            Capsule().fill(oransje).frame(width: g.size.width * CGFloat(igjen) / 15)
                        }
                    }.frame(height: 12)
                    Text("\(igjen) s").font(.archivo(15, vekt: 900)).frame(width: 44, alignment: .trailing)
                }
            }
            if f["kan"] as? Bool == true {
                HStack(spacing: 10) {
                    stor(f["slapp"] as? String ?? "Slapp unna", farge: mint) { m.trykk("pek-forsvar", ["slapp": "1"]) }
                    stor(f["drikk"] as? String ?? "Drikk", farge: oransje) { m.trykk("pek-forsvar", ["slapp": "0"]) }
                }
            }
        }
        .padding(16).background(RoundedRectangle(cornerRadius: 16).fill(kort)).overlay(RoundedRectangle(cornerRadius: 16).stroke(blekk, lineWidth: 2.5))
    }

    // Resultatet: hvem som fikk flest fingre, søylene, og «Neste kort»
    @ViewBuilder private func resultat(_ d: PekData) -> some View {
        let r = d.resultat
        let drikk = r["drikk"] as? Bool ?? false
        VStack(alignment: .leading, spacing: 10) {
            piller(d, r["topp"] as? [String] ?? [])
            Text(r["tittel"] as? String ?? "").font(.archivo(24, vekt: 900))
            if let l = r["linje"] as? String, !l.isEmpty { Text(l).font(.archivo(15, vekt: 600)).opacity(0.8) }
            if let mk = r["merk"] as? String, !mk.isEmpty { Text(mk).font(.archivo(14, vekt: 700)).foregroundColor(rust) }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(drikk ? oransje : mint))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(morkBlekk, lineWidth: 2.5))
        .foregroundColor(morkBlekk)

        let rader = r["rader"] as? [[String: Any]] ?? []
        if !rader.isEmpty {
            VStack(spacing: 8) {
                ForEach(Array(rader.enumerated()), id: \.offset) { _, x in
                    HStack(spacing: 10) {
                        Text(x["navn"] as? String ?? "").font(.archivo(15, vekt: 800)).frame(width: 90, alignment: .leading).lineLimit(1)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(blekk.opacity(0.12))
                                Capsule().fill(Color(hex: x["farge"] as? String ?? "#FFD23F")).frame(width: max(8, g.size.width * CGFloat((x["andel"] as? NSNumber)?.doubleValue ?? 0)))
                                    .overlay(Capsule().stroke(morkBlekk, lineWidth: 1.5))
                            }
                        }.frame(height: 18)
                        Text("\(x["n"] as? Int ?? 0)").font(.archivo(15, vekt: 900)).frame(width: 26, alignment: .trailing)
                    }
                }
            }
        }
        if let v = r["videre"] as? String, !v.isEmpty { stor(v) { m.trykk("neste", ["pos": String(r["pos"] as? Int ?? 0)]) } }
        else if let w = r["vent"] as? String, !w.isEmpty { Text(w).font(.archivo(15, vekt: 500)).opacity(0.75) }
    }

    // Spillerne som små fargede merker (den som er pekt på får en ring)
    private func piller(_ d: PekData, _ ider: [String]) -> some View {
        LazyVGrid(columns: benkKolonner(34), alignment: .leading, spacing: 6) {   // bryter linje med mange spillere
            ForEach(d.spillere.filter { ider.contains($0.id) }) { p in
                Text(p.init_).font(.archivo(13, vekt: 900)).frame(width: 34, height: 34)
                    .background(Circle().fill(Color(hex: p.farge))).overlay(Circle().stroke(morkBlekk, lineWidth: 2)).foregroundColor(morkBlekk)
            }
        }
    }
    private func hoder(_ d: PekData) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(d.spillere) { p in
                    HStack(spacing: 6) {
                        Text(p.init_).font(.archivo(12, vekt: 900)).frame(width: 28, height: 28).background(Circle().fill(Color(hex: p.farge))).overlay(Circle().stroke(morkBlekk, lineWidth: 1.5)).foregroundColor(morkBlekk)
                        Text(p.navn).font(.archivo(13, vekt: p.meg ? 900 : 600)).lineLimit(1)
                    }.padding(.trailing, 6)
                }
            }
        }.padding(.top, 4)
    }

    private func stor(_ tekst: String, farge: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst.uppercased()).font(.archivo(18, vekt: 900)).tracking(0.3).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).frame(height: 60).foregroundColor(morkBlekk).padding(.horizontal, 8)
                .background(ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4)
                    RoundedRectangle(cornerRadius: 14).fill(farge ?? gul)
                    RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3)
                })
        }.buttonStyle(.plain)
    }
}
