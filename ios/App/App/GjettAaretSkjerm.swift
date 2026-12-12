import SwiftUI
import UIKit
import WebKit
import AVFoundation

/// Gjett året som native skjerm: verten trykker «Spill sangen», plata snurrer, og alle – verten også – velger et
/// årstall og låser det. Fasiten stemples, og alle lander på tidslinja der de gjettet.
/// Skjermen leser rommet selv (LekKobling/RomKlient) og sender alt rett dit. Lyden er Apples smakebit på 30 sekunder:
/// den spilles av TV-en når en er koblet til, ellers av vertens telefon (Smakebit nederst i fila).
struct GyFolk: Identifiable { let id: String; let navn: String; let png: String; let laast: Bool }
struct GyRad: Identifiable { let id: String; let png: String; let tekst: String; let utfall: String; let treff: Bool; let aar: Int? }
struct GyFasit { let aar: Int; let tittel: String; let artist: String; let info: String; let url: String }
struct GyPlass: Identifiable { let id: String; let navn: String; let png: String; let sum: Int; let treff: Int }

struct GyData {
    var en = false
    var fase = "lytt", sang = "", spilt = 0, fra = 1950, til = 2026, vert = false, siste = false
    var tittel = "", chip = "", gul = false, vertNavn = ""
    var folk: [GyFolk] = [], status = "", mitt: Int? = nil
    var fasit: GyFasit? = nil, rader: [GyRad] = [], tavle: [GyPlass] = []
    /// Sporet hos Apple, og om denne telefonen er høyttaleren (verten uten TV)
    var spor = 0, hoyttaler = false, kanVise = false
    var stua = "Stua", mer = "Mer"

