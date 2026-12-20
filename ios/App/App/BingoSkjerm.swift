import SwiftUI
import UIKit
import WebKit

/// Drikke-bingo som native skjerm. Verten huker av tiår og sjanger, appen spiller Apples smakebit av én og én sang
/// (Smakebit i GjettAaretSkjerm.swift) og sier aldri hva som spilles. Du krysser av selv og leverer rekke eller bingo:
/// først da sjekker rommet kryssene (rom.ts bingoHandling). En godkjent rekke får strek, fullt og riktig brett er BINGO.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut rekkene som rom.js bgData gjør, og sender klattene
/// og «Bytt brett» rett til rommet. Nettsiden har fortsatt sluttknappen. Med eldre rom.js (eller før rommet er hentet)
/// brukes skjermen nettsiden sendte, som før.
struct BgRute: Identifiable { let id: Int; let tittel: String; let under: String; let merket: Bool }
struct BgLinje: Identifiable { let id: Int; let a: Int; let z: Int }
struct BgKat: Identifiable { let id: String; let navn: String; let gruppe: String; let n: Int; let paa: Bool; let farge: Int }

struct BgData {
    let ferdig: Bool, tittel: String, chip: String, naa: Double
    let ruter: [BgRute], linjer: [BgLinje], rekkeSiden: Double, rekke: String, rekkeUnder: String
    let jegBingo: Bool, domRett: Bool, domTekst: String, bytt: String, spotify: String, spotifyTekst: String
    let slutt: [[String: Any]], stua: String, mer: String
    /// «klar» = verten velger kategorier, ellers spilles det
    let fase: String, erVert: Bool, kategorier: [BgKat], info: String, tiar: String, sjanger: String, pott: String, nullstill: String, start: String, kanStarte: Bool, velger: String, valgt: String
    /// Sangen som spilles («Sang 3» · «av 25»), og det verten styrer
    let sang: String, av: String, spiller: Bool, neste: String, igjen: String, alleSpilt: String, tips: String
    /// Innlevering: knappene, om jeg har noe å levere, ventetiden etter juks, og dommen (0 = godkjent, 1 = jeg ble tatt, 2 = en annen)
    let leverRekke: String, leverBingo: String, harRekke: Bool, fullt: Bool, vent: String, bekreft: String, dommen: String, domUnder: String, domFarge: Int

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        ferdig = d["ferdig"] as? Bool ?? false; tittel = s("tittel"); chip = s("chip"); naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        ruter = (d["ruter"] as? [[String: Any]] ?? []).enumerated().map { i, r in BgRute(id: i, tittel: r["tittel"] as? String ?? "", under: r["under"] as? String ?? "", merket: r["merket"] as? Bool ?? false) }
        linjer = (d["linjer"] as? [[String: Any]] ?? []).enumerated().map { i, l in BgLinje(id: (l["k"] as? NSNumber)?.intValue ?? i, a: (l["a"] as? NSNumber)?.intValue ?? 0, z: (l["z"] as? NSNumber)?.intValue ?? 0) }
        rekkeSiden = (d["rekkeSiden"] as? NSNumber)?.doubleValue ?? 99999; rekke = s("rekke"); rekkeUnder = s("rekkeUnder")
        jegBingo = d["jegBingo"] as? Bool ?? false; domRett = d["domRett"] as? Bool ?? false; domTekst = s("domTekst"); bytt = s("bytt"); spotify = s("spotify"); spotifyTekst = s("spotifyTekst")
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
        func b(_ k: String) -> Bool { d[k] as? Bool ?? false }
        fase = s("fase"); erVert = b("erVert"); info = s("info"); tiar = s("tiar"); sjanger = s("sjanger"); pott = s("pott"); nullstill = s("nullstill"); start = s("start"); kanStarte = b("kanStarte"); velger = s("velger"); valgt = s("valgt")
        kategorier = (d["kategorier"] as? [[String: Any]] ?? []).map { k in
            BgKat(id: k["id"] as? String ?? "", navn: k["navn"] as? String ?? "", gruppe: k["gruppe"] as? String ?? "", n: (k["n"] as? NSNumber)?.intValue ?? 0, paa: k["paa"] as? Bool ?? false, farge: (k["farge"] as? NSNumber)?.intValue ?? 0)
        }
        sang = s("sang"); av = s("av"); spiller = b("spiller"); neste = s("neste"); igjen = s("igjen"); alleSpilt = s("alleSpilt"); tips = s("tips")
        leverRekke = s("leverRekke"); leverBingo = s("leverBingo"); harRekke = b("harRekke"); fullt = b("fullt"); vent = s("vent"); bekreft = s("bekreft")
        dommen = s("dommen"); domUnder = s("domUnder"); domFarge = (d["domFarge"] as? NSNumber)?.intValue ?? 0
    }
}

