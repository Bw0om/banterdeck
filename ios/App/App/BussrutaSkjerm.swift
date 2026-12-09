import SwiftUI
import UIKit
import WebKit

/// Bussruta som native skjerm: billetten (fire spørsmål med store knapper), pyramiden som snus av seg selv,
/// og bussen som kjører ett stopp per trygt kort.
/// Fase 3: skjermen leser rommet selv (LekKobling/RomKlient), regner ut tekstene som rom.js brData gjør, og sender svarene
/// på billetten og «Snu» på bussen rett til rommet. Nettsiden snur fortsatt pyramiden (brDriv) og har lyden og sluttknappen.
/// Med eldre rom.js (eller før rommet er hentet) brukes skjermen nettsiden sendte, som før.
struct BrKort: Identifiable { let id: Int; let v: String; let f: String; let rod: Bool; let snudd: Bool; let naa: Bool }
struct BrKnapp: Identifiable { let id: String; let tekst: String; let stil: String }

struct BrData {
    let fase: Int, ferdig: Bool, tittel: String, chip: String, minTur: Bool
    let linje: [String], naa: Double
    let sporsmal: String, hand: [BrKort], svar: [String: Any], knapper: [BrKnapp], vent: String
    let pyr: [[BrKort]], treff: String, etikett: String
    let hjelp: String, maal: Int, rekke: Int, buss: [String: Any], kjor: String
    let slutt: [[String: Any]], stua: String, mer: String

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func kort(_ l: Any?) -> [BrKort] {
            (l as? [[String: Any]] ?? []).enumerated().map { i, k in
                BrKort(id: i, v: k["v"] as? String ?? "", f: k["f"] as? String ?? "", rod: k["rod"] as? Bool ?? false, snudd: k["snudd"] as? Bool ?? true, naa: k["naa"] as? Bool ?? false)
            }
        }
        fase = (d["fase"] as? NSNumber)?.intValue ?? 1; ferdig = d["ferdig"] as? Bool ?? false; tittel = s("tittel"); chip = s("chip"); minTur = d["minTur"] as? Bool ?? false
        linje = d["linje"] as? [String] ?? []; naa = (d["naa"] as? NSNumber)?.doubleValue ?? 0
        sporsmal = s("sporsmal"); hand = kort(d["hand"]); svar = d["svar"] as? [String: Any] ?? [:]
        knapper = (d["knapper"] as? [[String: Any]] ?? []).map { BrKnapp(id: $0["v"] as? String ?? "", tekst: $0["tekst"] as? String ?? "", stil: $0["stil"] as? String ?? "") }
        vent = s("vent")
        pyr = (d["pyr"] as? [[[String: Any]]] ?? []).map { kort($0) }; treff = s("treff"); etikett = s("etikett")
        hjelp = s("hjelp"); maal = (d["maal"] as? NSNumber)?.intValue ?? 5; rekke = (d["rekke"] as? NSNumber)?.intValue ?? 0; buss = d["buss"] as? [String: Any] ?? [:]; kjor = s("kjor")
        slutt = d["slutt"] as? [[String: Any]] ?? []; stua = d["stua"] as? String ?? "Stua"; mer = d["mer"] as? String ?? "Mer"
    }
}