    /// Skjermen bygd rett fra rommet: `spill` er serverens visning av Gjett året (gyVisning i rom.ts)
    init(rom t: RomTilstand, hoder: [String: [String: String]]) {
        let s: JSONVerdi = t.spill ?? .null
        let eng: Bool = t.lang == "en"
        en = eng
        func T(_ no: String, _ e: String) -> String { eng ? e : no }
        func tall(_ v: JSONVerdi?) -> Int { Int(v?.tall ?? 0) }
        let meg: String = t.meg ?? ""

        fase = s["fase"]?.tekst ?? "lytt"
        sang = "\(tall(s["runde"])):\(tall(s["nr"]))"
        spilt = tall(s["spilt"])
        if tall(s["fra"]) > 0 { fra = tall(s["fra"]) }
        if tall(s["til"]) > 0 { til = tall(s["til"]) }
        vert = t.jegErVert
        vertNavn = t.spiller(t.vert)?.navn ?? "?"
        let i: Int = tall(s["i"])
        let lengde: Int = max(1, tall(s["lengde"]))
        siste = i + 1 >= lengde
        let har: [String] = (s["harSvart"]?.liste ?? []).compactMap(\.tekst)
        if let v = s["mittSvar"]?.tall { mitt = Int(v) }

        folk = t.spillere.map { p in GyFolk(id: p.id, navn: p.id == meg ? T("Du", "You") : p.navn, png: figurPng(hoder, p.id), laast: har.contains(p.id)) }
        status = "\(har.count)" + T(" av ", " of ") + "\(t.spillere.count)" + T(" har låst", " locked in")
        spor = tall(s["spor"])
        let tv: JSONVerdi = t.raa["skjermPin"] ?? .null
        hoyttaler = vert && tv == .null
        kanVise = vert && fase == "lytt" && !har.isEmpty && har.count < t.spillere.count

        let nummer: String = fase == "ferdig" ? "\(lengde)" + T(" sanger", " songs") : T("sang ", "song ") + "\(i + 1)" + T(" av ", " of ") + "\(lengde)"
        tittel = T("Gjett året", "Guess the Year") + " · " + nummer
        if fase == "ferdig" { chip = T("Ferdig", "Done") }
        else if fase == "fasit" { chip = T("Fasiten", "The answer") }
        else if mitt != nil { chip = T("Låst", "Locked") }
        else if spilt > 0 { chip = T("Når kom den ut?", "When was it released?") }
        else { chip = T("Klar?", "Ready?") }
        gul = fase == "lytt" && mitt == nil && spilt > 0

        if let f = s["fasit"], f != .null {
            fasit = GyFasit(aar: tall(f["aar"]), tittel: f["tittel"]?.tekst ?? "", artist: f["artist"]?.tekst ?? "", info: f["info"]?.tekst ?? "", url: f["url"]?.tekst ?? "")
        }
        let res: [String: JSONVerdi] = s["resultat"]?.objekt ?? [:]
        var mine: [GyRad] = []
        var andre: [GyRad] = []
        for p in t.spillere {
            guard let r = res[p.id], r != .null else { continue }
            let erMeg: Bool = p.id == meg
            let gjett: Int? = r["aar"]?.tall.map { Int($0) }
            let bom: Int? = r["bom"]?.tall.map { Int($0) }
            let slurker: Int = tall(r["slurker"])
            let hvem: String = erMeg ? T("Du", "You") : p.navn
            var tekst: String = hvem
            if let b = bom, let g = gjett {
                if b == 0 { tekst += T(" traff året", erMeg ? " got the year" : " got the year") }
                else { tekst += " · \(g) · \(b)" + T(" år unna", b == 1 ? " year off" : " years off") }
            } else {
                tekst += T(" svarte ikke", " did not answer")
            }
            let utfall: String = bom == 0 ? (erMeg ? T("Del ut 3", "Hand out 3") : T("Deler ut 3", "Hands out 3")) : (erMeg ? T("Drikk ", "Drink ") : T("Drikker ", "Drinks ")) + "\(slurker)"
            let rad = GyRad(id: p.id, png: figurPng(hoder, p.id, oi: bom != 0), tekst: tekst, utfall: utfall, treff: bom == 0, aar: gjett)
            if erMeg { mine.append(rad) } else { andre.append(rad) }
        }
        rader = mine + andre
        tavle = (s["tavle"]?.liste ?? []).map { x in
            let id: String = x["id"]?.tekst ?? ""
            return GyPlass(id: id, navn: id == meg ? T("Du", "You") : (x["navn"]?.tekst ?? "?"), png: figurPng(hoder, id), sum: tall(x["sum"]), treff: tall(x["treff"]))
        }
        stua = T("Stua", "Lounge"); mer = T("Mer", "More")
    }
}

@MainActor
@Observable
final class GyModell: HarFigurer {
    var d: GyData? = nil
    /// Året som står i velgeren
    var aar: Int = 1995
    let blokker = KortModell()
    private let kobling = LekKobling("gy")
    @ObservationIgnored private let lyd = Smakebit()
    /// Et trykk er på vei: ett trykk gir én handling
    @ObservationIgnored private var sender = false
    /// Sangen velgeren sist ble nullstilt for
    @ObservationIgnored private var sang = ""
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    /// «Hva nå?» til slutt: bygges av rommet og sendes rett dit (HvaNaa i KortKjerne.swift)
    private let hvaNaa = HvaNaa("gjettaret", igjen: ("Spill igjen", "Play again"), under: ("Ti nye sanger", "Ten new songs"))
    init() { kobling.endret = { [weak self] in self?.bygg() }; hvaNaa.blokker = blokker }