extension BgData {
    /// De ti rekkene på brettet: fire bortover, fire nedover og to på skrå (BG_LINJER i rom.js)
    static let rekker: [[Int]] = {
        var l: [[Int]] = []
        for r in 0..<4 { l.append([r * 4, r * 4 + 1, r * 4 + 2, r * 4 + 3]); l.append([r, r + 4, r + 8, r + 12]) }
        l.append([0, 5, 10, 15]); l.append([3, 6, 9, 12])
        return l
    }()

    /// Rekkene jeg har levert og fått godkjent (nummer i `rekker`). Bare de får strek: en strek på en ulevert rekke
    /// ville røpet at kryssene stemmer.
    static func levert(_ t: RomTilstand) -> [Int] {
        var ut: [Int] = []
        for x in t.spill?["levert"]?.liste ?? [] { if let n = x.tall { ut.append(Int(n)) } }
        return ut
    }

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av bingoen (visning i rom.ts).
    /// Samme utregning som bgData i rom.js. `rekkeSiden` er millisekunder siden siste nye rekke her på telefonen,
    /// `sist` det nettsiden sendte sist (sluttknappen). Ingenting hvis rommet ikke viser bingo.
    static func fraRom(_ t: RomTilstand, sist: [String: Any], rekkeSiden: Double, naaMs: Double, visDom: Bool, bekreft: String) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "bingo" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? ""
        let ferdig: Bool = s["ferdig"]?.bool ?? false
        let merker: [Bool] = (s["mineMerker"]?.liste ?? []).map { $0.bool ?? false }
        let bingo: [String] = (s["bingo"]?.liste ?? []).compactMap { $0.tekst }
        let jegBingo: Bool = bingo.contains(meg)

        var ruter: [[String: Any]] = []
        for (i, x) in (s["mittBrett"]?.liste ?? []).enumerated() {
            var r: [String: Any] = [:]
            r["tittel"] = x[1]?.tekst ?? ""; r["under"] = x[0]?.tekst ?? ""; r["merket"] = i < merker.count && merker[i]
            ruter.append(r)
        }
        var linjer: [[String: Any]] = []
        let levert: [Int] = BgData.levert(t)
        for k in levert {
            let l = rekker[k]
            var x: [String: Any] = [:]
            x["k"] = NSNumber(value: k); x["a"] = NSNumber(value: l[0]); x["z"] = NSNumber(value: l[3])
            linjer.append(x)
        }
        var domTekst = ""
        if ferdig {
            let vinner: String = bingo.first.flatMap { t.spiller($0)?.navn } ?? "?"
            domTekst = jegBingo ? T("Alle andre drikker opp", "Everyone else finishes their drink") : "Bingo for " + vinner + T(" – drikk opp!", " – finish your drink!")
        }
        let spotify: String = ""
        let fase: String = s["fase"]?.tekst ?? "spill"
        let nr: Int = Int(s["nr"]?.tall ?? 0), antall: Int = Int(s["antall"]?.tall ?? 0)
        let vertNavn: String = t.spiller(t.vert)?.navn ?? "?"

        // Kategoriene verten huker av (bare i «klar»)
        let valgte: [String] = (s["valgte"]?.liste ?? []).compactMap { $0.tekst }
        var kategorier: [[String: Any]] = [], valgteNavn: [String] = [], teller: [String: Int] = [:]
        for k in s["kategorier"]?.liste ?? [] {
            let id: String = k["id"]?.tekst ?? "", gruppe: String = k["gruppe"]?.tekst ?? "", paa: Bool = valgte.contains(id)
            var x: [String: Any] = [:]
            x["id"] = id; x["navn"] = k["navn"]?.tekst ?? ""; x["gruppe"] = gruppe; x["paa"] = paa
            x["n"] = NSNumber(value: Int(k["n"]?.tall ?? 0)); x["farge"] = NSNumber(value: (teller[gruppe] ?? 0) % 4)
            teller[gruppe] = (teller[gruppe] ?? 0) + 1
            if paa { valgteNavn.append(k["navn"]?.tekst ?? "") }
            kategorier.append(x)
        }
        let pott: Int = Int(s["pott"]?.tall ?? 0), minst: Int = Int(s["minst"]?.tall ?? 20)

