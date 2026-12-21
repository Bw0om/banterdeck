import SwiftUI
import UIKit
import WebKit
import AVFoundation

/// Gjett året som native skjerm: verten trykker «Spill sangen», plata snurrer, og alle – verten også – velger et
/// årstall og låser det. Fasiten stemples, og alle lander på tidslinja der de gjettet.
/// Skjermen leser rommet selv (LekKobling/RomKlient) og sender alt rett dit. Lyden er Apples smakebit på 30 sekunder:
/// den spilles av TV-en når en er koblet til, ellers av vertens telefon (Smakebit nederst i fila).
struct GyFolk: Identifiable { let id: String; let navn: String; let png: String; let laast: Bool }
/// Én spillers svar ved fasiten: hva som ble skrevet, og hvilke felt som var riktige (ett poeng hver)
struct GyRad: Identifiable {
    let id: String; let png: String; let tekst: String; let utfall: String; let treff: Bool; let aar: Int?
    let a: String; let t: String; let pa: Bool; let pt: Bool; let py: Bool; let svart: Bool
}
/// Det du låste: artist, sang og år (eldre rom har bare året)
struct GySvar { let a: String; let t: String; let y: Int? }
struct GyFasit { let aar: Int; let tittel: String; let artist: String; let info: String; let url: String }
struct GyPlass: Identifiable { let id: String; let navn: String; let png: String; let sum: Int; let treff: Int }

struct GyData {
    var en = false
    var fase = "lytt", sang = "", nr = 0, spilt = 0, fra = 1950, til = 2026, vert = false, siste = false
    var tittel = "", chip = "", gul = false, vertNavn = ""
    var folk: [GyFolk] = [], status = "", mitt: GySvar? = nil
    /// Målet verten har valgt (først til …), valgene, og hvilke felt telefonen har sagt «Nesten!» om
    var mal = 10, maal: [Int] = [5, 10, 15], hintA = false, hintT = false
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
        nr = tall(s["nr"])
        spilt = tall(s["spilt"])
        if tall(s["fra"]) > 0 { fra = tall(s["fra"]) }
        if tall(s["til"]) > 0 { til = tall(s["til"]) }
        vert = t.jegErVert
        vertNavn = t.spiller(t.vert)?.navn ?? "?"
        let i: Int = tall(s["i"])
        let lengde: Int = max(1, tall(s["lengde"]))
        siste = i + 1 >= lengde
        let har: [String] = (s["harSvart"]?.liste ?? []).compactMap(\.tekst)
        if let ms = s["mittSvar"], ms != .null {
            if let v = ms.tall { mitt = GySvar(a: "", t: "", y: Int(v)) }
            else { mitt = GySvar(a: ms["a"]?.tekst ?? "", t: ms["t"]?.tekst ?? "", y: ms["y"]?.tall.map { Int($0) }) }
        }
        let hint: [String] = (s["hint"]?.liste ?? []).compactMap(\.tekst)
        hintA = hint.contains("a")
        hintT = hint.contains("t")
        if tall(s["mal"]) > 0 { mal = tall(s["mal"]) }
        let valg: [Int] = (s["maal"]?.liste ?? []).compactMap { $0.tall.map { Int($0) } }
        if !valg.isEmpty { maal = valg }

        folk = t.spillere.map { p in GyFolk(id: p.id, navn: p.id == meg ? T("Du", "You") : p.navn, png: figurPng(hoder, p.id), laast: har.contains(p.id)) }
        status = "\(har.count)" + T(" av ", " of ") + "\(t.spillere.count)" + T(" har låst", " locked in")
        spor = tall(s["spor"])
        let tv: JSONVerdi = t.raa["skjermPin"] ?? .null
        hoyttaler = vert && tv == .null
        kanVise = vert && fase == "lytt" && !har.isEmpty && har.count < t.spillere.count