    func sett(_ dict: [String: Any]) {
        blokker.sett(["blokker": dict["slutt"] as? [[String: Any]] ?? [], "naa": dict["naa"] ?? 0])
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); hvaNaa.nullstill(); lyd.glem(); d = nil; sender = false; sang = "" }

    private func bygg() {
        hvaNaa.oppdater(koblet: kobling.direkte)
        guard let t = kobling.tilstand("gjettaret") else { return }
        let ny = GyData(rom: t, hoder: kobling.hoder)
        if ny.sang != sang { sang = ny.sang; aar = 1995 }
        // Vertens telefon er høyttaleren når ingen TV er koblet til. Lot sangen seg ikke hente, prøves en annen.
        lyd.oppdater(spor: ny.hoyttaler ? ny.spor : 0, nr: ny.hoyttaler ? ny.spilt : 0) { [weak self] in self?.send(["handling": "gy-hopp"], "gy-hopp") }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { d = ny }
    }

    /// Minus og pluss i velgeren
    func juster(_ steg: Int) {
        guard let d else { return }
        let ny: Int = max(d.fra, min(d.til, aar + steg))
        if ny != aar { aar = ny; Haptikk.trykk(.light) }
    }
    /// Et tiår som snarvei: midt i tiåret
    func tiaar(_ start: Int) {
        guard let d else { return }
        aar = max(d.fra, min(d.til, start + 5))
        Haptikk.trykk(.light)
    }

    /// Verten: spill smakebiten (fra start hver gang)
    func spill() { send(["handling": "gy-spill"], "gy-spill") }
    /// Lås året – kan ikke angres
    func las() {
        guard d?.fase == "lytt", d?.mitt == nil else { return }
        send(["handling": "gy-svar", "aar": aar], "gy-las", stil: .medium)
    }
    func vis() { send(["handling": "gy-vis"], "gy-vis") }
    func hopp() { send(["handling": "gy-hopp"], "gy-hopp") }
    func neste() { send(["handling": "gy-neste"], "gy-neste") }

    private func send(_ h: [String: Any], _ g: String, stil: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard !sender else { return }
        sender = true
        Haptikk.trykk(stil)
        Task {
            let ok: Bool = await kobling.gjor(h, ellers: g)
            sender = false
            if !ok { Haptikk.melding(.error) }
        }
    }

    /// Stua og Mer i topplinjen: rommets egne knapper
    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        Haptikk.trykk()
        kobling.trykkNett(g, attrs)
    }
}