        // Hva jeg kan levere, og dommen etter siste innlevering (står til neste sang)
        var harRekke = false
        for (k, l) in rekker.enumerated() where !levert.contains(k) && l.allSatisfy({ $0 < merker.count && merker[$0] }) { harRekke = true; _ = k }
        let fullt: Bool = merker.count == 16 && !merker.contains(false)
        let vent: Int = Int(s["vent"]?.tall ?? 0)
        var dommen = "", domUnder = "", domFarge = 0
        if visDom, !ferdig, let dom = s["dom"], let hvem = dom["id"]?.tekst {
            let ok: Bool = dom["ok"]?.bool ?? false, erBingo: Bool = dom["hva"]?.tekst == "bingo", jeg: Bool = hvem == meg
            let navn: String = t.spiller(hvem)?.navn ?? "?"
            if !(ok && erBingo) {
                if jeg && ok { dommen = T("Rekke godkjent!", "Line approved!"); domUnder = T("Alle fire er spilt. Del ut 2 slurker.", "All four have been played. Hand out 2 sips.") }
                else if jeg {
                    dommen = T("Tatt på fersken!", "Caught red-handed!")
                    let falsk: String = dom["falsk"]?.tekst ?? ""
                    domUnder = (falsk.isEmpty ? "" : "«" + falsk + "» " + T("er ikke spilt. ", "has not been played. ")) + (erBingo ? T("Drikk opp.", "Finish your drink.") : T("Drikk 3 slurker.", "Drink 3 sips.")) + T(" Krysset ryker, og du må vente to sanger.", " The mark is gone, and you must wait two songs.")
                    domFarge = 1
                } else if ok { dommen = navn + T(" fikk rekke", " got a line"); domUnder = T("og deler ut 2 slurker.", "and hands out 2 sips."); domFarge = 2 }
                else { dommen = navn + T(" ble tatt!", " got caught!"); domUnder = erBingo ? T("Falsk bingo – drikk opp.", "False bingo – finish your drink.") : T("Rekka stemte ikke – 3 slurker.", "The line was wrong – 3 sips."); domFarge = 2 }
            }
        }

