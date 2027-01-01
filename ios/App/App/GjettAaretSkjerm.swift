import SwiftUI
import UIKit
import WebKit
import AVFoundation

/// Platespilleren (het Gjett året; typen heter fortsatt gjettaret) som native skjerm: verten trykker «Spill sangen»,
/// plata snurrer, og alle – verten også – svarer på sin egen telefon. Tre måter å spille på, samme skjerm og samme sanger:
/// Årstallet (artist, sang og år), Tidslinja (dra et blankt kort inn i din egen rekke av årstall) og Før eller etter.
/// Skjermen leser rommet selv (LekKobling/RomKlient) og sender alt rett dit. Lyden er Apples smakebit på 30 sekunder:
/// den spilles av TV-en når en er koblet til, ellers av vertens telefon (Smakebit nederst i fila).
struct GyFolk: Identifiable { let id: String; let navn: String; let png: String; let laast: Bool }
/// Én spillers svar ved fasiten: hva som ble skrevet, og hvilke felt som var riktige (ett poeng hver)
struct GyRad: Identifiable {
    let id: String; let png: String; let tekst: String; let utfall: String; let treff: Bool; let aar: Int?
    let a: String; let t: String; let pa: Bool; let pt: Bool; let py: Bool; let svart: Bool
    /// Tidslinja og Før eller etter: traff du, hvor la du kortet (plassen i rekka), og hva svarte du ("for"/"etter")
    var rett: Bool = false
    var plass: Int? = nil
    var valg: String = ""
    var rad: Int = 0
    var delUt: Int = 0
}
/// Det du låste: artist, sang og år (eldre rom har bare året). I Tidslinja plassen i rekka, i Før eller etter "for"/"etter".
struct GySvar { let a: String; let t: String; let y: Int?; var plass: Int? = nil; var valg: String = "" }
/// Et kort i rekka di i Tidslinja (id = plassen, eldst først). `ny` er kortet du nettopp fikk.
struct GyKortet: Identifiable { let id: Int; let y: Int; let a: String; let t: String; var ny: Bool = false }
/// En spillemåte i velgeren: Årstallet, Tidslinja eller Før eller etter
struct GyMaate: Identifiable { let id: String; let navn: String; let om: String }
struct GyFasit { let aar: Int; let tittel: String; let artist: String; let info: String; let url: String }
struct GyPlass: Identifiable { let id: String; let navn: String; let png: String; let sum: Int; let treff: Int }
/// En ferdig spilleliste verten kan velge (gyLister i rom.ts): antall sanger og årene regnes ut av rommet
struct GyListe: Identifiable { let id: String; let navn: String; let gruppe: String; let n: Int; let fra: Int; let til: Int; let mest: Bool }
/// En knapp i «Bland selv»: et tiår eller en sjanger, med antall sanger og om den er huket av
struct GyKat: Identifiable { let id: String; let navn: String; let n: Int; let paa: Bool }
/// Musikken som er valgt. `liste` er tom når verten har blandet selv; `ok` er nei når det er for få sanger.
struct GyMusikk { let liste: String; let navn: String; let n: Int; let fra: Int; let til: Int; let mest: Bool; let topp: [String]; let ok: Bool }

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
    /// Musikken: det som er valgt, og mens verten velger: flisene, tiårene og sjangrene i «Bland selv», og tidsaksen for strekene
    var musikk: GyMusikk? = nil, lister: [GyListe] = [], tiar: [GyKat] = [], sjangre: [GyKat] = []
    var minst = 20, akseFra = 1950, akseTil = 2026
    /// Spillemåten: "aar" (Årstallet), "tidslinje" eller "foretter". Eldre rom kjenner bare Årstallet.
    var maate = "aar", maateNavn = "", maater: [GyMaate] = [], sangNr = 1, megId = ""
    /// Tidslinja: din egen rekke (ingen andres). Før eller etter: forrige sang (eller et trukket år), og hvor mange du har riktig på rad.
    var rekke: [GyKortet] = [], forrigeAar = 0, forrigeNavn = "", rad = 0
    /// Avgjort (Tidslinja sier det alt ved fasiten): vinnerne og de med færrest kort. `ekstra`: det sto likt, én sang til avgjør.
    var avgjort = false, ekstra = false, jegVant = false, vinnerNavn: [String] = [], sistNavn: [String] = []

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
            else { mitt = GySvar(a: ms["a"]?.tekst ?? "", t: ms["t"]?.tekst ?? "", y: ms["y"]?.tall.map { Int($0) }, plass: ms["plass"]?.tall.map { Int($0) }, valg: ms["valg"]?.tekst ?? "") }
        }
        megId = meg
        sangNr = i + 1
        maate = s["maate"]?.tekst ?? "aar"
        maateNavn = s["maateNavn"]?.tekst ?? ""
        maater = (s["maater"]?.liste ?? []).map { x in GyMaate(id: x["id"]?.tekst ?? "", navn: x["navn"]?.tekst ?? "", om: x["om"]?.tekst ?? "") }
        let tl: Bool = maate == "tidslinje"
        let fe: Bool = maate == "foretter"
        let kortene: [JSONVerdi] = s["rekke"]?.liste ?? []
        rekke = kortene.enumerated().map { par in
            let k: JSONVerdi = par.element
            return GyKortet(id: par.offset, y: tall(k["y"]), a: k["a"]?.tekst ?? "", t: k["t"]?.tekst ?? "", ny: k["ny"]?.bool ?? false)
        }
        if let fo = s["forrige"], fo != .null {
            forrigeAar = tall(fo["y"])
            let fa: String = fo["a"]?.tekst ?? ""
            let ft: String = fo["t"]?.tekst ?? ""
            forrigeNavn = fa.isEmpty && ft.isEmpty ? "" : fa + " – " + ft
        }
        rad = tall(s["rad"])
        ekstra = s["ekstra"]?.bool ?? false
        if let sl = s["slutt"], sl != .null {
            func navnet(_ id: String) -> String { id == meg ? T("Du", "You") : (t.spillere.first { $0.id == id }?.navn ?? "?") }
            let vant: [String] = (sl["vinnere"]?.liste ?? []).compactMap(\.tekst)
            let faerrest: [String] = (sl["sist"]?.liste ?? []).compactMap(\.tekst)
            avgjort = true
            jegVant = vant.contains(meg)
            vinnerNavn = vant.map { navnet($0) }
            sistNavn = faerrest.map { navnet($0) }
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

        if let mu = s["musikk"], mu != .null {
            musikk = GyMusikk(liste: mu["liste"]?.tekst ?? "", navn: mu["navn"]?.tekst ?? "", n: tall(mu["n"]), fra: tall(mu["fra"]), til: tall(mu["til"]),
                              mest: mu["mest"]?.bool ?? false, topp: (mu["topp"]?.liste ?? []).compactMap(\.tekst), ok: mu["ok"]?.bool ?? true)
        }
        if tall(s["minst"]) > 0 { minst = tall(s["minst"]) }
        lister = (s["lister"]?.liste ?? []).map { x in
            GyListe(id: x["id"]?.tekst ?? "", navn: x["navn"]?.tekst ?? "", gruppe: x["gruppe"]?.tekst ?? "", n: tall(x["n"]), fra: tall(x["fra"]), til: tall(x["til"]), mest: x["mest"]?.bool ?? false)
        }
        if let ak = s["akse"], ak != .null, tall(ak["til"]) > tall(ak["fra"]) { akseFra = tall(ak["fra"]); akseTil = tall(ak["til"]) }
        if let bl = s["bland"], bl != .null {
            let paa: [String] = (bl["valgte"]?.liste ?? []).compactMap(\.tekst)
            tiar = (bl["tiar"]?.liste ?? []).map { x in
                let id: String = x["id"]?.tekst ?? ""
                return GyKat(id: id, navn: x["navn"]?.tekst ?? "", n: tall(x["n"]), paa: paa.contains(id))
            }
            let sj: [GyKat] = (bl["sjangre"]?.liste ?? []).map { x in
                let id: String = x["id"]?.tekst ?? ""
                return GyKat(id: id, navn: x["navn"]?.tekst ?? "", n: tall(x["n"]), paa: paa.contains(id))
            }
            // «Alt» står først og er på når ingen sjanger er valgt
            let ingen: Bool = !sj.contains { $0.paa }
            sjangre = [GyKat(id: "alt", navn: T("Alt", "Everything"), n: tall(bl["alt"]), paa: ingen)] + sj
        }

        let malTekst: String = T("først til ", "first to ") + "\(mal)" + (tl ? T(" kort", " cards") : "")
        let nummer: String
        if fase == "ferdig" { nummer = T("ferdig", "done") }
        else if fase == "klar" { nummer = malTekst }
        else { nummer = T("sang ", "song ") + "\(i + 1) · " + malTekst }
        // Mens dere spiller står måten der navnet på leken ellers står
        let navnet: String = fase == "klar" || fase == "ferdig" || maateNavn.isEmpty ? T("Platespilleren", "The Record Player") : maateNavn
        tittel = navnet + " · " + nummer
        if fase == "ferdig" { chip = T("Ferdig", "Done") }
        else if fase == "fasit" { chip = T("Fasiten", "The answer") }
        else if fase == "klar" { chip = vert && !lister.isEmpty ? (maater.isEmpty ? T("Velg musikk", "Pick the music") : T("Måte og musikk", "Mode and music")) : T("Klar?", "Ready?") }
        else if mitt != nil { chip = T("Låst", "Locked") }
        else if spilt > 0 { chip = tl ? T("Hvor i rekka?", "Where in the row?") : fe ? T("Før eller etter?", "Before or after?") : T("Hvilken sang?", "Which song?") }
        else if ekstra { chip = T("Ekstra sang", "Extra song") }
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
            var tekst: String = hvem + (svart ? " · +\(poeng)" + T(" poeng", poeng == 1 ? " point" : " points") : T(" svarte ikke", " did not answer"))
            var alle3: Bool = poeng >= 3
            var utfall: String = alle3 ? (erMeg ? T("Del ut 3", "Hand out 3") : T("Deler ut 3", "Hands out 3")) : (erMeg ? T("Drikk ", "Drink ") : T("Drikker ", "Drinks ")) + "\(slurker)"
            let rett: Bool = r["rett"]?.bool ?? false
            let valget: String = r["valg"]?.tekst ?? ""
            let delUt: Int = tall(r["delUt"])
            if tl || fe {
                // Tidslinja: riktig eller feil luke. Før eller etter: hva du sa. Én slurk for feil, aldri mer.
                let hva: String
                if tl { hva = rett ? T("riktig luke", "right slot") : svart ? T("feil luke", "wrong slot") : T("ikke plassert", "not placed") }
                else { hva = svart ? (valget == "for" ? T("før", "before") : T("etter", "after")) + (rett ? " ✓" : " ✗") : T("svarte ikke", "did not answer") }
                tekst = hvem + " · " + hva + (delUt > 0 ? " · " + T("deler ut ", "hands out ") + "\(delUt)" : "")
                alle3 = rett
                utfall = rett ? (tl ? T("Nytt kort", "New card") : "+1") : (erMeg ? T("Drikk 1", "Drink 1") : T("Drikker 1", "Drinks 1"))
            }
            var raden = GyRad(id: p.id, png: figurPng(hoder, p.id, oi: tl || fe ? !rett : poeng == 0), tekst: tekst, utfall: utfall, treff: alle3, aar: gjett,
                            a: r["a"]?.tekst ?? "", t: r["t"]?.tekst ?? "", pa: r["pa"]?.bool ?? false, pt: r["pt"]?.bool ?? false, py: r["py"]?.bool ?? false, svart: svart)
            raden.rett = rett
            raden.plass = r["plass"]?.tall.map { Int($0) }
            raden.valg = valget
            raden.rad = tall(r["rad"])
            raden.delUt = delUt
            if erMeg { mine.append(raden) } else { andre.append(raden) }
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
    /// Tidslinja: hvor i rekka kortet ligger (0 = eldst, nil = ikke lagt ennå). Før eller etter: "for" eller "etter". Nullstilles ved hver ny sang.
    var plass: Int? = nil
    var valg: String = ""
    let blokker = KortModell()
    private let kobling = LekKobling("gy")
    @ObservationIgnored private let lyd = Smakebit()
    /// Et trykk er på vei: ett trykk gir én handling
    @ObservationIgnored private var sender = false
    /// Sangen velgeren sist ble nullstilt for
    @ObservationIgnored private var sang = ""
    /// Sangen og årene velgeren sist ble stilt for, og spillelista som sist var valgt (dit «Tilbake til spillelistene» går)
    @ObservationIgnored private var spenn = ""
    @ObservationIgnored private var sistListe = "alt"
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
    func slipp() { kobling.slipp(); hvaNaa.nullstill(); lyd.glem(); d = nil; sender = false; sang = ""; spenn = "" }

    private func bygg() {
        hvaNaa.oppdater(koblet: kobling.direkte)
        guard let t = kobling.tilstand("gjettaret") else { return }
        var ny = GyData(rom: t, hoder: kobling.hoder)
        // Over nett (Mer-menyen): sangen spilles på denne telefonen også
        let overNett: Bool = Lyd.fjern && !ny.hoyttaler
        if Lyd.fjern { ny.hoyttaler = true }
        if ny.sang != sang { sang = ny.sang; artist = ""; tittel = ""; plass = nil; valg = "" }
        if let p = plass, p > ny.rekke.count { plass = nil }
        // Velgeren starter på 1995, eller midt i lista når den ikke rekker dit (lista kan gå fra 1960 til 1989)
        let omraade: String = "\(ny.sang):\(ny.fase == "klar"):\(ny.fra):\(ny.til)"
        if omraade != spenn && ny.fase != "fasit" { spenn = omraade; aar = ny.fra <= 1995 && ny.til >= 1995 ? 1995 : (ny.fra + ny.til + 1) / 2 }
        if let l = ny.musikk?.liste, !l.isEmpty { sistListe = l }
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
        // Samme handling i alle tre måtene: året, plassen i rekka eller før/etter
        var h: [String: Any] = ["handling": "gy-svar", "artist": a, "tittel": t]
        if d?.maate == "tidslinje" { guard let p = plass else { return }; h["plass"] = p }
        else if d?.maate == "foretter" { guard !valg.isEmpty else { return }; h["valg"] = valg }
        else { h["aar"] = aar }
        send(h, "gy-las", stil: .medium)
    }
    /// Verten velger måte: Årstallet, Tidslinja eller Før eller etter (målet følger måten)
    func maate(_ id: String) { guard d?.maate != id else { return }; send(["handling": "gy-musikk", "maate": id], "gy-maate", ["id": id]) }
    /// Tidslinja: kortet legges i en luke (dratt dit, eller flyttet med pilene). Et lite tikk hver gang luka skifter.
    func legg(_ p: Int?) {
        guard p != plass else { return }
        plass = p
        Haptikk.trykk(.light)
    }
    func flytt(_ steg: Int) {
        guard let d else { return }
        if let p = plass { legg(max(0, min(d.rekke.count, p + steg))) } else if steg > 0 { legg(0) }
    }
    /// Før eller etter: ett trykk velger, «Lås svaret» sender
    func velg(_ v: String) {
        guard valg != v else { return }
        valg = v
        Haptikk.trykk(.light)
    }
    /// Verten: hvor mange poeng som skal til, og start
    func mal(_ n: Int) { guard d?.mal != n else { return }; send(["handling": "gy-mal", "antall": n], "gy-mal", ["n": String(n)]) }
    func start() { send(["handling": "gy-start"], "gy-start") }
    /// Verten velger musikk: en ferdig spilleliste, eller en kategori av/på i «Bland selv» ("" nullstiller, "alt" = alle sjangre)
    func liste(_ id: String) { guard d?.musikk?.liste != id else { return }; send(["handling": "gy-musikk", "liste": id], "gy-liste", ["id": id]) }
    func kat(_ id: String) { send(["handling": "gy-musikk", "kat": id], "gy-kat", ["kat": id]) }
    func tilbake() { liste(sistListe) }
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
    /// Tidslinja mens kortet dras: fingeren (y på skjermen), luka kortet ligger over, hvor på kortet fingeren tok tak, og toppen av rekka på skjermen
    @State private var dra: CGFloat? = nil
    @State private var draSlot: Int? = nil
    @State private var grep: CGFloat = 0
    @State private var radTopp: CGFloat = 0
    private let kortH: CGFloat = 52
    private let steg: CGFloat = 60
    private let rille = Color(red: 0.227, green: 0.196, blue: 0.173)
    private let vinyl = Color(red: 0.169, green: 0.145, blue: 0.129)
    private let gronn = Color(red: 0.043, green: 0.478, blue: 0.278)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    Topplinje(tittel: d.tittel, chip: d.chip, uthevet: d.gul, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
                    ScrollViewReader { ruller in
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 14) {
                                if d.fase == "ferdig" { slutt(d) }
                                else if d.fase == "fasit", let f = d.fasit { fasit(d, f) }
                                else if d.fase == "klar" { klar(d) }
                                else { lytt(d, ruller) }
                            }
                            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                        }
                    }
                    // Vertens panel står fast nederst mens musikken velges, så Start alltid er synlig
                    if d.fase == "klar", d.vert, let mu = d.musikk, !d.lister.isEmpty { panel(d, mu) }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func T(_ d: GyData, _ no: String, _ eng: String) -> String { d.en ? eng : no }

    // MARK: Mens dere lytter

    /// Før første sang: verten velger musikk (spilleliste eller «Bland selv») og hvor mange poeng som skal til, og starter.
    /// Gjestene ser plata, hva verten har valgt, og målet.
    @ViewBuilder private func klar(_ d: GyData) -> some View {
        if d.vert, let mu = d.musikk, !d.lister.isEmpty {
            maater(d)
            if mu.liste.isEmpty { bland(d) } else { lister(d, mu) }
            benk(d)
        } else {
            klarGjest(d)
        }
    }
    @ViewBuilder private func klarGjest(_ d: GyData) -> some View {
        scene(d)
        if let mu = d.musikk {
            kort(VStack(spacing: 2) {
                Text((d.vertNavn + T(d, " har valgt", " picked")).uppercased()).font(.archivo(12, vekt: 900)).opacity(0.7)
                Text(d.maateNavn.isEmpty ? mu.navn : d.maateNavn).font(.archivo(22, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text((d.maateNavn.isEmpty ? "" : mu.navn + " · ") + antall(d, mu.n, mu.fra, mu.til, mu.mest)).font(.archivo(13, vekt: 700)).opacity(0.7)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            })
        }
        kort(VStack(spacing: 10) {
            Text((d.vert ? T(d, "Hvor mange poeng skal til?", "How many points to win?") : d.maate == "tidslinje" ? T(d, "Først til så mange kort", "First to this many cards") : T(d, "Først til", "First to")).uppercased())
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
            if d.maate == "tidslinje" {
                Text(T(d, "Alle får et startkort med årstall. Sangen spilles – dra kortet dit den hører hjemme i rekka di. Riktig luke: kortet er ditt. Feil: en slurk.", "Everyone gets a starting card with a year. The song plays – drag the card to where it belongs in your row. Right slot: the card is yours. Wrong: one sip."))
                    .font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            } else if d.maate == "foretter" {
                Text(T(d, "Sangen spilles for alle. Kom den før eller etter den forrige? Riktig: 1 poeng. Feil: en slurk. Tre på rad: del ut tre.", "The song plays for everyone. Did it come before or after the previous one? Right: 1 point. Wrong: one sip. Three in a row: hand out three."))
                    .font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
        })
        if d.vert {
            stor(T(d, "Start", "Start")) { m.start() }
        } else {
            Text(d.vertNavn + T(d, " velger og starter …", " picks and starts …")).font(.archivo(15, vekt: 700)).opacity(0.7)
        }
        benk(d)
    }

    // MARK: Verten velger måte og musikk

    /// Måten først: Årstallet, Tidslinja eller Før eller etter. Den som ble spilt sist, står valgt.
    @ViewBuilder private func maater(_ d: GyData) -> some View {
        if !d.maater.isEmpty {
            overskrift(T(d, "Hvordan skal vi spille?", "How shall we play?"), "")
            HStack(alignment: .top, spacing: 6) {
                ForEach(d.maater) { x in
                    let valgt: Bool = x.id == d.maate
                    Button(action: { m.maate(x.id) }) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(x.navn.uppercased()).font(.archivo(15, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Text(x.om).font(.archivo(12, vekt: 700)).opacity(valgt ? 1 : 0.75).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .foregroundColor(morkBlekk)
                        .padding(.horizontal, 8).padding(.vertical, 9).frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(valgt ? oransje : Color.white)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
                        .background(RoundedRectangle(cornerRadius: 8).fill(morkBlekk).offset(x: 3, y: 3).opacity(valgt ? 1 : 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(x.navn + ", " + x.om).accessibilityAddTraits(valgt ? .isSelected : [])
                }
            }
        }
    }
    /// Tall som ord der det leses som en setning («Først til åtte kort vinner.»)
    private func ord(_ d: GyData, _ n: Int) -> String {
        let no: [Int: String] = [1: "ett", 2: "to", 3: "tre", 5: "fem", 8: "åtte", 10: "ti", 15: "femten"]
        let eng: [Int: String] = [1: "one", 2: "two", 3: "three", 5: "five", 8: "eight", 10: "ten", 15: "fifteen"]
        return (d.en ? eng[n] : no[n]) ?? String(n)
    }
    private func enhet(_ d: GyData, _ n: Int) -> String {
        d.maate == "tidslinje" ? T(d, " kort", n == 1 ? " card" : " cards") : T(d, " poeng", n == 1 ? " point" : " points")
    }
    private func navnene(_ d: GyData, _ navn: [String]) -> String {
        guard navn.count > 1, let siste = navn.last else { return navn.first ?? "" }
        return navn.dropLast().joined(separator: ", ") + T(d, " og ", " and ") + siste
    }

    /// «339 sanger · 1960–1989» (eller «mest 1966–2011» når lista ikke er hele tiår)
    private func antall(_ d: GyData, _ n: Int, _ fra: Int, _ til: Int, _ mest: Bool) -> String {
        "\(n)" + T(d, " sanger · ", " songs · ") + (mest ? T(d, "mest ", "mostly ") : "") + "\(fra)–\(til)"
    }
    private var toKolonner: [GridItem] { [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)] }
    private func overskrift(_ stor: String, _ hjelp: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(stor.uppercased()).font(.archivo(24, vekt: 900))
            if !hjelp.isEmpty { Text(hjelp).font(.archivo(13, vekt: 700)).opacity(0.7).lineLimit(1).minimumScaleFactor(0.7) }
            Spacer(minLength: 0)
        }
    }
    private func venstreLenke(_ tekst: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(15, vekt: 800)).underline().padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    /// Spillelistene: fliser i tre grupper. Streken under navnet viser hvor i tiden sangene ligger.
    @ViewBuilder private func lister(_ d: GyData, _ mu: GyMusikk) -> some View {
        overskrift(T(d, "Hva skal vi høre?", "What are we listening to?"), "")
        gruppe(d, mu, "blandet", T(d, "Blandet", "Mixed"))
        gruppe(d, mu, "sjanger", T(d, "Sjanger", "Genre"))
        gruppe(d, mu, "tema", T(d, "Tema", "Themes"))
        venstreLenke(T(d, "Bland selv: tiår og sjanger", "Mix your own: decades and genre")) { m.kat("") }
    }
    @ViewBuilder private func gruppe(_ d: GyData, _ mu: GyMusikk, _ g: String, _ navn: String) -> some View {
        let l: [GyListe] = d.lister.filter { $0.gruppe == g }
        if !l.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(navn.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
                LazyVGrid(columns: toKolonner, spacing: 8) {
                    ForEach(l) { x in flis(d, x, valgt: x.id == mu.liste) }
                }
            }
        }
    }
    private func flis(_ d: GyData, _ x: GyListe, valgt: Bool) -> some View {
        let lengde: CGFloat = CGFloat(max(1, d.akseTil - d.akseFra))
        let a: CGFloat = min(1, max(0, CGFloat(x.fra - d.akseFra) / lengde))
        let b: CGFloat = min(1, max(a, CGFloat(x.til - d.akseFra) / lengde))
        let under: String = antall(d, x.n, x.fra, x.til, x.mest)
        return Button(action: { m.liste(x.id) }) {
            VStack(alignment: .leading, spacing: 3) {
                Text(x.navn.uppercased()).font(.archivo(16, vekt: 900)).lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(under).font(.archivo(12, vekt: 700)).opacity(valgt ? 1 : 0.75).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(valgt ? lys : Color(red: 0.914, green: 0.875, blue: 0.816))
                        RoundedRectangle(cornerRadius: 2).fill(morkBlekk).frame(width: max(4, g.size.width * (b - a))).offset(x: g.size.width * a)
                    }
                }
                .frame(height: 6)
            }
            .foregroundColor(morkBlekk)
            .padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 8).fill(valgt ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 8).fill(morkBlekk).offset(x: 3, y: 3).opacity(valgt ? 1 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(x.navn + ", " + under).accessibilityAddTraits(valgt ? .isSelected : [])
    }

    /// Bland selv: ett eller flere tiår, og sjanger. Tallet bak hver sjanger følger tiårene som er valgt.
    @ViewBuilder private func bland(_ d: GyData) -> some View {
        overskrift(T(d, "Når?", "When?"), T(d, "Trykk på ett eller flere tiår.", "Tap one or more decades."))
        HStack(spacing: 4) {
            ForEach(d.tiar) { x in
                Button(action: { m.kat(x.id) }) {
                    VStack(spacing: 3) {
                        Text(x.navn).font(.archivo(20, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(String(x.n)).font(.archivo(11, vekt: 800)).opacity(x.paa ? 1 : 0.7)
                    }
                    .foregroundColor(x.paa ? morkBlekk : blekk).frame(maxWidth: .infinity).frame(height: 58)
                    .background(RoundedRectangle(cornerRadius: 8).fill(x.paa ? gul : Color.clear))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(x.paa ? morkBlekk : blekk, style: StrokeStyle(lineWidth: 2.5, dash: x.paa ? [] : [5, 4])))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(x.navn + T(d, "-tallet, ", "s, ") + String(x.n) + T(d, " sanger", " songs")).accessibilityAddTraits(x.paa ? .isSelected : [])
            }
        }
        overskrift(T(d, "Hva?", "What?"), T(d, "Grå er under ", "Grey is under ") + String(d.minst) + T(d, " sanger.", " songs."))
        LazyVGrid(columns: toKolonner, spacing: 8) {
            ForEach(d.sjangre) { x in
                Button(action: { m.kat(x.id) }) {
                    HStack(spacing: 6) {
                        Text(x.navn).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Text(String(x.n)).font(.archivo(12, vekt: 900))
                    }
                    .foregroundColor(x.paa ? morkBlekk : blekk).padding(.horizontal, 10).frame(maxWidth: .infinity).frame(height: 46)
                    .background(RoundedRectangle(cornerRadius: 8).fill(x.paa ? mint : Color.clear))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(x.paa ? morkBlekk : blekk, style: StrokeStyle(lineWidth: 2.5, dash: x.paa ? [] : [5, 4])))
                    .opacity(x.n < d.minst && !x.paa ? 0.45 : 1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(x.navn + ", " + String(x.n) + T(d, " sanger", " songs")).accessibilityAddTraits(x.paa ? .isSelected : [])
            }
        }
        venstreLenke(T(d, "Tilbake til spillelistene", "Back to the playlists")) { m.tilbake() }
    }

    /// Vertens panel nederst: hva som er valgt, målet og Start. For få sanger gir rosa panel og sperret knapp.
    private func panel(_ d: GyData, _ mu: GyMusikk) -> some View {
        // Panelet sier begge valgene: måten og musikken
        let tittel: String = mu.ok ? (d.maater.isEmpty || d.maateNavn.isEmpty ? "" : d.maateNavn + " · ") + mu.navn : T(d, "Bare ", "Only ") + String(mu.n) + T(d, mu.n == 1 ? " sang" : " sanger", mu.n == 1 ? " song" : " songs")
        var om: String
        if mu.ok {
            om = String(mu.n) + T(d, " sanger, ", " songs, ") + (mu.mest ? T(d, "de fleste fra ", "most from ") : T(d, "alle fra ", "all from ")) + "\(mu.fra)–\(mu.til)."
            if !d.maater.isEmpty { om = T(d, "Først til ", "First to ") + ord(d, d.mal) + enhet(d, d.mal) + T(d, " vinner. ", " wins. ") + om }
            else if !mu.liste.isEmpty && mu.topp.count == 3 { om = mu.topp[0] + ", " + mu.topp[1] + T(d, " og ", " and ") + mu.topp[2] + ". " + om }
        } else {
            om = "«" + mu.navn + "»" + T(d, " er for lite. Ta med et tiår til, eller velg Alt.", " is too little. Add another decade, or pick Everything.")
        }
        let tekst: Color = mu.ok ? lys : morkBlekk
        let bunn: Color = mu.ok ? Tema.tavle : rosa
        let startTekst: String = mu.ok ? T(d, "Start", "Start") : T(d, "Trenger ", "Needs ") + String(d.minst)
        return VStack(alignment: .leading, spacing: 4) {
            Text(tittel.uppercased()).font(.archivo(22, vekt: 900)).foregroundColor(mu.ok ? gul : morkBlekk).lineLimit(2).minimumScaleFactor(0.7)
            Text(om).font(.archivo(14, vekt: 600)).foregroundColor(tekst).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Text(T(d, "Først til", "First to").uppercased()).font(.archivo(11, vekt: 900)).foregroundColor(tekst).frame(width: 44, alignment: .leading)
                ForEach(d.maal, id: \.self) { n in
                    let valgt: Bool = n == d.mal
                    Button(action: { m.mal(n) }) {
                        Text(String(n)).font(.archivo(22, vekt: 900)).foregroundColor(morkBlekk).frame(width: 44, height: 52)
                            .background(RoundedRectangle(cornerRadius: 8).fill(valgt ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 8).stroke(tekst, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(T(d, "Først til ", "First to ") + String(n)).accessibilityAddTraits(valgt ? .isSelected : [])
                }
                Button(action: { m.start() }) {
                    Text(startTekst.uppercased()).font(.archivo(20, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundColor(morkBlekk.opacity(mu.ok ? 1 : 0.6))
                        .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: 52)
                        .background(RoundedRectangle(cornerRadius: 8).fill(mu.ok ? gul : Color.white.opacity(0.45))).overlay(RoundedRectangle(cornerRadius: 8).stroke(tekst, lineWidth: 2.5))
                        .background(RoundedRectangle(cornerRadius: 8).fill(oransje).offset(x: 3, y: 3).opacity(mu.ok ? 1 : 0))
                }
                .buttonStyle(.plain).disabled(!mu.ok)
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading)
        .background(bunn.ignoresSafeArea(edges: .bottom))
        .overlay(Rectangle().fill(morkBlekk).frame(height: 3), alignment: .top)
    }

    @ViewBuilder private func lytt(_ d: GyData, _ ruller: ScrollViewProxy) -> some View {
        let tl: Bool = d.maate == "tidslinje"
        let fe: Bool = d.maate == "foretter"
        if d.mitt != nil || d.spilt == 0 { scene(d) }
        if fe { forrigeKort(d) }
        if let mitt = d.mitt {
            if tl {
                beskjed(T(d, "Låst.", "Locked."), T(d, "Fasiten kommer når alle har plassert.", "The answer comes when everyone has placed."))
                rekkeStille(d, T(d, "Rekka di · eldst øverst", "Your row · oldest on top"), plass: mitt.plass, spok: nil, spokI: -1)
            } else if fe {
                beskjed(T(d, "Låst: ", "Locked: ") + (mitt.valg == "for" ? T(d, "før", "before") : T(d, "etter", "after")) + " \(d.forrigeAar).", T(d, "Fasiten kommer når alle har svart.", "The answer comes when everyone has answered."))
            } else {
                laast(d, mitt)
            }
        } else if d.spilt == 0 {
            if d.vert {
                stor(T(d, "Spill sangen", "Play the song")) { m.spill() }
            } else {
                Text(d.vertNavn + T(d, " starter sangen …", " starts the song …")).font(.archivo(15, vekt: 700)).opacity(0.7)
            }
            if tl {
                rekkeStille(d, d.sangNr == 1 && d.rekke.count == 1 ? T(d, "Startkortet ditt", "Your starting card") : T(d, "Rekka di · eldst øverst", "Your row · oldest on top"), plass: nil, spok: nil, spokI: -1)
            }
        } else if tl {
            rekka(d, ruller)
            skriv(d, valgfri: true)
            stor(T(d, "Lås plasseringen", "Lock the placement")) { fokus = nil; m.las() }
                .disabled(m.plass == nil).opacity(m.plass == nil ? 0.45 : 1)
        } else if fe {
            forEtter(d)
        } else {
            skriv(d, valgfri: false)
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

    // MARK: Tidslinja

    /// Hvor kortet ligger nå, i ord (også det VoiceOver leser)
    private func hvor(_ d: GyData, _ i: Int?) -> String {
        guard let i, let eldst = d.rekke.first, let nyest = d.rekke.last else { return T(d, "Dra kortet inn i rekka di", "Drag the card into your row") }
        if i <= 0 { return T(d, "Eldst: før ", "Oldest: before ") + String(eldst.y) }
        if i >= d.rekke.count { return T(d, "Nyest: etter ", "Newest: after ") + String(nyest.y) }
        return T(d, "Mellom ", "Between ") + String(d.rekke[i - 1].y) + T(d, " og ", " and ") + String(d.rekke[i].y)
    }
    /// Et kort i rekka: året stort, artist – tittel ved siden av. Stiplet = «her hørte den hjemme» etter en bom.
    private func radKort(_ k: GyKortet, merke: String = "", stiplet: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(String(k.y)).font(.archivo(24, vekt: 900)).monospacedDigit()
            Text(k.a.isEmpty && k.t.isEmpty ? "" : k.a + " – " + k.t).font(.archivo(13, vekt: 700)).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if !merke.isEmpty {
                Text(merke.uppercased()).font(.archivo(10, vekt: 900)).foregroundColor(morkBlekk).lineLimit(1).fixedSize()
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 4).fill(stiplet ? mint : lys)).overlay(RoundedRectangle(cornerRadius: 4).stroke(morkBlekk, lineWidth: 2))
            }
        }
        .foregroundColor(stiplet ? blekk : morkBlekk)
        .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: kortH)
        .background(RoundedRectangle(cornerRadius: 8).fill(stiplet ? Color.clear : (k.ny ? gul : Color.white)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(stiplet ? blekk : morkBlekk, style: StrokeStyle(lineWidth: 3, dash: stiplet ? [6, 4] : [])))
        .accessibilityElement(children: .combine)
    }
    /// Kortet som skal plasseres: bare platemerket og «?» – verken artist, tittel eller år. Pilene flytter det uten å dra.
    private func nyttKort(_ d: GyData, laast: Bool) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(vinyl)
                Circle().fill(gul).frame(width: 12, height: 12)
                Circle().stroke(morkBlekk, lineWidth: 2)
            }
            .frame(width: 30, height: 30).accessibilityHidden(true)
            Text("?").font(.archivo(26, vekt: 900)).accessibilityHidden(true)
            Text((T(d, "Sang ", "Song ") + String(d.sangNr)).uppercased()).font(.archivo(12, vekt: 900)).lineLimit(1)
                .accessibilityLabel(T(d, "Sangen som spiller. ", "The song playing. ") + hvor(d, laast ? d.mitt?.plass : m.plass))
            Spacer(minLength: 4)
            if !laast {
                pil("chevron.up", T(d, "Flytt opp, eldre", "Move up, older"), av: m.plass == nil || m.plass == 0) { m.flytt(-1) }
                pil("chevron.down", m.plass == nil ? T(d, "Legg øverst i rekka", "Put at the top of the row") : T(d, "Flytt ned, nyere", "Move down, newer"), av: m.plass == d.rekke.count) { m.flytt(1) }
            }
        }
        .foregroundColor(morkBlekk)
        .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: kortH)
        .background(RoundedRectangle(cornerRadius: 8).fill(laast ? gul : oransje)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 8).fill(morkBlekk).offset(x: 4, y: 4).opacity(laast ? 0 : 1))
    }
    private func pil(_ symbol: String, _ navn: String, av: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .black)).foregroundColor(morkBlekk).frame(width: 44, height: 40)
                .background(RoundedRectangle(cornerRadius: 6).fill(lys)).overlay(RoundedRectangle(cornerRadius: 6).stroke(morkBlekk, lineWidth: 2))
                .opacity(av ? 0.35 : 1)
        }
        .buttonStyle(.plain).disabled(av).accessibilityLabel(navn)
    }
    /// Rekka uten noe å dra: før sangen starter, etter at du har låst, og ved fasiten (med det stiplede kortet etter en bom)
    private func rekkeStille(_ d: GyData, _ etikett: String, plass: Int?, spok: GyKortet?, spokI: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(etikett.uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
            ForEach(0...d.rekke.count, id: \.self) { i in
                if plass == i { nyttKort(d, laast: true) }
                if let s = spok, spokI == i { radKort(s, merke: T(d, "Skulle hit", "Went here"), stiplet: true) }
                if i < d.rekke.count { radKort(d.rekke[i], merke: d.rekke[i].ny ? T(d, "Nytt kort", "New card") : "") }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    /// Rekka mens sangen spiller: kortet dras med fingeren, og rekka åpner en luke der det lander. Slipp, og det ligger der til
    /// du drar det igjen. Alt er plassert med faste steg, så kortene under kan gli unna uten at noe hopper.
    private func rekka(_ d: GyData, _ ruller: ScrollViewProxy) -> some View {
        let n: Int = d.rekke.count
        let drar: Bool = dra != nil
        let aktiv: Int? = drar ? draSlot : m.plass
        let topp: CGFloat = steg + 50          // brettet øverst, så linja som sier hvor kortet ligger
        let hvile: CGFloat = aktiv.map { topp + CGFloat($0) * steg } ?? 0
        let kortY: CGFloat = dra.map { $0 - grep - radTopp } ?? hvile
        let fjaer: Animation? = rolig ? nil : .spring(response: 0.26, dampingFraction: 0.84)
        return ZStack(alignment: .topLeading) {
            // Usynlige luker i vanlig layout: de gir høyden, og noe å rulle til når kortet dras mot kanten
            VStack(spacing: 0) {
                Color.clear.frame(height: topp)
                ForEach(0...n, id: \.self) { i in Color.clear.frame(height: steg).id("gy-luke-\(i)") }
            }
            // Brettet kortet ligger på før det er lagt i rekka
            RoundedRectangle(cornerRadius: 8).strokeBorder(blekk.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [5, 4])).frame(height: kortH)
                .overlay(Text(aktiv == nil ? "" : T(d, "Dra kortet for å flytte det", "Drag the card to move it")).font(.archivo(13, vekt: 700)).opacity(0.6))
            Text(hvor(d, aktiv)).font(.archivo(15, vekt: 900)).frame(maxWidth: .infinity).frame(height: 26).offset(y: steg + 2)
            Text(T(d, "Rekka di · eldst øverst", "Your row · oldest on top").uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6).offset(y: steg + 30)
            // Luka som står åpen mens kortet dras
            if drar, let a = aktiv {
                RoundedRectangle(cornerRadius: 8).strokeBorder(blekk.opacity(0.5), style: StrokeStyle(lineWidth: 3, dash: [6, 4])).frame(height: kortH)
                    .offset(y: topp + CGFloat(a) * steg)
            }
            ForEach(d.rekke) { k in
                let under: Bool = aktiv.map { k.id >= $0 } ?? false
                radKort(k).offset(y: topp + CGFloat(k.id + (under ? 1 : 0)) * steg).animation(fjaer, value: aktiv)
            }
            nyttKort(d, laast: false)
                .rotationEffect(.degrees(drar && !rolig ? -1.5 : 0))
                .offset(y: kortY)
                .animation(drar ? nil : fjaer, value: kortY)
                .zIndex(2)
                .highPriorityGesture(DragGesture(minimumDistance: 3, coordinateSpace: .global)
                    .onChanged { v in
                        if dra == nil { grep = v.startLocation.y - radTopp - hvile; draSlot = m.plass; fokus = nil }
                        dra = v.location.y
                        // Midten av kortet avgjør luka. Over rekka: tilbake på brettet.
                        let midt: CGFloat = v.location.y - grep - radTopp + kortH / 2
                        var slot: Int? = nil
                        if midt >= topp - kortH / 4 {
                            var s: Int = 0
                            for j in 0..<n where topp + CGFloat(j) * steg + kortH / 2 + steg / 2 < midt { s += 1 }
                            slot = s
                        }
                        if slot != draSlot {
                            draSlot = slot
                            Haptikk.trykk(.light)
                            if let s = slot { withAnimation(fjaer) { ruller.scrollTo("gy-luke-\(s)") } }
                        }
                    }
                    .onEnded { _ in
                        let s: Int? = draSlot
                        dra = nil
                        draSlot = nil
                        m.legg(s)
                    })
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        // Toppen av rekka på skjermen: følger med når siden ruller, så kortet blir under fingeren
        .background(GeometryReader { g in Color.clear.onChange(of: g.frame(in: .global).minY, initial: true) { _, ny in radTopp = ny } })
    }
    /// «7 av 8 kort» med ei rute for hvert kort fram til målet
    private func teller(_ d: GyData, _ n: Int, _ tekst: String) -> some View {
        kort(VStack(alignment: .leading, spacing: 8) {
            (Text("\(n)" + T(d, " av ", " of ") + "\(d.mal)" + T(d, " kort", " cards")).font(.archivo(20, vekt: 900)) + Text("  " + tekst).font(.archivo(13, vekt: 700)))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 3) {
                ForEach(0..<max(d.mal, 1), id: \.self) { i in
                    RoundedRectangle(cornerRadius: 2).fill(i < n ? mint : Color.clear).overlay(RoundedRectangle(cornerRadius: 2).stroke(blekk, lineWidth: 2)).frame(height: 10)
                }
            }
            .accessibilityHidden(true)
        }.frame(maxWidth: .infinity, alignment: .leading))
    }
    /// Riktig (mint) eller feil (rosa), med det lille over og forklaringen under
    private func dom(_ over: String, _ stort: String, _ under: String, bra: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !over.isEmpty { Text(over.uppercased()).font(.archivo(12, vekt: 900)).fixedSize(horizontal: false, vertical: true) }
            Text(stort.uppercased()).font(.archivo(28, vekt: 900)).lineLimit(2).minimumScaleFactor(0.6)
            if !under.isEmpty { Text(under).font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true) }
        }
        .foregroundColor(morkBlekk).padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(bra ? mint : rosa)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 4, y: 4))
    }
    private func beskjed(_ fet: String, _ resten: String) -> some View {
        kort((Text(fet + " ").font(.archivo(15, vekt: 900)) + Text(resten).font(.archivo(15, vekt: 700)))
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity))
    }
    private func gulLapp(_ tekst: String) -> some View {
        Text(tekst.uppercased()).font(.archivo(19, vekt: 900)).foregroundColor(morkBlekk).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8).fill(gul)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
    }
    /// De med færrest kort tar tre slurker til slutt
    private func sistLinje(_ d: GyData) -> String {
        if d.sistNavn.isEmpty { return "" }
        let flere: Bool = d.sistNavn.count > 1
        let du: Bool = !flere && d.sistNavn.first == T(d, "Du", "You")
        return navnene(d, d.sistNavn) + (flere ? T(d, " har færrest kort og tar tre slurker hver.", " have the fewest cards and take three sips each.")
            : du ? T(d, " har færrest kort og tar tre slurker.", " have the fewest cards and take three sips.")
            : T(d, " har færrest kort og tar tre slurker.", " has the fewest cards and takes three sips."))
    }
    /// Ved fasiten i Tidslinja: er det avgjort, eller blir det en ekstra sang?
    @ViewBuilder private func avgjort(_ d: GyData) -> some View {
        if d.avgjort {
            let best: Int = d.tavle.first?.sum ?? d.mal
            let du: Bool = d.vinnerNavn.count == 1 && d.jegVant
            gulLapp(d.vinnerNavn.count > 1 ? navnene(d, d.vinnerNavn) + T(d, " deler seieren!", " share the win!")
                : navnene(d, d.vinnerNavn) + (du ? T(d, " har ", " have ") : T(d, " har ", " has ")) + ord(d, best) + (du ? T(d, " kort og vinner!", " cards and win!") : T(d, " kort og vinner!", " cards and wins!")))
            if !d.sistNavn.isEmpty { Text(sistLinje(d)).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
        } else if d.ekstra {
            gulLapp(T(d, "Likt i toppen! Én ekstra sang avgjør.", "Tied at the top! One extra song decides."))
        }
    }

    // MARK: Før eller etter

    /// Forrige sang som kort med årstall (første sang: et år trukket fra lista)
    private func forrigeKort(_ d: GyData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((d.forrigeNavn.isEmpty ? T(d, "Første sang måles mot", "The first song is measured against") : T(d, "Forrige sang", "Previous song")).uppercased()).font(.archivo(11, vekt: 900)).opacity(0.6)
            HStack(spacing: 10) {
                Text(String(d.forrigeAar)).font(.archivo(30, vekt: 900)).monospacedDigit()
                Text(d.forrigeNavn).font(.archivo(14, vekt: 700)).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 60)
            .background(RoundedRectangle(cornerRadius: 8).fill(gul)).overlay(RoundedRectangle(cornerRadius: 8).stroke(morkBlekk, lineWidth: 3))
            .accessibilityElement(children: .combine)
        }
    }
    /// To store knapper, valgfri artist og sang, og lås
    @ViewBuilder private func forEtter(_ d: GyData) -> some View {
        overskrift(T(d, "Kom denne før eller etter?", "Did this come before or after?"), "")
        HStack(spacing: 10) {
            valgKnapp(d, "for", T(d, "Før", "Before"), T(d, "eldre enn ", "older than ") + String(d.forrigeAar))
            valgKnapp(d, "etter", T(d, "Etter", "After"), T(d, "nyere enn ", "newer than ") + String(d.forrigeAar))
        }
        skriv(d, valgfri: true)
        stor(T(d, "Lås svaret", "Lock in")) { fokus = nil; m.las() }
            .disabled(m.valg.isEmpty).opacity(m.valg.isEmpty ? 0.45 : 1)
        HStack(spacing: 6) {
            regel(T(d, "Riktig", "Right"), T(d, "1 poeng", "1 point"))
            regel(T(d, "Feil", "Wrong"), T(d, "en slurk", "one sip"))
            regel(T(d, "3 på rad", "3 in a row"), T(d, "del ut tre", "hand out three"))
        }
        Text((d.rad > 0 ? T(d, "Du har ", "You have ") + ord(d, d.rad) + T(d, d.rad == 1 ? " riktig på rad. " : " riktige på rad. ", " right in a row. ") : "") + T(d, "Samme år teller som riktig.", "The same year counts as right."))
            .font(.archivo(14, vekt: 700)).opacity(0.75).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
    private func valgKnapp(_ d: GyData, _ v: String, _ stort: String, _ lite: String) -> some View {
        let valgt: Bool = m.valg == v
        return Button(action: { m.velg(v) }) {
            VStack(spacing: 6) {
                Text(stort.uppercased()).font(.archivo(34, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                Text(lite).font(.archivo(13, vekt: 700)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 8).frame(maxWidth: .infinity).frame(height: 100)
            .background(RoundedRectangle(cornerRadius: 10).fill(valgt ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: valgt ? 2 : 4, y: valgt ? 2 : 4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(stort + ", " + lite).accessibilityAddTraits(valgt ? .isSelected : [])
    }
    private func regel(_ fet: String, _ tekst: String) -> some View {
        VStack(spacing: 2) {
            Text(fet.uppercased()).font(.archivo(10, vekt: 900))
            Text(tekst).font(.archivo(12, vekt: 700)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.vertical, 8).padding(.horizontal, 4).frame(maxWidth: .infinity)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(blekk, lineWidth: 2))
    }

    /// Plata på oransje bunn, og hvor lyden kommer fra (bare verten trenger å vite det)
    private func scene(_ d: GyData) -> some View {
        let spiller: Bool = d.spilt > 0 && d.fase == "lytt"
        let tekst: String
        if d.maate == "tidslinje" { tekst = spiller ? T(d, "Hør etter. Hvor i rekka di hører den hjemme?", "Listen. Where in your row does it belong?") : T(d, "Riktig luke: kortet er ditt. Feil luke: en slurk.", "Right slot: the card is yours. Wrong slot: one sip.") }
        else if d.maate == "foretter" { tekst = spiller ? T(d, "Hør etter. Kom den før eller etter?", "Listen. Did it come before or after?") : T(d, "Riktig: ett poeng. Feil: en slurk. Tre på rad: del ut tre.", "Right: one point. Wrong: one sip. Three in a row: hand out three.") }
        else { tekst = spiller ? T(d, "Hør etter. Hvem er det, hva heter sangen, og når kom den ut?", "Listen. Who is it, what is the song, and when did it come out?") : T(d, "Artist, sang og riktig år gir ett poeng hver. Alle tre riktige: del ut tre.", "Artist, song and the right year give one point each. All three right: hand out three.") }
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
            // Hvilke år lista dekker, så ingen gjetter utenfor
            if let mu = d.musikk {
                Text(mu.navn + ": " + (mu.mest ? T(d, "de fleste er fra ", "most are from ") : T(d, "alle er fra ", "all are from ")) + "\(mu.fra)–\(mu.til)")
                    .font(.archivo(13, vekt: 700)).opacity(0.7).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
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
    /// I Tidslinja og Før eller etter er feltene valgfrie: begge riktig = del ut en slurk.
    private func skriv(_ d: GyData, valgfri: Bool) -> some View {
        kort(VStack(alignment: .leading, spacing: 10) {
            if valgfri {
                (Text(T(d, "Vet du hvem det er? ", "Know who it is? ")).font(.archivo(13, vekt: 900)) + Text(T(d, "Artist og sang riktig: del ut en slurk. Du kan la det stå tomt.", "Artist and song right: hand out a sip. You can leave it empty.")).font(.archivo(13, vekt: 600)))
                    .fixedSize(horizontal: false, vertical: true)
            }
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
        let nye: Bool = d.maate == "tidslinje" || d.maate == "foretter"
        if d.maate == "tidslinje" { fasitTidslinja(d, f) }
        else if d.maate == "foretter" { fasitForEtter(d, f) }
        else { tidslinje(d, f) }
        kort(VStack(spacing: 0) {
            ForEach(d.rader) { r in
                HStack(alignment: .top, spacing: 8) {
                    Figur(r.png, 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.tekst).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true)
                        if r.svart && (!nye || !r.a.isEmpty || !r.t.isEmpty) { linje(d, r, utenAar: nye).font(.archivo(13, vekt: 700)).fixedSize(horizontal: false, vertical: true) }
                        if d.vert && r.svart && !nye {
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
            stor(d.avgjort ? T(d, "Se resultatet", "See the result") : T(d, "Neste sang", "Next song")) { m.neste() }
            lenke(T(d, "Spill sangen igjen", "Play the song again")) { m.spill() }
        } else {
            Text(d.vertNavn + (d.avgjort ? T(d, " trykker «Se resultatet»", " taps “See the result”") : T(d, " trykker «Neste sang»", " taps “Next song”"))).font(.archivo(14, vekt: 700)).opacity(0.7)
        }
    }

    /// Tidslinja ved fasiten: riktig luke = kortet ligger i rekka. Feil = rekka er som før, og et stiplet kort viser hvor sangen hørte hjemme.
    @ViewBuilder private func fasitTidslinja(_ d: GyData, _ f: GyFasit) -> some View {
        let n: Int = d.rekke.count
        if let r = d.rader.first(where: { $0.id == d.megId }) {
            if r.rett {
                dom(T(d, "Kortet er ditt", "The card is yours"), T(d, "Riktig luke!", "Right slot!"), "", bra: true)
            } else {
                dom(hvorLa(d, r), r.svart ? T(d, "Feil luke", "Wrong slot") : T(d, "Ikke plassert", "Not placed"), T(d, "Ta en slurk. Kortet går ut av spillet.", "Take a sip. The card leaves the game."), bra: false)
            }
            delUtLinje(d, r)
            let igjen: Int = d.mal - n
            let spok: GyKortet? = r.rett ? nil : GyKortet(id: -1, y: f.aar, a: f.artist, t: f.tittel)
            rekkeStille(d, T(d, "Rekka di · eldst øverst", "Your row · oldest on top"), plass: nil, spok: spok, spokI: d.rekke.filter { $0.y < f.aar }.count)
            teller(d, n, r.rett ? (igjen <= 0 ? T(d, "Rekka er full.", "The row is full.") : igjen == 1 ? T(d, "Ett kort igjen.", "One card to go.") : String(igjen) + T(d, " kort igjen.", " cards to go.")) : T(d, "Rekka di er som før.", "Your row is as before."))
        }
        avgjort(d)
    }
    /// «Du la den mellom 1977 og 1989» (rekka er uendret etter en bom, så plassen peker fortsatt riktig)
    private func hvorLa(_ d: GyData, _ r: GyRad) -> String {
        guard r.svart, let p = r.plass, let eldst = d.rekke.first, let nyest = d.rekke.last else { return T(d, "Du plasserte den ikke", "You did not place it") }
        if p <= 0 { return T(d, "Du la den før ", "You put it before ") + String(eldst.y) }
        if p >= d.rekke.count { return T(d, "Du la den etter ", "You put it after ") + String(nyest.y) }
        return T(d, "Du la den mellom ", "You put it between ") + String(d.rekke[p - 1].y) + T(d, " og ", " and ") + String(d.rekke[p].y)
    }
    /// Slurkene du deler ut i de nye måtene: artist og sang riktig, og tre på rad i Før eller etter
    @ViewBuilder private func delUtLinje(_ d: GyData, _ r: GyRad) -> some View {
        if r.delUt > 0 {
            Text((r.pa && r.pt ? T(d, "Artist og sang riktig. ", "Artist and song right. ") : "") + (r.rad >= 3 ? T(d, "Tre på rad. ", "Three in a row. ") : "") + T(d, "Du deler ut ", "You hand out ") + String(r.delUt) + ".")
                .font(.archivo(14, vekt: 900)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
    }
    /// Før eller etter ved fasiten: hva som var riktig, og hvordan det gikk med deg
    @ViewBuilder private func fasitForEtter(_ d: GyData, _ f: GyFasit) -> some View {
        let svaret: String = f.aar == d.forrigeAar ? T(d, "samme år – begge svar er riktige", "same year – both answers are right") : f.aar < d.forrigeAar ? T(d, "før", "before") : T(d, "etter", "after")
        Text(String(d.forrigeAar) + " → " + String(f.aar) + ": " + svaret).font(.archivo(14, vekt: 800)).opacity(0.75).multilineTextAlignment(.center)
        if let r = d.rader.first(where: { $0.id == d.megId }) {
            let sa: String = r.svart ? T(d, "Du sa ", "You said ") + (r.valg == "for" ? T(d, "før", "before") : T(d, "etter", "after")) : T(d, "Du svarte ikke", "You did not answer")
            if r.rett {
                let paaRad: String = r.rad >= 3 ? T(d, "Tre på rad: del ut tre.", "Three in a row: hand out three.") : r.rad == 1 ? T(d, "Én riktig på rad.", "One right in a row.") : ord(d, r.rad).capitalized + T(d, " riktige på rad.", " right in a row.")
                dom(sa, T(d, "Riktig! +1 poeng", "Right! +1 point"), paaRad, bra: true)
            } else {
                dom(sa, T(d, "Feil", "Wrong"), T(d, "Ta en slurk.", "Take a sip."), bra: false)
            }
            delUtLinje(d, r)
        }
    }

    /// Hva en spiller skrev, felt for felt: «Beatles ✓ · Hey Jud ✓ · 1967 ✗»
    private func linje(_ d: GyData, _ r: GyRad, utenAar: Bool = false) -> Text {
        func del(_ s: String, _ tom: String, _ ok: Bool) -> Text {
            if s.isEmpty { return Text(tom).foregroundColor(blekk.opacity(0.45)) }
            return Text(s) + Text(ok ? " ✓" : " ✗").foregroundColor(ok ? gronn : rust)
        }
        let aar: String = r.aar.map { String($0) } ?? ""
        let toFelt: Text = del(r.a, T(d, "artist", "artist"), r.pa) + Text(" · ") + del(r.t, T(d, "sang", "song"), r.pt)
        return utenAar ? toFelt : toFelt + Text(" · ") + del(aar, T(d, "år", "year"), r.py)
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
            let treff: String = d.maate == "aar" && best.treff > 0 ? " · " + T(d, "alt riktig ", "all right ") + "\(best.treff)" + T(d, best.treff == 1 ? " gang" : " ganger", best.treff == 1 ? " time" : " times") : ""
            let delt: Bool = d.vinnerNavn.count > 1
            VStack(spacing: 6) {
                Text((delt ? T(d, "Delt seier", "Shared win") : T(d, "Vinner i kveld", "Tonight's winner")).uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
                Figur(best.png, 84)
                Text(delt ? navnene(d, d.vinnerNavn) : best.navn).font(.archivo(28, vekt: 900)).lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                Text("\(best.sum)" + enhet(d, best.sum) + (d.maate == "tidslinje" ? T(d, " i riktig rekkefølge", " in the right order") : "") + treff).font(.archivo(14, vekt: 800))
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
                        Text("\(p.sum)" + (d.maate == "tidslinje" ? T(d, " kort", p.sum == 1 ? " card" : " cards") : T(d, " poeng", " pts"))).font(.archivo(15, vekt: 900))
                    }
                    .padding(.vertical, 7)
                }
            })
        }
        if !d.sistNavn.isEmpty {
            Text(sistLinje(d)).font(.archivo(14, vekt: 800)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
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

    private func stopp() { henter?.cancel(); henter = nil; spiller?.pause(); if spiller != nil { Lyd.musikk(false) }; spiller = nil }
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
        Lyd.musikk(true)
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