struct GjettAaretSkjerm: View {
    var m: GyModell
    @Environment(\.accessibilityReduceMotion) private var rolig
    private let rille = Color(red: 0.227, green: 0.196, blue: 0.173)
    private let vinyl = Color(red: 0.169, green: 0.145, blue: 0.129)
    private let gronn = Color(red: 0.043, green: 0.478, blue: 0.278)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.gul, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            if d.fase == "ferdig" { slutt(d) }
                            else if d.fase == "fasit", let f = d.fasit { fasit(d, f) }
                            else { lytt(d) }
                        }
                        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func T(_ d: GyData, _ no: String, _ eng: String) -> String { d.en ? eng : no }

    // MARK: Mens dere lytter

    @ViewBuilder private func lytt(_ d: GyData) -> some View {
        scene(d)
        if let mitt = d.mitt {
            laast(d, mitt)
        } else if d.spilt == 0 {
            if d.vert {
                stor(T(d, "Spill sangen", "Play the song")) { m.spill() }
            } else {
                Text(d.vertNavn + T(d, " starter sangen …", " starts the song …")).font(.archivo(15, vekt: 700)).opacity(0.7)
            }
        } else {
            velger(d)
            stor(T(d, "Lås ", "Lock ") + String(m.aar)) { m.las() }
        }
        benk(d)
        if d.vert && d.spilt > 0 {
            VStack(spacing: 0) {
                lenke(T(d, "Spill sangen igjen", "Play the song again")) { m.spill() }
                if d.kanVise { lenke(T(d, "Vis fasiten nå", "Show the answer now")) { m.vis() } }
                lenke(T(d, "Hopp over sangen", "Skip the song")) { m.hopp() }
            }
        }
    }

    /// Plata på oransje bunn, og hvor lyden kommer fra (bare verten trenger å vite det)
    private func scene(_ d: GyData) -> some View {
        let tekst: String = d.spilt > 0 ? T(d, "Hør etter. Når kom sangen ut?", "Listen. When was it released?") : T(d, "Én slurk per år du bommer. Treffer du året, deler du ut tre.", "One sip per year you are off. Get the year right and hand out three.")
        let kilde: String = !d.vert ? "" : d.hoyttaler ? T(d, "Lyden kommer fra denne telefonen", "The sound plays from this phone") : T(d, "Lyden kommer fra TV-en", "The sound plays from the TV")
        return VStack(spacing: 10) {
            plate(148, snurrer: d.spilt > 0)
            Text(tekst).font(.archivo(15, vekt: 800)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if !kilde.isEmpty { Text(kilde).font(.archivo(12, vekt: 700)).opacity(0.7) }
        }
        .foregroundColor(morkBlekk)
        .padding(.vertical, 18).padding(.horizontal, 14).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(oransje)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
    }

    /// LP-en: snurrer så lenge sangen er spilt og fasiten ikke er vist
    private func plate(_ px: CGFloat, snurrer: Bool) -> some View {
        TimelineView(.animation(paused: !snurrer || rolig)) { tid in
            let runde: Double = tid.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.2) / 3.2
            ZStack {
                Circle().fill(vinyl)
                Circle().stroke(rille, lineWidth: 2).padding(px * 0.14)
                Circle().stroke(rille, lineWidth: 2).padding(px * 0.26)
                Circle().fill(gul).frame(width: px * 0.36, height: px * 0.36).overlay(Circle().stroke(morkBlekk, lineWidth: 3))
                Circle().fill(morkBlekk).frame(width: px * 0.06, height: px * 0.06)
                Capsule().fill(lys.opacity(0.45)).frame(width: 5, height: px * 0.14).offset(y: -px * 0.38)
            }
            .frame(width: px, height: px)
            .overlay(Circle().stroke(morkBlekk, lineWidth: 3))
            .rotationEffect(.degrees(snurrer && !rolig ? runde * 360 : 0))
        }
        .frame(width: px, height: px)
    }

    /// Årsvelgeren: stort årstall med minus og pluss (hold inne for å bla), og tiårene som snarveier
    private func velger(_ d: GyData) -> some View {
        var tiaar: [Int] = []
        var a: Int = d.fra / 10 * 10
        while a <= d.til { tiaar.append(a); a += 10 }
        let kolonner: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
        return kort(VStack(spacing: 12) {
            HStack(spacing: 10) {
                steg("minus", T(d, "Ett år ned", "One year down")) { m.juster(-1) }
                Text(String(m.aar)).font(.archivo(54, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity).contentTransition(.numericText())
                steg("plus", T(d, "Ett år opp", "One year up")) { m.juster(1) }
            }
            LazyVGrid(columns: kolonner, spacing: 6) {
                ForEach(tiaar, id: \.self) { start in
                    let paa: Bool = m.aar >= start && m.aar < start + 10
                    let navn: String = String(String(start).suffix(2)) + (d.en ? "s" : "-tallet")
                    Button(action: { m.tiaar(start) }) {
                        Text(navn).font(.archivo(13, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7).foregroundColor(morkBlekk)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 8).fill(paa ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2))
                    }.buttonStyle(.plain)
                }
            }
        })
    }
    private func steg(_ symbol: String, _ navn: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 22, weight: .black)).foregroundColor(morkBlekk).frame(width: 54, height: 54)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 3, y: 3))
        }
        .buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(navn)
    }

    private func laast(_ d: GyData, _ aar: Int) -> some View {
        VStack(spacing: 0) {
            Text(T(d, "Du låste", "You locked in").uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
            Text(String(aar)).font(.archivo(54, vekt: 900)).monospacedDigit()
        }
        .foregroundColor(morkBlekk).padding(.vertical, 12).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 12).fill(mint)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 4, y: 4))
    }

    /// Hvem som har låst (aldri hvilket år)
    private func benk(_ d: GyData) -> some View {
        kort(VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: benkKolonner(56), alignment: .leading, spacing: 8) {
                ForEach(d.folk) { f in
                    VStack(spacing: 2) {
                        Figur(f.png, 40).opacity(f.laast ? 1 : 0.35)
                        Text(f.navn).font(.archivo(12, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7).opacity(f.laast ? 1 : 0.5)
                    }.frame(width: 56)
                }
            }
            Text(d.status).font(.archivo(13, vekt: 800)).opacity(0.7)
        })
    }

    // MARK: Fasiten

    @ViewBuilder private func fasit(_ d: GyData, _ f: GyFasit) -> some View {
        kort(VStack(spacing: 2) {
            Text(f.tittel).font(.archivo(22, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(f.artist).font(.archivo(14, vekt: 700)).opacity(0.7).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity))
        Text(String(f.aar)).font(.archivo(60, vekt: 900)).monospacedDigit().foregroundColor(morkBlekk)
            .padding(.horizontal, 20).padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 12).fill(gul)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 4))
            .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 4, y: 4))
            .rotationEffect(.degrees(-4))
            .transition(.scale(scale: 1.6).combined(with: .opacity))
        if !f.info.isEmpty {
            Text(f.info).font(.archivo(13, vekt: 600)).opacity(0.75).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        tidslinje(d, f)
        kort(VStack(spacing: 0) {
            ForEach(d.rader) { r in
                HStack(spacing: 8) {
                    Figur(r.png, 32)
                    Text(r.tekst).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Text(r.utfall).font(.archivo(14, vekt: 900)).foregroundColor(r.treff ? gronn : rust).lineLimit(1)
                }
                .padding(.vertical, 7)
            }
        })
        if let u = URL(string: f.url), !f.url.isEmpty {
            Link(destination: u) { Text(T(d, "Hør hele sangen på Apple Music", "Hear the whole song on Apple Music")).font(.archivo(13, vekt: 800)).underline().opacity(0.75) }
        }
        if d.vert {
            stor(d.siste ? T(d, "Se hvem som var nærmest", "See who was closest") : T(d, "Neste sang", "Next song")) { m.neste() }
            lenke(T(d, "Spill sangen igjen", "Play the song again")) { m.spill() }
        } else {
            Text(d.vertNavn + T(d, " trykker «Neste sang»", " taps “Next song”")).font(.archivo(14, vekt: 700)).opacity(0.7)
        }
    }

    /// Tidslinja: fasiten i midten, og hver spiller der de gjettet (lenger unna enn kanten havner på kanten)
    private func tidslinje(_ d: GyData, _ f: GyFasit) -> some View {
        let med: [GyRad] = d.rader.filter { $0.aar != nil }
        var storst: Int = 5
        for r in med { storst = max(storst, min(15, abs((r.aar ?? f.aar) - f.aar))) }
        let spenn: Int = storst
        return kort(GeometryReader { g in
            let w: CGFloat = g.size.width
            ZStack(alignment: .topLeading) {
                Capsule().fill(blekk).frame(width: w, height: 4).offset(y: 62)
                Rectangle().fill(rust).frame(width: 4, height: 24).offset(x: w / 2 - 2, y: 52)
                Text(String(f.aar - spenn)).font(.archivo(11, vekt: 800)).opacity(0.7).offset(y: 72)
                Text(String(f.aar + spenn)).font(.archivo(11, vekt: 800)).opacity(0.7).frame(width: w, alignment: .trailing).offset(y: 72)
                ForEach(Array(med.enumerated()), id: \.element.id) { par in
                    let avstand: Double = Double((par.element.aar ?? f.aar) - f.aar) / Double(spenn)
                    let andel: CGFloat = CGFloat(max(-1, min(1, avstand)))
                    Figur(par.element.png, 34).offset(x: w * (0.5 + andel * 0.45) - 17, y: CGFloat(par.offset % 3) * 9)
                }
            }
        }.frame(height: 88))
    }

    // MARK: Til slutt

    @ViewBuilder private func slutt(_ d: GyData) -> some View {
        if let best = d.tavle.first {
            let treff: String = best.treff > 0 ? " · \(best.treff)" + T(d, " treff", best.treff == 1 ? " hit" : " hits") : ""
            VStack(spacing: 6) {
                Text(T(d, "Nærmest i kveld", "Closest tonight").uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
                Figur(best.png, 84)
                Text(best.navn).font(.archivo(28, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(best.sum)" + T(d, " år unna til sammen", " years off in total") + treff).font(.archivo(14, vekt: 800))
            }
            .foregroundColor(morkBlekk).padding(.vertical, 16).frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }
        if d.tavle.count > 1 {
            kort(VStack(spacing: 0) {
                ForEach(Array(d.tavle.dropFirst())) { p in
                    HStack(spacing: 8) {
                        Figur(p.png, 32)
                        Text(p.navn).font(.archivo(15, vekt: 800)).lineLimit(1)
                        Spacer(minLength: 6)
                        Text("\(p.sum)" + T(d, " år", " years")).font(.archivo(15, vekt: 900))
                    }
                    .padding(.vertical, 7)
                }
            })
        }
        BlokkListe(m: m.blokker).padding(.top, 6)
    }

    // MARK: Felles

    private func kort<V: View>(_ innhold: V) -> some View {
        innhold
            .padding(.horizontal, 14).padding(.vertical, 12).frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(kortFarge)).overlay(RoundedRectangle(cornerRadius: 14).stroke(blekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(blekk).offset(x: 4, y: 4))
    }
    private func stor(_ tekst: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst.uppercased()).font(.archivo(20, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6).foregroundColor(morkBlekk)
                .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(minHeight: 60)
                .background(RoundedRectangle(cornerRadius: 12).fill(gul)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3))
                .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(.plain)
    }
    private func lenke(_ tekst: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(14, vekt: 800)).underline().opacity(0.75).padding(.vertical, 11).frame(maxWidth: .infinity)
        }.buttonStyle(.plain)
    }
}

