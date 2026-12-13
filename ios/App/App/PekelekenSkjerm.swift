import SwiftUI
import UIKit
import WebKit

/// Pekeleken som native skjerm: kortet, hodene du peker på i hemmelighet, avsløringen (hvem pekte på hvem), forsvarstalen
/// og «Neste kort». Skjermen leser rommet selv (LekKobling/RomKlient) – `spill.pek` er serverens visning av runden
/// (pekVisning i rom.ts) – og sender pekingen, «Avslør nå», forsvarstalen og «Neste kort» rett til rommet.
/// Ingen ser hvem du har valgt før alle fingrene vises samtidig; da går figurene i rommet bort til den de pekte på.
struct PekSpiller: Identifiable { let id: String, navn: String, meg: Bool, png: String }

/// Én linje i avsløringen: «Ida 👉 Marius»
struct PekRad: Identifiable {
    let id: String
    let fra: PekSpiller
    let til: [PekSpiller]
    let tilNavn: String
    /// «bommet – drikker én» (vrien flertall) eller «ærlig – deler ut én» (vrien selv)
    let merke: String
}

struct PekData {
    let fase: String, pos: Int, kan: Bool, jegLeser: Bool, duo: Bool
    let toppKort: String, toppLeser: String
    let pre: String, tekst: String, vriNavn: String, vriTekst: String
    let spillere: [PekSpiller]
    /// Hodene du kan peke på (deg selv bare med vrien «selv»)
    let kandidater: [PekSpiller]
    let mittValg: [String], harPekt: [String]
    let hint: String, status: String, avslor: String
    /// Avsløringen: de med flest fingre, antallet, og hva det koster
    let topp: [PekSpiller], tall: Int, tittel: String, linje: String, drikk: Bool
    let rader: [PekRad], andre: String, merk: String
    let forsvarTekst: String, forsvarVent: String, slapp: String, drikkKnapp: String
    let videre: String, vent: String
    let stua: String, mer: String
    /// Rommet: [[den det gjelder, de som pekte på hen …]] – og nøkkelen som sier at det er et nytt resultat
    let stillNokkel: String, still: [[String]]

    /// Vriene: navn og forklaring
    private static func vriTekst(_ vri: String, en: Bool) -> (String, String)? {
        switch vri {
        case "flertall": return en ? ("Point where the majority points", "Not who it fits – who you think the others pick. Miss and you drink one.") : ("Pek der flertallet peker", "Ikke hvem det passer på – hvem du tror de andre velger. De som bommer, drikker én.")
        case "forsvar": return en ? ("Defence speech", "Most fingers gets to defend themself. Turn one person and you are off the hook.") : ("Forsvarstale", "Den med flest fingre får forsvare seg. Får du én til å snu, slipper du.")
        case "selv": return en ? ("Point at yourself if it is true", "Your own head is a valid pick. Honesty pays: hand out one.") : ("Pek på deg selv hvis det stemmer", "Ditt eget hode er et lovlig valg. Ærlighet lønner seg: del ut én.")
        case "dobbel": return en ? ("Double", "Fingers count double this round.") : ("Dobbel", "Fingrene teller dobbelt denne runden.")
        default: return nil
        }
    }