        var d: [String: Any] = [:]
        d["ferdig"] = ferdig; d["tittel"] = T("Drikke-bingo", "Drinking bingo"); d["chip"] = ferdig ? "Bingo!" : fase == "klar" ? T("velg sanger", "pick songs") : (s["tittel"]?.tekst ?? "")
        d["fase"] = fase; d["erVert"] = t.jegErVert; d["kategorier"] = kategorier
        d["info"] = T("Huk av det dere vil høre. Ingen valgt betyr alt.", "Tick what you want to hear. None ticked means everything.")
        d["tiar"] = T("Tiår og tema", "Decades and themes"); d["sjanger"] = T("Sjanger", "Genre")
        d["pott"] = "\(pott)" + T(" sanger i potten", " songs in the pot") + (pott < minst ? T(" · for få, huk av flere", " · too few, tick more") : "")
        d["nullstill"] = valgte.isEmpty ? "" : T("Nullstill", "Reset"); d["start"] = T("Del ut brett", "Deal the boards"); d["kanStarte"] = pott >= minst
        d["velger"] = vertNavn + T(" velger sanger", " is picking songs"); d["valgt"] = valgteNavn.isEmpty ? T("Alle sanger", "All songs") : valgteNavn.joined(separator: " · ")
        d["sang"] = nr > 0 ? T("Sang ", "Song ") + "\(nr)" : T("Snart første sang", "First song coming up"); d["av"] = nr > 0 ? T("av ", "of ") + "\(antall)" : ""; d["spiller"] = nr > 0
        d["neste"] = nr > 0 ? T("Neste sang", "Next song") : T("Spill første sang", "Play the first song"); d["igjen"] = nr > 0 ? T("Spill sangen igjen", "Play the song again") : ""
        d["alleSpilt"] = (s["slutt"]?.bool ?? false) ? T("Alle sangene er spilt. Lever det dere har!", "All the songs have been played. Hand in what you have!") : ""
        d["tips"] = nr > 0 ? "" : T("Kryss av når du kjenner igjen sangen. Appen sier aldri hva som spilles – og jukser du, merkes det først når du leverer.", "Tick a song off when you recognise it. The app never says what is playing – and if you cheat, you only find out when you hand in.")
        d["leverRekke"] = bekreft == "rekke" ? T("Levere? Trykk igjen", "Hand in? Tap again") : T("Lever rekke", "Hand in line")
        d["leverBingo"] = bekreft == "bingo" ? T("Sikker? Trykk igjen", "Sure? Tap again") : "Bingo!"
        d["harRekke"] = harRekke; d["fullt"] = fullt; d["bekreft"] = bekreft
        d["vent"] = vent <= 0 ? "" : vent == 1 ? T("Du ble tatt. Du kan levere igjen etter neste sang.", "You got caught. You can hand in again after the next song.") : T("Du ble tatt. Du kan levere igjen om to sanger.", "You got caught. You can hand in again in two songs.")
        d["dommen"] = dommen; d["domUnder"] = domUnder; d["domFarge"] = NSNumber(value: domFarge)
        // `naa` er når skjermen ble bygd: «Rekke!» går bort av seg selv fire sekunder etter rekka
        d["naa"] = NSNumber(value: naaMs)
        d["ruter"] = ruter; d["linjer"] = linjer
        d["rekkeSiden"] = NSNumber(value: rekkeSiden); d["rekke"] = ""; d["rekkeUnder"] = ""
        d["jegBingo"] = jegBingo; d["domRett"] = jegBingo; d["domTekst"] = domTekst
        d["bytt"] = !ferdig && !merker.contains(true) ? T("Bytt brett", "New board") : ""
        d["spotify"] = spotify; d["spotifyTekst"] = T("Spilleliste", "Playlist")
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")
        // Sluttknappen («Spill igjen») lager nettsiden
        if ferdig, (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        return d
    }
}