        let malTekst: String = T("først til ", "first to ") + "\(mal)"
        let nummer: String
        if fase == "ferdig" { nummer = T("ferdig", "done") }
        else if fase == "klar" { nummer = malTekst }
        else { nummer = T("sang ", "song ") + "\(i + 1) · " + malTekst }
        tittel = T("Gjett året", "Guess the Year") + " · " + nummer
        if fase == "ferdig" { chip = T("Ferdig", "Done") }
        else if fase == "fasit" { chip = T("Fasiten", "The answer") }
        else if fase == "klar" { chip = T("Klar?", "Ready?") }
        else if mitt != nil { chip = T("Låst", "Locked") }
        else if spilt > 0 { chip = T("Hvilken sang?", "Which song?") }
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
            let slurker: Int = tall(r["slurker"])
            let poeng: Int = tall(r["poeng"])
            let svart: Bool = r["svart"]?.bool ?? (gjett != nil)
            let hvem: String = erMeg ? T("Du", "You") : p.navn
            let tekst: String = hvem + (svart ? " · +\(poeng)" + T(" poeng", poeng == 1 ? " point" : " points") : T(" svarte ikke", " did not answer"))
            let alle3: Bool = poeng >= 3
            let utfall: String = alle3 ? (erMeg ? T("Del ut 3", "Hand out 3") : T("Deler ut 3", "Hands out 3")) : (erMeg ? T("Drikk ", "Drink ") : T("Drikker ", "Drinks ")) + "\(slurker)"
            let rad = GyRad(id: p.id, png: figurPng(hoder, p.id, oi: poeng == 0), tekst: tekst, utfall: utfall, treff: alle3, aar: gjett,
                            a: r["a"]?.tekst ?? "", t: r["t"]?.tekst ?? "", pa: r["pa"]?.bool ?? false, pt: r["pt"]?.bool ?? false, py: r["py"]?.bool ?? false, svart: svart)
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
    /// Det du skriver i artist- og sangfeltet (tømmes ved hver ny sang)
    var artist: String = ""
    var tittel: String = ""
    let blokker = KortModell()
    private let kobling = LekKobling("gy")
    @ObservationIgnored private let lyd = Smakebit()
    /// Et trykk er på vei: ett trykk gir én handling
    @ObservationIgnored private var sender = false
    /// Sangen velgeren sist ble nullstilt for
    @ObservationIgnored private var sang = ""
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    /// «Hva nå?» til slutt: bygges av rommet og sendes rett dit (HvaNaa i KortKjerne.swift)
    private let hvaNaa = HvaNaa("gjettaret", igjen: ("Spill igjen", "Play again"), under: ("Nye sanger, samme mål", "New songs, same target"))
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
        var ny = GyData(rom: t, hoder: kobling.hoder)
        // Over nett (Mer-menyen): sangen spilles på denne telefonen også
        let overNett: Bool = Lyd.fjern && !ny.hoyttaler
        if Lyd.fjern { ny.hoyttaler = true }
        if ny.sang != sang { sang = ny.sang; aar = 1995; artist = ""; tittel = "" }
        // Vertens telefon er høyttaleren når ingen TV er koblet til. Lot sangen seg ikke hente, prøves en annen.
        // Sangen hentes mens dere venter på «Spill sangen», så den starter med en gang
        if overNett && ny.spor == 0 { if ny.fase == "lytt" { lyd.forberedRom(sang: ny.sang, nr: ny.nr, neste: false) }; lyd.oppdaterRom(sang: ny.fase == "klar" ? "" : ny.sang, nr: ny.spilt) }
        else { if ny.hoyttaler { lyd.forbered(spor: ny.spor) }; lyd.oppdater(spor: ny.hoyttaler ? ny.spor : 0, nr: ny.hoyttaler ? ny.spilt : 0) { [weak self] in self?.send(["handling": "gy-hopp"], "gy-hopp") } }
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
    /// Lås artist, sang og år – kan ikke angres. Er noe «nesten» riktig, svarer rommet med «Nesten!» først (hint i visningen).
    func las() {
        guard d?.fase == "lytt", d?.mitt == nil else { return }
        let a: String = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        let t: String = tittel.trimmingCharacters(in: .whitespacesAndNewlines)
        send(["handling": "gy-svar", "artist": a, "tittel": t, "aar": aar], "gy-las", stil: .medium)
    }
    /// Verten: hvor mange poeng som skal til, og start
    func mal(_ n: Int) { guard d?.mal != n else { return }; send(["handling": "gy-mal", "antall": n], "gy-mal", ["n": String(n)]) }
    func start() { send(["handling": "gy-start"], "gy-start") }
    /// Verten godkjenner et felt maskinen var for streng med
    func godkjenn(_ id: String, _ felt: String) { send(["handling": "gy-godkjenn", "hvem": id, "felt": felt], "gy-godkjenn", ["id": id, "felt": felt]) }
    func vis() { send(["handling": "gy-vis"], "gy-vis") }
    func hopp() { send(["handling": "gy-hopp"], "gy-hopp") }
    func neste() { send(["handling": "gy-neste"], "gy-neste") }