extension BrData {
    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Bussruta (nyeVisning i rom.ts).
    /// Samme utregning som brData i rom.js. `sist` er det nettsiden sendte sist (sluttknappen).
    /// Ingenting hvis rommet ikke viser Bussruta.
    static func fraRom(_ t: RomTilstand, sist: [String: Any]) -> [String: Any]? {
        guard let s = t.spill, s["type"]?.tekst == "bussruta" else { return nil }
        let en = t.lang == "en"
        func T(_ no: String, _ eng: String) -> String { en ? eng : no }
        let meg = t.meg ?? "", vert = t.jegErVert
        func navn(_ id: String?) -> String { t.spiller(id)?.navn ?? "?" }
        func duNavn(_ id: String?) -> String { id == meg ? T("Du", "You") : navn(id) }
        func tall(_ k: String) -> Int { Int(s[k]?.tall ?? 0) }
        /// Et kort med forsiden opp – eller baksiden når det ikke finnes ennå
        func kortet(_ k: JSONVerdi?) -> [String: Any] {
            var x: [String: Any] = [:]
            if let k, let v = k["v"]?.tall, let f = k["f"]?.tekst {
                x["v"] = kortVerdi(Int(v), en: en); x["f"] = f; x["rod"] = rodFarge(f); x["snudd"] = true
            } else {
                x["v"] = ""; x["f"] = ""; x["rod"] = false; x["snudd"] = false
            }
            return x
        }
        func hand(_ id: String?) -> [[String: Any]] {
            guard let id else { return [] }
            return (s["hender"]?[id]?.liste ?? []).map { kortet($0) }
        }

        let fase = tall("fase"), ferdig: Bool = s["ferdig"]?.bool ?? false
        let aktiv: String? = s["aktiv"]?.tekst
        let jeg: Bool = aktiv != nil && aktiv == meg
        let maal: Int = s["maal"]?.tall.map { Int($0) } ?? 5
        let rekke = tall("bussRekke")

        var d: [String: Any] = [:]
        d["fase"] = NSNumber(value: fase); d["ferdig"] = ferdig; d["tittel"] = T("Bussruta", "Ride the bus"); d["naa"] = NSNumber(value: t.naa)
        d["linje"] = [T("Billetten", "The ticket"), T("Pyramiden", "The pyramid"), T("Bussen", "The bus")]
        d["maal"] = NSNumber(value: maal); d["rekke"] = NSNumber(value: rekke)
        d["stua"] = T("Stua", "Lounge"); d["mer"] = T("Mer", "More")

        if fase == 1 {
            let steg = tall("steg")
            d["chip"] = jeg ? T("Din tur · kort ", "Your turn · card ") + "\(steg + 1)" : navn(aktiv) + T(" svarer", " is answering")
            d["minTur"] = jeg
            var sporsmal: String = s["sporsmal"]?.tekst ?? ""
            if sporsmal.isEmpty, let o = s["sporsmal"] { sporsmal = o[en ? "en" : "no"]?.tekst ?? "" }
            d["sporsmal"] = sporsmal; d["hand"] = hand(aktiv)
            if let sv = s["sistSvar"], sv.objekt != nil {
                let ok: Bool = sv["ok"]?.bool ?? false
                let n = Int(sv["n"]?.tall ?? 0)
                var x: [String: Any] = [:]
                x["ok"] = ok
                x["tittel"] = duNavn(sv["id"]?.tekst) + ": " + (ok ? T("riktig!", "right!") : T("feil!", "wrong!"))
                x["tekst"] = (ok ? T("Del ut ", "Hand out ") : T("Drikk ", "Drink ")) + "\(n)."
                d["svar"] = x
            }
            if jeg || vert {
                let valg: [[(String, String, String)]] = [
                    [("rod", T("Rød", "Red"), "rosa"), ("svart", T("Svart", "Black"), "svart")],
                    [("over", T("Over", "Higher"), "mint"), ("under", T("Under", "Lower"), "rosa")],
                    [("inn", T("Innenfor", "Inside"), "gul"), ("ut", T("Utenfor", "Outside"), "hvit")],
                    [("♥", "♥", "hvit rod"), ("♦", "♦", "hvit rod"), ("♠", "♠", "hvit"), ("♣", "♣", "hvit")]
                ]
                var knapper: [[String: Any]] = []
                if steg >= 0 && steg < valg.count {
                    for v in valg[steg] { var k: [String: Any] = [:]; k["v"] = v.0; k["tekst"] = v.1; k["stil"] = v.2; knapper.append(k) }
                }
                d["knapper"] = knapper
            } else {
                d["vent"] = T("Vent på ", "Wait for ") + navn(aktiv) + "."
            }
        } else if fase == 2 {
            let pyrPos = tall("pyrPos")
            d["chip"] = pyrPos < 15 ? T("Pyramiden snus", "The pyramid flips") : T("Bussen kommer …", "The bus is coming …")
            let rader: [(Int, Int)] = [(0, 5), (5, 9), (9, 12), (12, 14), (14, 15)]
            var pyr: [[[String: Any]]] = []
            for r in rader {
                var rad: [[String: Any]] = []
                for i in r.0..<r.1 {
                    var k = kortet(i < pyrPos ? s["pyr"]?[i] : nil)
                    k["naa"] = i == pyrPos - 1
                    rad.append(k)
                }
                pyr.append(rad)
            }
            d["pyr"] = pyr
            if let tr = s["treff"], Int(tr["pos"]?.tall ?? -1) == pyrPos - 1 {
                let ider: [String] = (tr["ider"]?.liste ?? []).compactMap { $0.tekst }
                if !ider.isEmpty {
                    d["treff"] = ider.contains(meg) ? T("Du har den!", "You have it!") : ider.map { navn($0) }.joined(separator: ", ") + T(" har den!", " have it!")
                }
            }
            let min = hand(meg)
            d["etikett"] = T("Din hånd", "Your hand") + (min.isEmpty ? " · " + T("tom – fint!", "empty – nice!") : "")
            d["hand"] = min
        } else {
            let buss: String? = s["buss"]?.tekst
            let sjafor: Bool = buss != nil && buss == meg
            let chip: String
            if ferdig { chip = T("Bussen er i mål!", "The bus made it!") }
            else if sjafor { chip = T("Du kjører bussen!", "You’re riding the bus!") }
            else { chip = navn(buss) + T(" kjører bussen", " rides the bus") }
            d["chip"] = chip; d["minTur"] = sjafor && !ferdig
            d["hjelp"] = T("Fem kort uten bildekort eller ess. Bildekort eller ess = drikk og tilbake til start.", "Five cards without a face card or ace. Face card or ace = drink and back to the start.")
            if let bs = s["bussSist"], bs.objekt != nil {
                let straff = Int(bs["straff"]?.tall ?? 0)
                var x: [String: Any] = [:]
                x["ok"] = straff == 0; x["kort"] = kortet(bs["k"])
                x["tittel"] = straff > 0 ? T("Au! Drikk ", "Ouch! Drink ") + "\(straff)" : T("Trygt!", "Safe!")
                let tekst: String
                if straff > 0 { tekst = T("Tilbake til start.", "Back to the start.") }
                else if ferdig { tekst = T("Bussen er fri.", "The bus is free.") }
                else { tekst = "\(maal - rekke)" + T(" stopp igjen.", " stops to go.") }
                x["tekst"] = tekst
                d["buss"] = x
            }
            if !ferdig {
                if sjafor || vert { d["kjor"] = T("Snu", "Flip") } else { d["vent"] = navn(buss) + T(" snur kortene.", " flips the cards.") }
            }
        }
        // Sluttknappen («Spill igjen») lager nettsiden
        if ferdig, (sist["ferdig"] as? Bool) == true, let slutt = sist["slutt"] { d["slutt"] = slutt }
        return d
    }
}