@MainActor
@Observable
final class BgModell {
    var d: BgData? = nil
    let blokker = KortModell()
    @ObservationIgnored private(set) var avvik: Double = 0
    private let kobling = LekKobling("bg")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappen
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Smakebiten av sangen som spilles: vertens telefon er høyttaleren uten TV, og alle som har slått på lyd over nett
    @ObservationIgnored private let lyd = Smakebit()
    /// Dommen etter en innlevering står til neste sang: nummeret på dommen, og sangen den kom under
    @ObservationIgnored private var domN = 0
    @ObservationIgnored private var domSang = -1
    /// Første trykk på «Lever rekke» / «Bingo!» spør «Trykk igjen» – feil innlevering koster slurker
    @ObservationIgnored private var bekreft = ""
    @ObservationIgnored private var bekreftSlipp: Task<Void, Never>? = nil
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
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); lyd.glem(); d = nil; sist = [:]; domN = 0; domSang = -1; bekreft = ""; klokkeVersjon = -1 }

    /// Rommet når det er hentet og viser bingo – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("bingo") {
            if t.versjon != klokkeVersjon {
                klokkeVersjon = t.versjon
                if t.naa > 0 { avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
            }
            let sp = t.spill
            let runde: Int = Int(sp?["runde"]?.tall ?? 1), nr: Int = Int(sp?["nr"]?.tall ?? 0), spilt: Int = Int(sp?["spilt"]?.tall ?? 0), spor: Int = Int(sp?["spor"]?.tall ?? 0)
            let ferdig: Bool = sp?["ferdig"]?.bool ?? false
            let aktiv: Bool = (sp?["fase"]?.tekst ?? "spill") == "spill" && !ferdig && nr > 0
            // Musikken: sporet kommer bare til den som er høyttaler. Over nett (Mer-menyen) henter telefonen lyden via rommet.
            let tv: Bool = !(t.raa["skjermPin"]?.tekst ?? "").isEmpty
            if Lyd.fjern && spor == 0 { lyd.oppdaterRom(sang: aktiv ? "\(runde).\(nr)" : "", nr: spilt) }
            else { lyd.oppdater(spor: aktiv && Lyd.felles(vert: t.jegErVert, tv: tv) ? spor : 0, nr: spilt) { } }
            // En ny dom vises til neste sang
            let n: Int = Int(sp?["dom"]?["n"]?.tall ?? 0)
            if n != domN { domN = n; domSang = nr }
            if !(sp?["mineMerker"]?.liste ?? []).contains(where: { $0.bool == true }) { bekreft = "" }
            dict = BgData.fraRom(t, sist: sist, rekkeSiden: 99999, naaMs: naaMs(), visDom: n > 0 && domSang == nr, bekreft: bekreft)
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = BgData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": NSNumber(value: naaMs())])
        d = ny
    }

    func naaMs() -> Double { Date().timeIntervalSince1970 * 1000 + avvik }
    /// Millisekunder siden skjermen ble bygd (servertid)
    func siden(_ d: BgData) -> Double { d.naa > 0 ? naaMs() - d.naa : 0 }

    /// Klattene, «Bytt brett» og «Spill igjen» går rett til rommet. Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        if g == "merk", let i = Int(attrs["i"] ?? "") { h = ["handling": "merk", "i": i]; bekreft = "" }
        else if g == "bg-nytt" { h = ["handling": "nytt-brett"] }
        else if g == "bg-kat" { h = ["handling": "bg-kat", "kat": attrs["kat"] ?? ""] }
        else if g == "bg-start" || g == "bg-neste" || g == "bg-spill" { h = ["handling": g] }
        else if g == "bg-lever" {
            let hva: String = attrs["hva"] ?? "rekke"
            // Første trykk spør, andre trykk leverer. Spørsmålet går bort av seg selv etter fire sekunder.
            if bekreft != hva {
                bekreft = hva; bygg()
                bekreftSlipp?.cancel()
                bekreftSlipp = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    guard let self, !Task.isCancelled, self.bekreft == hva else { return }
                    self.bekreft = ""; self.bygg()
                }
                return
            }
            bekreft = ""; bekreftSlipp?.cancel()
            h = ["handling": "bg-lever", "hva": hva]
        }
        else if let s = sluttHandling(g) { h = s }
        else { kobling.trykkNett(g, attrs); return }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
}

/// Bingoklatten: en ujevn flekk
struct Klatt: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        let n = 9
        for i in 0..<n {
            let a = Double(i) / Double(n) * .pi * 2, rad = R * (0.78 + 0.22 * (i % 2 == 0 ? 1 : 0.6))
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * rad, y: c.y + CGFloat(sin(a)) * rad)
            if i == 0 { p.move(to: pt) } else { p.addQuadCurve(to: pt, control: CGPoint(x: c.x + CGFloat(cos(a - 0.35)) * R * 1.05, y: c.y + CGFloat(sin(a - 0.35)) * R * 1.05)) }
        }
        p.closeSubpath()
        return p
    }
}