    /// Skjermen bygd rett fra rommet. Ingenting hvis rommet ikke viser et Pekeleken-kort akkurat nå.
    init?(rom t: RomTilstand, hoder: [String: [String: String]]) {
        guard let s = t.spill, s["type"]?.tekst == "kort", let pk = s["pek"], let fasen = pk["fase"]?.tekst else { return nil }
        let en: Bool = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg: String = t.meg ?? ""
        let alle: [RomSpiller] = t.spillere
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func duNavn(_ id: String) -> String { id == meg ? T("Du", "You") : navn(id) }
        func heltall(_ v: JSONVerdi?) -> Int { Int(v?.tall ?? 0) }
        func ider(_ v: JSONVerdi?) -> [String] {
            var ut: [String] = []
            for x in v?.liste ?? [] { if let id = x.tekst { ut.append(id) } }
            return ut
        }
        func person(_ id: String, _ kalt: String) -> PekSpiller {
            PekSpiller(id: id, navn: kalt, meg: id == meg, png: figurPng(hoder, id, uttrykk: ""))
        }

        let leser: String? = pk["leser"]?.tekst
        let leserMeg: Bool = leser != nil && leser == meg
        let kanStyre: Bool = leserMeg || t.jegErVert
        let erDuoKort: Bool = pk["duo"]?.bool ?? false
        let vri: String = pk["vri"]?.tekst ?? ""
        let kortPos: Int = heltall(s["pos"])

        // Kortet: «Hvem er mest sannsynlig til å» står lite over selve setningen
        let helTekst: String = s["kort"]?["t"]?.tekst ?? ""
        let monster: String = erDuoKort ? "^(Hvem hadde|Which two would)\\s+" : "^(Hvem er mest sannsynlig til å|Who's most likely to|Who is most likely to)\\s+"
        var forst: String = "", rest: String = helTekst
        if let treff = helTekst.range(of: monster, options: [.regularExpression, .caseInsensitive]) {
            forst = helTekst[treff].trimmingCharacters(in: .whitespacesAndNewlines) + " …"
            rest = String(helTekst[treff.upperBound...])
        }
        let v: (String, String)? = erDuoKort ? (T("Pek på to", "Point at two"), T("Velg to forskjellige.", "Pick two different people.")) : PekData.vriTekst(vri, en: en)
        var vriTittel: String = ""
        if let v { vriTittel = (erDuoKort ? "Duo" : T("Vri", "Twist")) + " · " + v.0 }

        var folk: [PekSpiller] = []
        var kan: [PekSpiller] = []
        for p in alle {
            folk.append(person(p.id, duNavn(p.id)))
            if p.id != meg { kan.append(person(p.id, p.navn)) }
            else if vri == "selv" { kan.append(person(p.id, T("Meg", "Me"))) }
        }

        // Pekingen: hvem som har pekt (aldri på hvem)
        let pekt: [String] = ider(pk["harPekt"])
        let mangler: Int = alle.count - pekt.count
        let en2: String = erDuoKort ? T("PEK PÅ TO", "POINT AT TWO") : T("PEK PÅ ÉN", "POINT AT ONE")
        let hintTekst: String = en2 + " · " + T("INGEN SER HVEM DU VELGER", "NOBODY SEES YOUR PICK")
        let statusTekst: String = "\(pekt.count)" + T(" AV ", " OF ") + "\(alle.count)" + T(" HAR PEKT", " HAVE POINTED")
        let avslorTekst: String = fasen == "peker" && kanStyre && mangler > 0 && !pekt.isEmpty ? T("Avslør nå", "Reveal now") : ""

        // Avsløringen
        let r: JSONVerdi = pk["resultat"] ?? .null
        let flest: [String] = ider(r["topp"])
        let maks: Int = heltall(r["maks"])
        let slurker: Int = heltall(r["slurker"])
        let duoResultat: Bool = r["duo"]?.bool ?? false
        let slappUnna: Bool = r["slapp"]?.bool ?? false
        let hvem: [String: JSONVerdi] = r["hvem"]?.objekt ?? [:]
        let bom: [String] = ider(r["bom"])
        let selv: [String] = vri == "selv" ? ider(pk["selv"]) : []
        let alkoholfri: Bool = t.raa["alkoholfri"]?.bool == true
        func slurkTekst(_ n: Int) -> String {
            let antall: String = "\(n) "
            if alkoholfri { return T("får ", "gets ") + antall + T("straffepoeng", n == 1 ? "penalty point" : "penalty points") }
            let ord: String = n == 1 ? T("slurk", "sip") : T("slurker", "sips")
            return T("drikker ", "drinks ") + antall + ord
        }
        func fingerTekst(_ n: Int) -> String { "\(n) " + (n == 1 ? T("finger", "finger") : T("fingre", "fingers")) }

        var navnene: [String] = []
        var flestFolk: [PekSpiller] = []
        for id in flest { navnene.append(duNavn(id)); flestFolk.append(person(id, duNavn(id))) }
        let navneTekst: String = navnene.joined(separator: T(" og ", " and "))

        var tittelTekst: String = "", linjeTekst: String = ""
        if flest.isEmpty {
            tittelTekst = T("Ingen fikk fingre", "Nobody got any fingers")
        } else if duoResultat {
            tittelTekst = navnene.joined(separator: " & ")
            var deler: [String] = []
            for id in flest {
                let n: Int = heltall(r["hver"]?[id])
                deler.append(duNavn(id) + " \(n)")
            }
            linjeTekst = T("Skål sammen! ", "Cheers together! ") + deler.joined(separator: " · ")
        } else if fasen == "forsvar" {
            tittelTekst = navneTekst + T(" – forsvar deg!", " – defend yourself!")
            linjeTekst = fingerTekst(maks)
        } else {
            tittelTekst = navneTekst
            let hver: String = flest.count > 1 ? T(" hver", " each") : ""
            var deler: [String] = [fingerTekst(maks) + hver]
            if vri == "dobbel" { deler.append(T("teller dobbelt", "counts double")) }
            deler.append(slappUnna ? T("slapp unna!", "got away!") : slurkTekst(slurker) + hver)
            linjeTekst = deler.joined(separator: " · ")
        }

        var linjer: [PekRad] = []
        for p in alle {
            let til: [String] = ider(hvem[p.id])
            if til.isEmpty { continue }
            var maal: [PekSpiller] = []
            var maalNavn: [String] = []
            for id in til {
                var kalt: String = navn(id)
                if id == p.id { kalt = id == meg ? T("deg selv", "yourself") : T("seg selv", "themself") }
                else if id == meg { kalt = T("deg", "you") }
                maal.append(person(id, kalt))
                maalNavn.append(kalt)
            }
            var merke: String = ""
            if bom.contains(p.id) { merke = T("bommet – drikker én", "missed – drinks one") }
            else if selv.contains(p.id) { merke = T("ærlig – deler ut én", "honest – hands out one") }
            linjer.append(PekRad(id: p.id, fra: person(p.id, duNavn(p.id)), til: maal, tilNavn: maalNavn.joined(separator: " & "), merke: merke))
        }

        var ovrige: [String] = []
        for p in alle where !flest.contains(p.id) {
            let n: Int = heltall(r["fordeling"]?[p.id])
            if n > 0 { ovrige.append(duNavn(p.id) + " \(n)") }
        }
        let andreTekst: String = ovrige.isEmpty ? "" : T("Fikk også fingre: ", "Also got fingers: ") + ovrige.joined(separator: " · ")

        var merkTekst: String = ""
        if vri == "flertall" && !flest.isEmpty {
            if bom.isEmpty { merkTekst = T("Alle traff flertallet.", "Everyone hit the majority.") }
            else {
                var b: [String] = []
                for id in bom { b.append(duNavn(id)) }
                merkTekst = T("Bommet på flertallet – drikker én: ", "Missed the majority – drink one: ") + b.joined(separator: ", ")
            }
        }

        // Rommet: figurene går bort til den de pekte på (én gruppe per person med flest fingre)
        var grupper: [[String]] = []
        for id in flest {
            var gruppe: [String] = [id]
            for p in alle where p.id != id && ider(hvem[p.id]).contains(id) { gruppe.append(p.id) }
            grupper.append(gruppe)
        }
        let avslort: Bool = fasen == "forsvar" || fasen == "ferdig"
        let nokkel: String = avslort && !grupper.isEmpty ? t.kode + "|\(kortPos)" : ""

        // Forsvarstalen
        var forsvarInfo: String = "", forsvarVenter: String = ""
        if fasen == "forsvar" {
            let jegITopp: Bool = flest.contains(meg)
            var ord: String = slurker == 1 ? T("slurk", "sip") : T("slurker", "sips")
            if alkoholfri { ord = T("straffepoeng", slurker == 1 ? "penalty point" : "penalty points") }
            let hva: String = "\(slurker) " + ord + "."
            if jegITopp { forsvarInfo = T("Får du én til å snu, slipper du ", "Turn one person and you skip ") + hva }
            else { forsvarInfo = T("Får ", "If ") + navneTekst + T(" én til å snu, slipper hen ", " turns one person, they skip ") + hva }
            if !kanStyre { forsvarVenter = navn(leser) + T(" eller verten avgjør når talen er holdt.", " or the host decides once the speech is done.") }
        }

        // «Neste kort»: verten, leseren og neste leser (kortVidere i rom.ts) – resten kan legge bort telefonen
        var videreIder: [String]? = nil
        if s["videre"]?.liste != nil { videreIder = ider(s["videre"]) }
        let kanVidere: Bool = videreIder?.contains(meg) ?? true
        var videreTekst: String = "", ventTekst: String = ""
        if fasen == "ferdig" || fasen == "hendelse" {
            if kanVidere {
                videreTekst = T("Neste kort", "Next card")
                if !alle.isEmpty {
                    let i: Int = alle.firstIndex { $0.id == leser } ?? -1
                    let neste: RomSpiller = alle[(i + 1) % alle.count]
                    videreTekst += " – " + (neste.id == meg ? T("du leser", "you read") : neste.navn + T(" leser", " reads"))
                }
            } else {
                var sett: [String] = []
                for id in videreIder ?? [] where !sett.contains(navn(id)) { sett.append(navn(id)) }
                ventTekst = sett.joined(separator: T(" eller ", " or ")) + T(" går videre.", " moves on.")
            }
        }

        self.fase = fasen; self.pos = kortPos; self.kan = kanStyre; self.jegLeser = leserMeg; self.duo = erDuoKort
        self.toppKort = T("Pekeleken · kort ", "Most likely to · card ") + "\(kortPos + 1)"
        self.toppLeser = leserMeg ? T("Du leser", "You read") : navn(leser) + T(" leser", " reads")
        self.pre = forst; self.tekst = rest; self.vriNavn = vriTittel; self.vriTekst = v?.1 ?? ""
        self.spillere = folk; self.kandidater = kan
        self.mittValg = ider(pk["mittValg"]); self.harPekt = pekt
        self.hint = hintTekst; self.status = statusTekst; self.avslor = avslorTekst
        self.topp = flestFolk; self.tall = maks; self.tittel = tittelTekst; self.linje = linjeTekst
        self.drikk = !flest.isEmpty && !slappUnna
        self.rader = linjer; self.andre = andreTekst; self.merk = merkTekst
        self.forsvarTekst = forsvarInfo; self.forsvarVent = forsvarVenter
        self.slapp = T("Slapp unna", "Got away"); self.drikkKnapp = T("Drikk", "Drink")
        self.videre = videreTekst; self.vent = ventTekst
        self.stua = T("Stua", "Lounge"); self.mer = T("Mer", "More")
        self.stillNokkel = nokkel; self.still = grupper
    }
}