/// Spiller Apples smakebit (30 sekunder) av ett spor – samme oppførsel som public/smakebit.js på TV-en og nettsiden:
/// når `nr` øker spilles sporet fra start, og nytt spor eller ingen spor stopper lyden. Lydadressen hentes fersk hver gang.
@MainActor
final class Smakebit {
    private var spiller: AVPlayer? = nil
    private var sist: String? = nil
    private var henter: Task<Void, Never>? = nil
    /// Spor på rad som ikke lot seg hente: etter tre gir vi oss, så det ikke går i ring uten nett
    private var bom: Int = 0

    private func stopp() { henter?.cancel(); henter = nil; spiller?.pause(); spiller = nil }
    /// Leken er over: neste lek begynner med blanke ark
    func glem() { stopp(); sist = nil; bom = 0 }

    func oppdater(spor: Int, nr: Int, mangler: @escaping @MainActor () -> Void) {
        let naa: String = spor > 0 ? "\(spor):\(nr)" : ""
        // Første blikk på rommet: ikke start midt i en sang som allerede er spilt
        guard let forrige = sist else { sist = naa; return }
        if naa == forrige { return }
        sist = naa
        stopp()
        guard spor > 0, nr > 0 else { return }
        henter = Task { @MainActor [weak self] in
            let adresse: URL? = await Smakebit.adresse(spor)
            guard let self, !Task.isCancelled, self.sist == naa else { return }
            guard let adresse else {
                self.bom += 1
                SjekkLogg.skriv("smakebit: fant ikke spor \(spor)")
                if self.bom <= 3 { mangler() }
                return
            }
            self.bom = 0
            // Musikken er hele leken: den spilles også med lydbryteren av, og demper annen lyd på telefonen
            try? AVAudioSession.sharedInstance().setCategory(.playback, options: [])
            try? AVAudioSession.sharedInstance().setActive(true)
            let p = AVPlayer(url: adresse)
            self.spiller = p
            p.play()
        }
    }

    private static func adresse(_ spor: Int) async -> URL? {
        guard let u = URL(string: "https://itunes.apple.com/lookup?country=NO&id=\(spor)") else { return nil }
        guard let svar = try? await URLSession.shared.data(from: u) else { return nil }
        guard let j = (try? JSONSerialization.jsonObject(with: svar.0)) as? [String: Any] else { return nil }
        guard let treff = j["results"] as? [[String: Any]], let lenke = treff.first?["previewUrl"] as? String else { return nil }
        return URL(string: lenke)
    }
}