@MainActor
@Observable
final class BrModell {
    var d: BrData? = nil
    let blokker = KortModell()
    private let kobling = LekKobling("br")
    /// Det nettsiden sendte sist – reserven til rommet er hentet, og kilden til sluttknappen
    @ObservationIgnored private var sist: [String: Any] = [:]
    /// Klokka nettsiden drev (brDriv): pyramiden snus av seg selv, og når den er snudd, kommer bussen
    private let klokke = LekKlokke()
    /// Når denne telefonen sist ba om et kort (telefonens klokke, ms) – 0 utenom pyramiden
    @ObservationIgnored private var sistDriv: Double = 0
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
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); klokke.stopp(); sistDriv = 0; d = nil; sist = [:] }

    /// Rommet når det er hentet og viser Bussruta – ellers skjermen nettsiden sendte
    private func bygg() {
        var dict: [String: Any]? = nil
        if let t = kobling.tilstand("bussruta") {
            klokke.start(hvert: 1) { [weak self] in self?.tikk() }
            dict = BrData.fraRom(t, sist: sist)
        }
        if dict == nil, !sist.isEmpty { dict = sist }
        guard let dict else { return }
        let ny = BrData(dict)
        blokker.sett(["blokker": ny.slutt, "naa": dict["naa"] ?? 0])
        d = ny
    }

    /// Pyramiden (fase 2): ett kort hvert tredje sekund – verten først, de andre halvannet sekund etter.
    /// Serveren holder takten selv, så det gjør ingenting om flere telefoner spør.
    private func tikk() {
        guard let t = kobling.tilstand("bussruta"), let s = t.spill, Int(s["fase"]?.tall ?? 0) == 2 else { sistDriv = 0; return }
        let naa: Double = Date().timeIntervalSince1970 * 1000
        if sistDriv == 0 { sistDriv = naa; return }
        let vent: Double = t.jegErVert ? 0 : 1500
        guard naa - sistDriv >= 3000 + vent else { return }
        sistDriv = naa
        let pos: Int = Int(s["pyrPos"]?.tall ?? 0)
        let handling: [String: Any] = pos < 15 ? ["handling": "br-snu", "pos": pos] : ["handling": "br-buss"]
        Task { _ = try? await kobling.rom.gjor(handling) }
    }

    /// Svarene på billetten, «Snu» på bussen og «Spill igjen» går rett til rommet. Stua, Mer og rommets sluttvalg eier nettsiden.
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        let h: [String: Any]
        if g == "br-svar", let v = attrs["v"] { h = ["handling": g, "v": v] }
        else if g == "br-kjor" { h = ["handling": g] }
        else if let s = sluttHandling(g) { h = s }
        else { kobling.trykkNett(g, attrs); return }
        Task {
            let ok = await kobling.gjor(h, ellers: g, attrs)
            if !ok { Haptikk.melding(.error) }
        }
    }
}