struct BingoSkjerm: View {
    var m: BgModell
    private var kort: Color { Tema.kort }
    private let tusj = Color(red: 0.55, green: 0.2, blue: 0.75)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    // Alt ligger i en rulleliste: brettet, innleveringen og vertens knapper får ikke plass på de minste telefonene
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            if d.fase == "klar" { klar(d) }
                            else {
                                if !d.ferdig { sangLinje(d) }
                                brett(d)
                                if d.ferdig {
                                    dom(d)
                                    BlokkListe(m: m.blokker)
                                } else {
                                    if !d.dommen.isEmpty { domLapp(d) }
                                    if !d.vent.isEmpty { Text(d.vent).font(.archivo(14, vekt: 700)).frame(maxWidth: .infinity, alignment: .leading) }
                                    else if !d.leverRekke.isEmpty { lever(d) }
                                    if !d.tips.isEmpty { Text(d.tips).font(.archivo(14, vekt: 600)).opacity(0.8).frame(maxWidth: .infinity, alignment: .leading) }
                                    if d.erVert { vert(d) }
                                    if !d.bytt.isEmpty {
                                        Button(action: { m.trykk("bg-nytt") }) {
                                            Text(d.bytt).font(.archivo(14, vekt: 800)).padding(.horizontal, 14).frame(height: 44)
                                                .background(RoundedRectangle(cornerRadius: 8).fill(kort)).overlay(RoundedRectangle(cornerRadius: 8).stroke(blekk, lineWidth: 2))
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }.padding(.horizontal, 16).padding(.bottom, 16)
                    }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: BgData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) }) {
            if !d.spotify.isEmpty, let u = URL(string: d.spotify) {
                Button(action: { UIApplication.shared.open(u) }) {
                    Image(systemName: "music.note.list").font(.system(size: 14, weight: .bold)).frame(width: 34, height: 34)
                        .background(Circle().fill(mint)).overlay(Circle().stroke(morkBlekk, lineWidth: 2)).foregroundColor(morkBlekk)
                }.buttonStyle(.plain)
            }
        }
    }

    // MARK: Verten velger tiår og sjanger – de andre ser hva som er valgt
    @ViewBuilder private func klar(_ d: BgData) -> some View {
        if d.erVert {
            Text(d.info).font(.archivo(14, vekt: 600)).frame(maxWidth: .infinity, alignment: .leading)
            katGruppe(d, "tiar", d.tiar)
            katGruppe(d, "sjanger", d.sjanger)
            HStack(spacing: 10) {
                Text(d.pott).font(.archivo(14, vekt: 800))
                Spacer(minLength: 0)
                if !d.nullstill.isEmpty {
                    Button(action: { m.trykk("bg-kat", ["kat": ""]) }) { Text(d.nullstill).font(.archivo(14, vekt: 800)).underline().foregroundColor(blekk).frame(minHeight: 44) }.buttonStyle(.plain)
                }
            }
            storKnapp(d.start, farge: gul) { m.trykk("bg-start") }.disabled(!d.kanStarte).opacity(d.kanStarte ? 1 : 0.45)
        } else {
            Text(d.velger.uppercased()).font(.archivo(11, vekt: 900)).tracking(0.8).opacity(0.65)
            Text(d.valgt).font(.archivo(20, vekt: 900)).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func katGruppe(_ d: BgData, _ gruppe: String, _ etikett: String) -> some View {
        let farger: [Color] = [gul, mint, Tema.rosa, Color(red: 0.486, green: 0.776, blue: 0.996)]
        return VStack(alignment: .leading, spacing: 8) {
            Text(etikett.uppercased()).font(.archivo(11, vekt: 900)).tracking(0.8).opacity(0.65)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(d.kategorier.filter { $0.gruppe == gruppe }) { c in
                    Button(action: { m.trykk("bg-kat", ["kat": c.id]) }) {
                        HStack(spacing: 6) {
                            Image(systemName: c.paa ? "checkmark.square.fill" : "square").font(.system(size: 16, weight: .bold))
                            Text(c.navn).font(.archivo(14, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                            Text("\(c.n)").font(.archivo(11, vekt: 900)).opacity(0.7)
                        }
                        .foregroundColor(c.paa ? morkBlekk : blekk).padding(.horizontal, 10).frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 8).fill(c.paa ? farger[c.farge % 4] : Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(style: StrokeStyle(lineWidth: 2.5, dash: c.paa ? [] : [5, 4])).foregroundColor(blekk))
                        .background(RoundedRectangle(cornerRadius: 8).fill(c.paa ? blekk : Color.clear).offset(x: 3, y: 3))
                        .opacity(c.paa ? 1 : 0.7)
                    }.buttonStyle(TastTrykk()).accessibilityAddTraits(c.paa ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Sangen som spilles, innleveringen og vertens knapper
    private func sangLinje(_ d: BgData) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if d.spiller { Image(systemName: "waveform").font(.system(size: 18, weight: .black)).accessibilityHidden(true) }
            Text(d.sang.uppercased()).font(.archivo(24, vekt: 900))
            Text(d.av).font(.archivo(14, vekt: 700)).opacity(0.7)
            Spacer(minLength: 0)
        }
    }

    private func lever(_ d: BgData) -> some View {
        HStack(spacing: 10) {
            storKnapp(d.leverRekke, farge: gul, liten: true) { m.trykk("bg-lever", ["hva": "rekke"]) }.disabled(!d.harRekke).opacity(d.harRekke ? 1 : 0.45)
            storKnapp(d.leverBingo, farge: kort, liten: true) { m.trykk("bg-lever", ["hva": "bingo"]) }.disabled(!d.fullt).opacity(d.fullt ? 1 : 0.45)
        }
    }

    @ViewBuilder private func vert(_ d: BgData) -> some View {
        if !d.alleSpilt.isEmpty { Text(d.alleSpilt).font(.archivo(15, vekt: 800)).frame(maxWidth: .infinity, alignment: .leading) }
        else {
            storKnapp(d.neste, farge: mint) { m.trykk("bg-neste") }
            if !d.igjen.isEmpty {
                Button(action: { m.trykk("bg-spill") }) { Text(d.igjen).font(.archivo(14, vekt: 700)).underline().opacity(0.8).frame(maxWidth: .infinity).frame(minHeight: 44) }.buttonStyle(.plain)
            }
        }
    }

    private func domLapp(_ d: BgData) -> some View {
        let farge: Color = d.domFarge == 0 ? mint : d.domFarge == 1 ? Tema.rosa : gul
        return VStack(alignment: .leading, spacing: 4) {
            Text(d.dommen.uppercased()).font(.archivo(20, vekt: 900))
            Text(d.domUnder).font(.archivo(15, vekt: 650))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 10).foregroundColor(morkBlekk)
        .background(RoundedRectangle(cornerRadius: 8).fill(farge)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 8).fill(morkBlekk).offset(x: 4, y: 4))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func storKnapp(_ t: String, farge: Color, liten: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t.uppercased()).font(.archivo(liten ? 16 : 19, vekt: 900)).foregroundColor(morkBlekk).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).frame(minHeight: liten ? 52 : 62).padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 14).fill(farge)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(TastTrykk())
    }

    // MARK: Brettet – 4 × 4 ruter, klatter, streker og Bingo!
    private func brett(_ d: BgData) -> some View {
        GeometryReader { g in
            let w = g.size.width, celle = (w - 3 * 6) / 4
            ZStack(alignment: .topLeading) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(celle), spacing: 6), count: 4), spacing: 6) {
                    ForEach(d.ruter) { r in
                        Button(action: { m.trykk("merk", ["i": String(r.id)]) }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8).fill(kort)
                                RoundedRectangle(cornerRadius: 8).stroke(blekk, lineWidth: 2)
                                if r.merket {
                                    Klatt().fill(tusj.opacity(0.8)).frame(width: celle * 0.86, height: celle * 0.86)
                                        .rotationEffect(.degrees(Double((r.id * 47) % 50 - 25)))
                                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                                }
                                VStack(spacing: 2) {
                                    Text(r.tittel).font(.archivo(r.tittel.count > 18 ? 9 : 11, vekt: 900)).multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.6)
                                    Text(r.under).font(.archivo(9, vekt: 600)).opacity(0.7).lineLimit(2).minimumScaleFactor(0.6)
                                }.padding(5).foregroundColor(r.merket ? .white : blekk)
                            }
                            .frame(width: celle, height: celle)
                            .animation(.spring(response: 0.35, dampingFraction: 0.55), value: r.merket)
                        }.buttonStyle(.plain).disabled(d.ferdig)
                    }
                }
                // strekene for fulle rekker
                if !(d.ferdig && d.jegBingo) {
                    ForEach(d.linjer) { l in
                        let steg = celle + 6
                        let ax = CGFloat(l.a % 4) * steg + celle / 2, ay = CGFloat(l.a / 4) * steg + celle / 2
                        let zx = CGFloat(l.z % 4) * steg + celle / 2, zy = CGFloat(l.z / 4) * steg + celle / 2
                        Path { p in p.move(to: CGPoint(x: ax, y: ay)); p.addLine(to: CGPoint(x: zx, y: zy)) }
                            .stroke(oransje, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .transition(.opacity)
                    }
                }
                if d.ferdig && d.jegBingo {
                    Text("Bingo!").font(.archivo(56, vekt: 900)).foregroundColor(gul).shadow(color: morkBlekk, radius: 0, x: 4, y: 4)
                        .rotationEffect(.degrees(-8)).frame(width: w, height: w)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func dom(_ d: BgData) -> some View {
        Text(d.domTekst).font(.archivo(20, vekt: 900)).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(16)
            .foregroundColor(morkBlekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(d.domRett ? mint : oransje))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
    }
}