    private func send(_ h: [String: Any], _ g: String, _ attrs: [String: String] = [:], stil: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard !sender else { return }
        sender = true
        Haptikk.trykk(stil)
        Task {
            let ok: Bool = await kobling.gjor(h, ellers: g, attrs)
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
    @Bindable var m: GyModell
    @Environment(\.accessibilityReduceMotion) private var rolig
    private enum Felt { case artist, sang }
    @FocusState private var fokus: Felt?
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
                            else if d.fase == "klar" { klar(d) }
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

    /// Før første sang: verten velger hvor mange poeng som skal til (5, 10 eller 15) og starter
    @ViewBuilder private func klar(_ d: GyData) -> some View {
        scene(d)
        kort(VStack(spacing: 10) {
            Text((d.vert ? T(d, "Hvor mange poeng skal til?", "How many points to win?") : T(d, "Først til", "First to")).uppercased())
                .font(.archivo(13, vekt: 900)).opacity(0.7)
            HStack(spacing: 8) {
                ForEach(d.maal, id: \.self) { n in
                    let valgt: Bool = n == d.mal
                    Button(action: { m.mal(n) }) {
                        Text(String(n)).font(.archivo(26, vekt: 900)).foregroundColor(morkBlekk)
                            .frame(maxWidth: .infinity).frame(height: 56)
                            .background(RoundedRectangle(cornerRadius: 10).fill(valgt ? gul : Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
                            .opacity(d.vert || valgt ? 1 : 0.45)
                    }
                    .buttonStyle(.plain).disabled(!d.vert)
                    .accessibilityLabel(T(d, "Først til ", "First to ") + String(n)).accessibilityAddTraits(valgt ? .isSelected : [])
                }
            }
        })
        if d.vert {
            stor(T(d, "Start", "Start")) { m.start() }
        } else {
            Text(d.vertNavn + T(d, " velger og starter …", " picks and starts …")).font(.archivo(15, vekt: 700)).opacity(0.7)
        }
        benk(d)
    }

    @ViewBuilder private func lytt(_ d: GyData) -> some View {
        if d.mitt != nil || d.spilt == 0 { scene(d) }
        if let mitt = d.mitt {
            laast(d, mitt)
        } else if d.spilt == 0 {
            if d.vert {
                stor(T(d, "Spill sangen", "Play the song")) { m.spill() }
            } else {
                Text(d.vertNavn + T(d, " starter sangen …", " starts the song …")).font(.archivo(15, vekt: 700)).opacity(0.7)
            }
        } else {
            skriv(d)
            velger(d)
            stor(T(d, "Lås svaret", "Lock in")) { fokus = nil; m.las() }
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
        let tekst: String = d.spilt > 0 && d.fase == "lytt" ? T(d, "Hør etter. Hvem er det, hva heter sangen, og når kom den ut?", "Listen. Who is it, what is the song, and when did it come out?") : T(d, "Artist, sang og riktig år gir ett poeng hver. Alle tre riktige: del ut tre.", "Artist, song and the right year give one point each. All three right: hand out three.")
        let kilde: String = !d.vert ? (d.hoyttaler ? T(d, "Lyden spilles her (over nett)", "The sound plays here (online)") : "") : d.hoyttaler ? T(d, "Lyden kommer fra denne telefonen", "The sound plays from this phone") : T(d, "Lyden kommer fra TV-en", "The sound plays from the TV")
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

    /// Artist og sang: små skrivefeil godtas. Er noe nesten riktig, blir feltet gult og telefonen sier fra én gang.
    private func skriv(_ d: GyData) -> some View {
        kort(VStack(alignment: .leading, spacing: 10) {
            felt(T(d, "Artist", "Artist"), tekst: $m.artist, nesten: d.hintA, maks: 60, neste: .sang, hvilket: .artist)
            felt(T(d, "Sang", "Song"), tekst: $m.tittel, nesten: d.hintT, maks: 80, neste: nil, hvilket: .sang)
            if d.hintA || d.hintT {
                let hva: String = d.hintA && d.hintT ? T(d, "artist og sang", "artist and song") : d.hintA ? T(d, "artisten", "the artist") : T(d, "sangen", "the song")
                (Text(T(d, "Nesten! ", "Almost! ")).font(.archivo(14, vekt: 900)) + Text(T(d, "Sjekk stavingen på ", "Check the spelling of ") + hva + T(d, ". Neste trykk låser.", ". The next tap locks it in.")).font(.archivo(14, vekt: 700)))
                    .foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 8).fill(gul)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 2))
            }
        })
    }
    private func felt(_ navn: String, tekst: Binding<String>, nesten: Bool, maks: Int, neste: Felt?, hvilket: Felt) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(navn.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
            TextField("", text: tekst)
                .font(.archivo(18, vekt: 800)).foregroundColor(morkBlekk)
                .textInputAutocapitalization(.words).disableAutocorrection(true)
                .submitLabel(neste == nil ? .done : .next)
                .focused($fokus, equals: hvilket)
                .onSubmit { fokus = neste }
                .onChange(of: tekst.wrappedValue) { _, ny in if ny.count > maks { tekst.wrappedValue = String(ny.prefix(maks)) } }
                .padding(.horizontal, 12).frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 10).fill(nesten ? gul.opacity(0.35) : Color.white))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
                .accessibilityLabel(navn)
        }
    }