@MainActor
@Observable
final class PekModell {
    var d: PekData? = nil
    /// Det du nettopp har trykket på, til rommet har fått det med seg (på duo-kort: det første av de to hodene)
    var utkast: [String] = []
    private let kobling = LekKobling("pek")
    /// Kortet utkastet hører til, og resultatet rommet sist ble stilt opp etter
    @ObservationIgnored private var utkastPos = -1
    @ObservationIgnored private var stilt = ""
    @ObservationIgnored weak var nett: WKWebView? { didSet { kobling.nett = nett } }

    init() { kobling.endret = { [weak self] in self?.bygg() } }

    /// Fra skallet: plassen i rommet. Selve skjermen bygges av rommet.
    func sett(_ dict: [String: Any]) {
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); d = nil; utkast = []; utkastPos = -1 }

    private func bygg() {
        guard let t = kobling.tilstand("kort"), let ny = PekData(rom: t, hoder: kobling.hoder) else { return }
        // Utkastet gjelder bare til rommet har valget, og bare for dette kortet
        if !utkast.isEmpty {
            let kommet: Bool = Set(ny.mittValg) == Set(utkast)
            if kommet || ny.fase != "peker" || ny.pos != utkastPos { utkast = [] }
        }
        d = ny
        // Avsløringen: figurene i rommet går bort til den de pekte på – én gang per resultat
        if !ny.stillNokkel.isEmpty, ny.stillNokkel != stilt {
            stilt = ny.stillNokkel
            EtasjeStyring.felles.festStill("rundt", ny.still)
        }
    }

    /// Trykk på et hode: ett valg sendes med en gang, på duo-kort når begge er valgt. Du kan bytte til siste finger er inne.
    func pek(_ id: String) {
        guard let d = d, d.fase == "peker" else { return }
        Haptikk.trykk()
        var valg: [String] = [id]
        if d.duo {
            // Første av to – også når du bytter et par du alt har sendt
            if utkast.count != 1 { utkast = [id]; utkastPos = d.pos; return }
            if utkast[0] == id { utkast = []; return }
            valg = [utkast[0], id]
        } else {
            let naa: [String] = utkast.isEmpty ? d.mittValg : utkast
            if naa == valg { return }
        }
        utkast = valg
        utkastPos = d.pos
        let sendt: [String] = valg
        let h: [String: Any] = ["handling": "pek-paa", "ider": sendt]
        Task {
            let ok = await kobling.gjor(h, ellers: "pek-paa")
            if !ok {
                Haptikk.melding(.error)
                if utkast == sendt { utkast = [] }
            }
        }
    }

    /// Lekens egne knapper går rett til rommet. Stua og Mer er rommets knapper.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        switch g {
        case "pek-tell-ferdig": h = ["handling": g]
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
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            switch d.fase {
                            case "peker":
                                kortet(d, liten: false)
                                peker(d)
                            case "hendelse":
                                kortet(d, liten: false)
                                videre(d)
                            default:
                                kortet(d, liten: true)
                                vinner(d)
                                if d.fase == "forsvar" { forsvar(d) }
                                pekeliste(d)
                                videre(d)
                            }
                        }.padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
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
    private func kortet(_ d: PekData, liten: Bool) -> some View {
        let storrelse: CGFloat = liten ? 18 : (d.tekst.count > 70 ? 24 : 30)
        return VStack(alignment: .leading, spacing: 8) {
            if !d.vriNavn.isEmpty {
                Text(d.vriNavn.uppercased()).font(.archivo(12, vekt: 900)).padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(oransje)).foregroundColor(morkBlekk)
            }
            if !d.pre.isEmpty { Text(d.pre).font(.archivo(liten ? 13 : 15, vekt: 700)).opacity(0.6) }
            Text(d.tekst).font(.archivo(storrelse, vekt: 900)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            if !d.vriTekst.isEmpty && !liten { Text(d.vriTekst).font(.archivo(14, vekt: 500)).opacity(0.75).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(liten ? 14 : 18).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(kort))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(blekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.black).offset(x: 5, y: 5))
    }

    // Pekingen: hodene i et rutenett – trykk på den (eller de to) du peker på. Ingen andre ser valget.
    @ViewBuilder private func peker(_ d: PekData) -> some View {
        let valgt: [String] = m.utkast.isEmpty ? d.mittValg : m.utkast
        let mange: Bool = d.kandidater.count > 9
        let px: CGFloat = mange ? 52 : (d.kandidater.count > 6 ? 62 : 76)
        let kolonner: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 8), count: mange ? 4 : 3)
        Text(d.hint).font(.archivo(11, vekt: 800)).tracking(0.6).opacity(0.65).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
        LazyVGrid(columns: kolonner, spacing: 10) {
            ForEach(d.kandidater) { p in hode(p, px, paa: valgt.contains(p.id)) }
        }
        if !d.avslor.isEmpty {
            Button(action: { m.trykk("pek-tell-ferdig") }) { Text(d.avslor).font(.archivo(14, vekt: 700)).underline().padding(.vertical, 4) }
                .buttonStyle(.plain).opacity(0.8).accessibilityIdentifier("pek-avslor")
        }
        status(d)
    }

    // Ett hode å peke på: valgt = oransje, løftet, med 👉
    private func hode(_ p: PekSpiller, _ px: CGFloat, paa: Bool) -> some View {
        Button(action: { m.pek(p.id) }) {
            VStack(spacing: 6) {
                Figur(p.png, px)
                Text(p.navn).font(.archivo(13, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(.top, 10).padding(.bottom, 8).padding(.horizontal, 4).frame(maxWidth: .infinity)
            .foregroundColor(paa ? morkBlekk : blekk)
            .background(ZStack {
                if paa { RoundedRectangle(cornerRadius: 16).fill(morkBlekk).offset(x: 4, y: 4) }
                RoundedRectangle(cornerRadius: 16).fill(paa ? oransje : kort)
                RoundedRectangle(cornerRadius: 16).stroke(paa ? morkBlekk : blekk, lineWidth: paa ? 3 : 2.5)
            })
            .overlay(alignment: .topLeading) {
                if paa { Text("👉").font(.system(size: 26)).offset(x: -8, y: 18) }
            }
            .offset(y: paa ? -4 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: paa)
        }
        .buttonStyle(.plain).accessibilityIdentifier("pek-" + p.id)
    }

    // «2 AV 4 HAR PEKT» med hodene: de som har pekt er tydelige, resten dempet (aldri hvem de pekte på)
    private func status(_ d: PekData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Rectangle().fill(blekk).frame(height: 2)
            Text(d.status).font(.archivo(12, vekt: 900))
            LazyVGrid(columns: benkKolonner(32), alignment: .leading, spacing: 6) {   // bryter linje med mange spillere
                ForEach(d.spillere) { p in
                    let har: Bool = d.harPekt.contains(p.id)
                    Figur(p.png, 32).background(Circle().fill(har ? mint : Color.clear)).opacity(har ? 1 : 0.35)
                }
            }
        }
        .padding(.top, 6)
    }

    // Avsløringen: den (eller de) med flest fingre stort, antall fingre i merket, og hva det koster
    private func vinner(_ d: PekData) -> some View {
        let bakgrunn: Color = d.fase == "forsvar" ? gul : (d.drikk ? oransje : mint)
        let px: CGFloat = d.topp.count == 1 ? 104 : 64
        return VStack(spacing: 6) {
            if !d.topp.isEmpty {
                Hodestabel(antall: d.topp.count, maks: 4, storrelse: px, avstand: -10) { i in Figur(d.topp[i].png, px) }
                    .overlay(alignment: .topTrailing) {
                        Text("\(d.tall)").font(.archivo(22, vekt: 900)).frame(width: 44, height: 44)
                            .background(Circle().fill(lys)).overlay(Circle().stroke(morkBlekk, lineWidth: 3))
                            .offset(x: 26, y: -2)
                    }
            }
            Text(d.tittel.uppercased()).font(.archivo(24, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if !d.linje.isEmpty {
                Text(d.linje).font(.archivo(14, vekt: 700)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 14).frame(maxWidth: .infinity)
        .foregroundColor(morkBlekk)
        .background(ZStack {
            RoundedRectangle(cornerRadius: 20).fill(morkBlekk).offset(x: 4, y: 4)
            RoundedRectangle(cornerRadius: 20).fill(bakgrunn)
            RoundedRectangle(cornerRadius: 20).stroke(morkBlekk, lineWidth: 3)
        })
    }

    // Forsvarstalen: leseren eller verten avgjør når talen er holdt (ingen klokke på skjermen)
    @ViewBuilder private func forsvar(_ d: PekData) -> some View {
        Text(d.forsvarTekst).font(.archivo(15, vekt: 600)).opacity(0.85).fixedSize(horizontal: false, vertical: true)
        if d.kan {
            HStack(spacing: 10) {
                stor(d.slapp, farge: mint) { m.trykk("pek-forsvar", ["slapp": "1"]) }
                stor(d.drikkKnapp, farge: oransje) { m.trykk("pek-forsvar", ["slapp": "0"]) }
            }
        } else if !d.forsvarVent.isEmpty {
            Text(d.forsvarVent).font(.archivo(15, vekt: 500)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
        }
    }

    // Hvem pekte på hvem: én rad per spiller (din egen uthevet), så de andre som fikk fingre
    private func pekeliste(_ d: PekData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(d.rader) { rad in pekerad(rad) }
            if !d.andre.isEmpty {
                Text(d.andre.uppercased()).font(.archivo(11, vekt: 800)).tracking(0.6).opacity(0.65).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center).padding(.top, 4)
            }
            if !d.merk.isEmpty {
                Text(d.merk).font(.archivo(14, vekt: 700)).foregroundColor(rust).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func pekerad(_ rad: PekRad) -> some View {
        let uthevet: Bool = rad.fra.meg
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Figur(rad.fra.png, 32)
                Text(rad.fra.navn).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                Text("👉").font(.system(size: 18))
                HStack(spacing: 2) { ForEach(rad.til) { p in Figur(p.png, 32) } }
                Text(rad.tilNavn).font(.archivo(14, vekt: 700)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            if !rad.merke.isEmpty {
                Text(rad.merke.uppercased()).font(.archivo(11, vekt: 900)).padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(morkBlekk)).foregroundColor(lys).padding(.leading, 40)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundColor(uthevet ? morkBlekk : blekk)
        .background(RoundedRectangle(cornerRadius: 20).fill(uthevet ? gul : kort))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(uthevet ? morkBlekk : blekk, lineWidth: 2))
    }

    // «Neste kort» for den som kan gå videre – ellers hvem vi venter på
    @ViewBuilder private func videre(_ d: PekData) -> some View {
        if !d.videre.isEmpty { stor(d.videre) { m.trykk("neste", ["pos": String(d.pos)]) } }
        else if !d.vent.isEmpty { Text(d.vent).font(.archivo(15, vekt: 500)).opacity(0.75) }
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