struct BussrutaSkjerm: View {
    var m: BrModell
    private var kort: Color { Tema.kort }
    private let asfalt = Color(red: 0.227, green: 0.224, blue: 0.251)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    topp(d)
                    VStack(alignment: .leading, spacing: 12) {
                            linje(d)
                            switch d.fase {
                            case 1: billetten(d)
                            case 2: pyramiden(d)
                            default: bussen(d)
                            }
                            if d.ferdig { BlokkListe(m: m.blokker) }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 16).padding(.bottom, 12)
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func topp(_ d: BrData) -> some View {
        Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.minTur, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
    }

    /// Ruta: Billetten → Pyramiden → Bussen
    private func linje(_ d: BrData) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(d.linje.enumerated()), id: \.offset) { i, t in
                let ferdig = i + 1 < d.fase, naa = i + 1 == d.fase
                VStack(spacing: 4) {
                    Circle().fill(ferdig ? mint : naa ? gul : kort).overlay(Circle().stroke(blekk, lineWidth: 2.5)).frame(width: 18, height: 18)
                    Text(t).font(.archivo(12, vekt: naa ? 900 : 700)).opacity(naa ? 1 : 0.6)
                }.frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
        .background(Rectangle().fill(blekk.opacity(0.25)).frame(height: 2).offset(y: -10))
    }

    /// Et spillkort: hvitt med verdi og farge, eller rød bakside
    private func spillkort(_ k: BrKort, w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            if k.snudd {
                RoundedRectangle(cornerRadius: w * 0.12).fill(Color.white)
                VStack(spacing: 2) {
                    Text(k.v).font(.system(size: w * 0.4, weight: .black))
                    Text(k.f).font(.system(size: w * 0.42, weight: .black))
                }.foregroundColor(k.rod ? kortRod : morkBlekk)
            } else {
                RoundedRectangle(cornerRadius: w * 0.12).fill(kortRod)
                RoundedRectangle(cornerRadius: w * 0.12).stroke(Color.white.opacity(0.5), lineWidth: 1.5).padding(4)
            }
            RoundedRectangle(cornerRadius: w * 0.12).stroke(morkBlekk, lineWidth: 2.5)
            if k.naa { RoundedRectangle(cornerRadius: w * 0.12).stroke(gul, lineWidth: 3).padding(-3) }
        }
        .frame(width: w, height: h)
        .rotation3DEffect(.degrees(k.snudd ? 0 : 180), axis: (x: 0, y: 1, z: 0))
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: k.snudd)
    }

    /// Vifta: kortene til den som svarer
    private func vifte(_ hand: [BrKort], w: CGFloat, h: CGFloat) -> some View {
        let n = hand.count
        return ZStack {
            ForEach(hand) { k in
                let i = Double(k.id) - Double(n - 1) / 2
                spillkort(k, w: w, h: h).rotationEffect(.degrees(i * 7), anchor: .bottom).offset(x: CGFloat(i) * (w * 0.78))
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity).frame(height: h + 16)
    }

    /// Svaret: riktig/feil-lappen
    @ViewBuilder private func svarLapp(_ sv: [String: Any]) -> some View {
        if let t = sv["tittel"] as? String, !t.isEmpty {
            let ok = sv["ok"] as? Bool ?? false
            HStack(spacing: 10) {
                if let k = sv["kort"] as? [String: Any] {
                    spillkort(BrKort(id: 0, v: k["v"] as? String ?? "", f: k["f"] as? String ?? "", rod: k["rod"] as? Bool ?? false, snudd: true, naa: false), w: 36, h: 50)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).font(.archivo(16, vekt: 900))
                    if let u = sv["tekst"] as? String, !u.isEmpty { Text(u).font(.archivo(13, vekt: 600)).opacity(0.8) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).padding(.vertical, 10).foregroundColor(morkBlekk)
            .background(RoundedRectangle(cornerRadius: 10).fill(ok ? mint : Color(red: 1, green: 0.85, blue: 0.8)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 4, y: 4))
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Fase 1 – billetten: spørsmålet, vifta, og de store knappene
    @ViewBuilder private func billetten(_ d: BrData) -> some View {
        Text(d.sporsmal).font(.archivo(22, vekt: 900)).fixedSize(horizontal: false, vertical: true)
        vifte(d.hand, w: 72, h: 100)
        svarLapp(d.svar)
        if d.knapper.isEmpty {
            Text(d.vent).font(.archivo(14, vekt: 600)).opacity(0.7)
        } else {
            let fire = d.knapper.count == 4
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: fire ? 4 : 2), spacing: 10) {
                ForEach(d.knapper) { k in
                    Button(action: { m.trykk("br-svar", ["v": k.id]) }) {
                        Text(k.tekst.uppercased()).font(.archivo(fire ? 30 : 24, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity).frame(minHeight: 96)
                            .foregroundColor(k.stil == "svart" ? lys : k.stil.contains("rod") ? kortRod : morkBlekk)
                            .background(RoundedRectangle(cornerRadius: 10).fill(k.stil == "svart" ? morkBlekk : k.stil == "rosa" ? rosa : k.stil == "mint" ? mint : k.stil == "gul" ? gul : Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 4))
                            .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 5, y: 5))
                    }.buttonStyle(.plain)
                }
            }.padding(.trailing, 5).padding(.bottom, 5)
        }
    }

    // MARK: Fase 2 – pyramiden snus nedenfra, treffene, og hånda di
    @ViewBuilder private func pyramiden(_ d: BrData) -> some View {
        VStack(spacing: 6) {
            ForEach(Array(d.pyr.enumerated().reversed()), id: \.offset) { _, rad in
                HStack(spacing: 6) { ForEach(rad) { k in spillkort(k, w: 44, h: 62) } }
            }
        }.frame(maxWidth: .infinity)
        if !d.treff.isEmpty { svarLapp(["tittel": d.treff, "ok": true]) }
        Text(d.etikett.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
        if !d.hand.isEmpty { vifte(d.hand, w: 48, h: 68) }
    }

    // MARK: Fase 3 – veien, stoppene og bussen
    @ViewBuilder private func bussen(_ d: BrData) -> some View {
        Text(d.hjelp).font(.archivo(14, vekt: 600)).opacity(0.75).fixedSize(horizontal: false, vertical: true)
        GeometryReader { g in
            let steg = (g.size.width - 90) / CGFloat(max(1, d.maal))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 12).fill(asfalt)
                RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3)
                // midtstripen
                HStack(spacing: 10) { ForEach(0..<12, id: \.self) { _ in Rectangle().fill(gul.opacity(0.8)).frame(width: 18, height: 3) } }.padding(.leading, 12).offset(y: 22)
                // stoppene
                ForEach(0...d.maal, id: \.self) { j in
                    Circle().fill(j <= d.rekke ? mint : lys.opacity(0.3)).overlay(Circle().stroke(morkBlekk, lineWidth: 2)).frame(width: 14, height: 14)
                        .offset(x: 20 + CGFloat(j) * steg, y: 40)
                }
                buss().offset(x: 6 + CGFloat(d.rekke) * steg, y: -8)
                    .animation(.spring(response: 0.6, dampingFraction: 0.75), value: d.rekke)
            }
        }
        .frame(height: 110)
        svarLapp(d.buss)
        if !d.kjor.isEmpty {
            Button(action: { m.trykk("br-kjor") }) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).fill(kortRod).frame(width: 34, height: 46).offset(x: 4, y: -4)
                        RoundedRectangle(cornerRadius: 6).fill(kortRod).frame(width: 34, height: 46).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 2.5))
                    }
                    Text(d.kjor.uppercased()).font(.archivo(20, vekt: 900))
                }
                .frame(maxWidth: .infinity).frame(height: 68).foregroundColor(morkBlekk)
                .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
            }.buttonStyle(.plain)
        } else if !d.vent.isEmpty && !d.ferdig {
            Text(d.vent).font(.archivo(14, vekt: 600)).opacity(0.7)
        }
    }

    /// Bussen: en liten gul buss med vinduer og hjul
    private func buss() -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8).fill(gul).frame(width: 64, height: 34).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2.5))
            HStack(spacing: 4) { ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: 2).fill(Color(red: 0.49, green: 0.78, blue: 1)).frame(width: 12, height: 11) } }.offset(y: -5)
            HStack(spacing: 28) { Circle().fill(morkBlekk).frame(width: 12, height: 12); Circle().fill(morkBlekk).frame(width: 12, height: 12) }.offset(y: 17)
        }
        .frame(width: 70, height: 50)
    }
}