    private func laast(_ d: GyData, _ mitt: GySvar) -> some View {
        VStack(spacing: 2) {
            Text(T(d, "Du låste", "You locked in").uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
            Text(mitt.t.isEmpty ? "–" : mitt.t).font(.archivo(22, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text((mitt.a.isEmpty ? "–" : mitt.a) + (mitt.y.map { " · " + String($0) } ?? "")).font(.archivo(15, vekt: 800)).opacity(0.8)
        }
        .padding(.horizontal, 12)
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
                HStack(alignment: .top, spacing: 8) {
                    Figur(r.png, 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.tekst).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                        if r.svart { linje(d, r).font(.archivo(13, vekt: 700)).fixedSize(horizontal: false, vertical: true) }
                        if d.vert && r.svart {
                            HStack(spacing: 12) {
                                if !r.a.isEmpty && !r.pa { liten(T(d, "Godkjenn artist", "Accept artist")) { m.godkjenn(r.id, "a") } }
                                if !r.t.isEmpty && !r.pt { liten(T(d, "Godkjenn sang", "Accept song")) { m.godkjenn(r.id, "t") } }
                            }
                        }
                    }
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
            stor(T(d, "Neste sang", "Next song")) { m.neste() }
            lenke(T(d, "Spill sangen igjen", "Play the song again")) { m.spill() }
        } else {
            Text(d.vertNavn + T(d, " trykker «Neste sang»", " taps “Next song”")).font(.archivo(14, vekt: 700)).opacity(0.7)
        }
    }

    /// Hva en spiller skrev, felt for felt: «Beatles ✓ · Hey Jud ✓ · 1967 ✗»
    private func linje(_ d: GyData, _ r: GyRad) -> Text {
        func del(_ s: String, _ tom: String, _ ok: Bool) -> Text {
            if s.isEmpty { return Text(tom).foregroundColor(blekk.opacity(0.45)) }
            return Text(s) + Text(ok ? " ✓" : " ✗").foregroundColor(ok ? gronn : rust)
        }
        let aar: String = r.aar.map { String($0) } ?? ""
        return del(r.a, T(d, "artist", "artist"), r.pa) + Text(" · ") + del(r.t, T(d, "sang", "song"), r.pt) + Text(" · ") + del(aar, T(d, "år", "year"), r.py)
    }
    private func liten(_ tekst: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(13, vekt: 800)).underline().opacity(0.8).padding(.vertical, 6)
        }.buttonStyle(.plain)
    }

    /// Tidslinja: fasiten i midten, og hver spiller der de gjettet. Linja rekker akkurat til den som bommet mest.
    private func tidslinje(_ d: GyData, _ f: GyFasit) -> some View {
        let med: [GyRad] = d.rader.filter { $0.aar != nil }
        var storst: Int = 5
        for r in med { storst = max(storst, abs((r.aar ?? f.aar) - f.aar)) }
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
                    Figur(par.element.png, 34).offset(x: w * (0.5 + andel * 0.45) - 17, y: CGFloat(par.offset % 3) * 12)
                }
            }
        }.frame(height: 88))
    }

    // MARK: Til slutt

    @ViewBuilder private func slutt(_ d: GyData) -> some View {
        if let best = d.tavle.first {
            let treff: String = best.treff > 0 ? " · " + T(d, "alt riktig ", "all right ") + "\(best.treff)" + T(d, best.treff == 1 ? " gang" : " ganger", best.treff == 1 ? " time" : " times") : ""
            VStack(spacing: 6) {
                Text(T(d, "Vinner i kveld", "Tonight's winner").uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
                Figur(best.png, 84)
                Text(best.navn).font(.archivo(28, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(best.sum)" + T(d, " poeng", " points") + treff).font(.archivo(14, vekt: 800))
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
                        Text("\(p.sum)" + T(d, " poeng", " pts")).font(.archivo(15, vekt: 900))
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
/// når `nr` øker spilles sporet fra start, og nytt spor eller ingen spor stopper lyden. Lydadressen slås opp én gang per sang,
/// og `forbered` henter en sang før den skal spilles (den som venter, eller den neste), så den starter uten pause.
@MainActor
final class Smakebit {
    private var spiller: AVPlayer? = nil
    private var sist: String? = nil
    private var henter: Task<Void, Never>? = nil
    /// Spor på rad som ikke lot seg hente: etter tre gir vi oss, så det ikke går i ring uten nett
    private var bom: Int = 0
    /// Lydadresser som alt er slått opp (sangens nøkkel → adresse), hva vi har prøvd å hente på forhånd,
    /// og avspilleren som står klar med en sang som ikke er startet ennå
    private var adresser: [String: URL] = [:]
    private var forsokt: Set<String> = []
    private var varm: (nokkel: String, spiller: AVPlayer)? = nil

    private func stopp() { henter?.cancel(); henter = nil; spiller?.pause(); spiller = nil }
    /// Leken er over: neste lek begynner med blanke ark
    func glem() { stopp(); sist = nil; bom = 0; adresser = [:]; forsokt = []; varm = nil }

    /// Henter en sang før den skal spilles. Sporet er kjent hos den som er høyttaler (verten uten TV).
    func forbered(spor: Int) {
        if spor > 0 { forbered(nokkel: "\(spor)") { await Smakebit.adresse(spor) } }
    }
    /// Over nett: `sang` er sangens nummer i rommet (samme som i oppdaterRom), `nr` nummeret serveren skal kjenne den igjen på.
    func forberedRom(sang: String, nr: Int, neste: Bool) {
        forbered(nokkel: "r:" + sang) { await RomKlient.delt.smakebit(nr: nr, neste: neste) }
    }
    private func forbered(nokkel: String, hent: @escaping @MainActor () async -> URL?) {
        guard !forsokt.contains(nokkel) else { return }
        forsokt.insert(nokkel)
        Task { @MainActor [weak self] in
            let adresse: URL? = await hent()
            guard let self, let adresse, self.forsokt.contains(nokkel) else { return }
            self.adresser[nokkel] = adresse
            // Spilles sangen alt, trengs ingen ekstra avspiller
            let iGang: Bool = self.spiller != nil && (self.sist ?? "").hasPrefix(nokkel + ":")
            if !iGang { self.varm = (nokkel: nokkel, spiller: AVPlayer(url: adresse)) }
        }
    }

    func oppdater(spor: Int, nr: Int, mangler: @escaping @MainActor () -> Void) {
        spill(nokkel: spor > 0 ? "\(spor)" : "", nr: nr, hent: { await Smakebit.adresse(spor) }, mangler: mangler)
    }
    /// Over nett: sporet kommer ikke hit (fasiten kunne slås opp). `sang` er sangens nummer i rommet; adressen kommer fra nettsiden.
    func oppdaterRom(sang: String, nr: Int) {
        spill(nokkel: sang.isEmpty ? "" : "r:" + sang, nr: nr, hent: { await RomKlient.delt.smakebit() }, mangler: {})
    }

    private func spill(nokkel: String, nr: Int, hent: @escaping @MainActor () async -> URL?, mangler: @escaping @MainActor () -> Void) {
        let naa: String = nokkel.isEmpty ? "" : "\(nokkel):\(nr)"
        // Første blikk på rommet: ikke start midt i en sang som allerede er spilt
        guard let forrige = sist else { sist = naa; return }
        if naa == forrige { return }
        sist = naa
        stopp()
        guard !nokkel.isEmpty, nr > 0 else { return }
        if let kjent = adresser[nokkel] { start(kjent, nokkel); return }
        henter = Task { @MainActor [weak self] in
            let adresse: URL? = await hent()
            guard let self, !Task.isCancelled, self.sist == naa else { return }
            guard let adresse else {
                self.bom += 1
                SjekkLogg.skriv("smakebit: fant ikke \(nokkel)")
                if self.bom <= 3 { mangler() }
                return
            }
            self.adresser[nokkel] = adresse
            self.start(adresse, nokkel)
        }
    }

    private func start(_ adresse: URL, _ nokkel: String) {
        bom = 0
        // Musikken er hele leken: den spilles også med lydbryteren av, og demper annen lyd på telefonen
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        let p: AVPlayer
        // Står sangen klar fra før, starter den med en gang
        if let v = varm, v.nokkel == nokkel { p = v.spiller; varm = nil; p.seek(to: .zero) } else { p = AVPlayer(url: adresse) }
        spiller = p
        p.play()
    }

    private static func adresse(_ spor: Int) async -> URL? {
        guard let u = URL(string: "https://itunes.apple.com/lookup?country=NO&id=\(spor)") else { return nil }
        guard let svar = try? await URLSession.shared.data(from: u) else { return nil }
        guard let j = (try? JSONSerialization.jsonObject(with: svar.0)) as? [String: Any] else { return nil }
        guard let treff = j["results"] as? [[String: Any]], let lenke = treff.first?["previewUrl"] as? String else { return nil }
        return URL(string: lenke)
    }
}
