import SwiftUI
import UIKit
import WebKit

// Appen eier rommet selv. Før laget nettsiden rommet (window.__mvStart), fulgte det og sa hvilken skjerm som skulle vises
// (mv-skjerm); nå gjør RomStyring det med RomKlient: lag rom, bli med, tilbake til rommet, lobbyen med lekene, hvilken
// lek som står på skjermen, og rommets egne knapper (Stua, Mer, Del ut, Inviter, Forlat). Lekeskjermene er de samme –
// de leser rommet selv (LekKobling) og får bare plassen i rommet herfra.
//
// Gjengkvelden fra gjengkortet eies også av appen: kontoen (som fortsatt bor i nettvisningen) ber /api/gjeng om rommet,
// og appen går inn selv, slipper inn gjester, og vinneren velger regel til lovboka herfra.

/// Et trykk på en av rommets egne knapper fra en lek (Stua, Mer, Del ut, Inviter …). Eier appen rommet, tar RomStyring
/// det; ellers trykkes nettsidens egen knapp (window.__mvLek.trykk), som før.
func romTrykk(_ nett: WKWebView?, _ g: String, _ attrs: [String: String] = [:]) {
    MainActor.assumeIsolated {
        if RomStyring.delt.aktiv { RomStyring.delt.trykk(g, attrs); return }
        let pakke: [Any] = [g, attrs]
        guard let data = try? JSONSerialization.data(withJSONObject: pakke), let json = String(data: data, encoding: .utf8) else { return }
        nett?.evaluateJavaScript("window.__mvLek && window.__mvLek.trykk.apply(null, \(json))", completionHandler: nil)
    }
}

/// «Slik spiller dere»: reglene til leken som står på skjermen (ReglerData.swift, laget av scripts/bygg-regler.mjs)
enum Regler {
    private static func sann(_ v: JSONVerdi?) -> Bool {
        guard let v else { return false }
        return v != .null && v != .bool(false)
    }

    /// Nøkkelen i regeltabellen (reglerNokkel i rom.js)
    static func nokkel(_ s: JSONVerdi) -> String {
        let type: String = s["type"]?.tekst ?? ""
        guard type == "kort" else { return type }
        let lek: String = s["lek"]?.tekst ?? ""
        if lek == "ring-of-fire" { return sann(s["ring"]) ? "ringr" : "ring" }
        if sann(s["pek"]) { return "pekeleken" }
        if sann(s["aldri"]) || sann(s["svarPaa"]) { return "aldri" }
        if sann(s["ee"]) || lek == "enten-eller" { return "enten" }
        if sann(s["rr"]) || lek == "rygg-mot-rygg" { return "rygg" }
        if sann(s["ns"]) || lek == "nodt-eller-sannhet" { return "nodt" }
        if sann(s["kb"]) || lek == "kategorier" { return "kategori" }
        return "kort"
    }

    static func liste(_ s: JSONVerdi, engelsk: Bool) -> [String] {
        var ut: [String] = []
        for par in ReglerData.regler[nokkel(s)] ?? [] where par.count == 2 { ut.append(engelsk ? par[1] : par[0]) }
        return ut
    }
}

/// Kortene denne telefonen har sett (bd_sett i rom.js), så neste kveld gir nye kort først. Sendes med når verten
/// starter en lek eller deler ut kortene på nytt.
enum SetteKort {
    private static let nokkel: String = "mv_sett"
    private static func alle() -> [String: [String]] { UserDefaults.standard.dictionary(forKey: nokkel) as? [String: [String]] ?? [:] }

    static func liste(_ lek: String) -> [String] { Array((alle()[lek] ?? []).suffix(1500)) }

    static func merk(_ lek: String, _ id: String) {
        guard !lek.isEmpty, !id.isEmpty else { return }
        var x: [String: [String]] = alle()
        var l: [String] = x[lek] ?? []
        guard !l.contains(id) else { return }
        l.append(id)
        if l.count > 1500 { l.removeFirst(l.count - 1500) }
        x[lek] = l
        UserDefaults.standard.set(x, forKey: nokkel)
    }
}

/// En lek i lobbyens liste (lekelista fra serveren: id, navn, om, moduser, pluss, test)
struct RomLek: Identifiable, Equatable {
    struct Modus: Identifiable, Equatable {
        let v: String
        let t: String
        var id: String { v }
    }
    let id: String
    let navn: String
    let om: String
    let moduser: [Modus]
    let pluss: Bool
    let test: Bool

    init?(_ j: JSONVerdi) {
        guard let id = j["id"]?.tekst, !id.isEmpty, let navn = j["navn"]?.tekst, j["skjult"]?.bool != true else { return nil }
        self.id = id
        self.navn = navn
        om = j["om"]?.tekst ?? ""
        var m: [Modus] = []
        for x in j["moduser"]?.liste ?? [] {
            if let v = x["v"]?.tekst, let t = x["t"]?.tekst { m.append(Modus(v: v, t: t)) }
        }
        moduser = m
        pluss = j["pluss"]?.bool ?? false
        test = j["test"]?.bool ?? false
    }
}

/// En i rommet, slik lobbyen og Stua-arket viser dem
struct RomFolk: Identifiable, Equatable {
    let id: String
    let navn: String
    let png: String
    let slurker: Int
    let vert: Bool
    let meg: Bool
    /// Med over nett (ikke i samme rom som verten)
    var nett: Bool = false
}

/// En gjest som venter på å bli sluppet inn i gjengkvelden (bare verten og medlemmene får lista)
struct RomVenter: Identifiable, Equatable {
    let id: String
    let navn: String
}

@MainActor
@Observable
final class RomLobbyModell {
    var kode = ""
    var engelsk = false
    var erVert = false
    var vertNavn = ""
    var folk: [RomFolk] = []
    var leker: [RomLek] = []
    /// Leken som står øverst i lekvelgeren: den første i denne rekkefølgen som passer antallet i rommet (og Pluss-lekene bare når rommet har Pluss)
    /// Det som er spilt i kveld, foreslås ikke på nytt før alt som passer er spilt.
    var anbefalt: RomLek? {
        let n: Int = max(1, folk.count)
        var passer: [RomLek] = []
        for id in Blokk.forslagRekke {
            if let l = leker.first(where: { $0.id == id }), LekeData.romMin(id) <= n, !l.pluss || pluss { passer.append(l) }
        }
        return passer.first(where: { !spilt.contains($0.navn) }) ?? passer.first ?? leker.first
    }
    /// Navnene på lekene som er spilt i kveld
    var spilt: [String] = []
    /// Gardinen: verten har dratt lekene opp over rommet. Ellers har rommet plassen, med en smal stripe nederst.
    /// (Trykktestene starter med lekene oppe, slik de alltid har stått.)
    var oppe: Bool = SjekkLogg.paa
    /// ⓘ på et lekkort: leken som vises med «Se en runde» og forklaringen
    var info: RomLek? = nil
    /// Kvelden er avsluttet (verten kan starte en ny lek)
    var ferdig = false
    /// Gjengkveld: du venter på å bli sluppet inn
    var venter = false
    var pluss = false
    /// Gjengkveld: navnet på gjengen (tom i et vanlig rom)
    var gjengNavn = ""
    /// Gjester som venter på å bli sluppet inn (tom for dem som ikke er vert eller medlem)
    var ventende: [RomVenter] = []
    /// Du er invitert inn i gjengen, men er ikke medlem ennå: «logg-inn» (ingen konto på telefonen) eller «ikke-medlem»
    var gjengStatus = ""
    var invitert = false
    /// Leken som er på vei til å starte (id), ellers tom
    var travel = ""
    var feil = ""
    /// Leken du kom fra («Spill i rommet» på en lekeside): den står øverst i lista. Tom ellers.
    var onsket = ""
    /// «Inviter»-arket (avgangstavla med romkoden) står oppe
    var visInviter = false
    /// Du kom inn fra en delt lenke: «Sitter du sammen med verten?» ligger over festen til du har svart
    var spoerNett = false
    /// PIN-koden TV-en spør etter (bare verten får den, etter «Vis på TV»)
    var skjermPin = ""
    /// TV-en er koblet til denne telefonen (AirPlay eller kabel) og viser storskjermen
    var tvKoblet = false
    /// Det som er sagt i festen (de siste meldingene), og hvor langt du har sett. visPrat = Stua-arket er oppe under en lek.
    var prat: [PratMelding] = []
    var visPrat = false
    @ObservationIgnored private var pratLest = -1
    /// Meldinger fra andre som har kommet siden du sist så på praten
    var ulest = 0

    /// Praten er sett: alt som står der nå, er lest
    func lesPrat() { pratLest = prat.last?.id ?? 0; if ulest != 0 { ulest = 0 } }

    func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    func sett(_ t: RomTilstand, leker liste: JSONVerdi?, lang: String) {
        engelsk = lang == "en"
        if kode != t.kode { kode = t.kode; feil = ""; pratLest = -1 }
        erVert = t.jegErVert
        var pl: [PratMelding] = []
        for x in t.raa["prat"]?.liste ?? [] {
            guard let tekst = x["t"]?.tekst, !tekst.isEmpty else { continue }
            // Blokkerte (og de som har blokkert deg) synes ikke i praten
            if let fra = x["fra"]?.tekst, fra != t.meg, Trygg.delt.erSkjult(spiller: fra) { continue }
            pl.append(PratMelding(id: Int(x["nr"]?.tall ?? 0), navn: x["navn"]?.tekst ?? "", tekst: tekst, meg: x["fra"]?.tekst == t.meg))
        }
        if pl != prat { prat = pl }
        // Det som sto der da du kom inn, teller ikke som ulest
        // … og det som blir sagt mens du ser rommet (festen, eller Stua-arket under en lek), er sett
        let iLek: Bool = t.spill != nil && t.spill != .null
        if pratLest < 0 || visPrat || !iLek { pratLest = pl.last?.id ?? 0 }
        let nyePrat: Int = pl.filter { $0.id > pratLest && !$0.meg }.count
        if nyePrat != ulest { ulest = nyePrat }
        vertNavn = t.spiller(t.vert)?.navn ?? ""
        ferdig = (t.raa["ferdig"]?.tall ?? 0) > 0
        var sp: [String] = []
        for x in t.raa["historikk"]?.liste ?? [] { if let n = x.tekst { sp.append(n) } }
        if sp != spilt { spilt = sp }
        venter = t.venter
        pluss = t.raa["pluss"]?.objekt != nil
        gjengNavn = t.raa["gjeng"]?["navn"]?.tekst ?? ""
        let pin: String = t.raa["skjermPin"]?.tekst ?? ""
        if pin != skjermPin { skjermPin = pin }
        var vl: [RomVenter] = []
        for x in t.raa["venter"]?.liste ?? [] {
            if let id = x["id"]?.tekst, !id.isEmpty { vl.append(RomVenter(id: id, navn: x["navn"]?.tekst ?? "")) }
        }
        if vl != ventende { ventende = vl }
        let jeg: RomSpiller? = t.spiller(t.meg)
        invitert = !gjengNavn.isEmpty && jeg != nil && jeg?.medlem != true && (jeg?.invitert == true || t.jegErVert)
        let hoder: [String: [String: String]] = FigurTegner.hoder(t)
        var nye: [RomFolk] = []
        for p in t.spillere {
            nye.append(RomFolk(id: p.id, navn: p.navn, png: hoder[p.id]?["n"] ?? "", slurker: p.slurker, vert: p.id == t.vert, meg: p.id == t.meg, nett: p.nett))
        }
        if nye != folk { folk = nye }
        var l: [RomLek] = []
        for x in liste?.liste ?? [] { if let lek = RomLek(x) { l.append(lek) } }
        if !onsket.isEmpty, let i = l.firstIndex(where: { $0.id == onsket }), i > 0 { let forst: RomLek = l.remove(at: i); l.insert(forst, at: 0) }
        if l != leker { leker = l }
    }

    /// Verten starter en lek
    /// Leken har flere varianter (snill/drøy, uke, tiår): verten velger i appens meny
    func velgVariant(_ l: RomLek) {
        MenyVis.vis(l.navn, under: T("Velg variant", "Pick a variant"), lukk: T("Lukk", "Close")) { liste in
            for modus in l.moduser { liste.valg(modus.t, "play.fill") { self.start(l, modus: modus.v) } }
        }
    }

    func start(_ l: RomLek, modus: String) {
        guard travel.isEmpty else { return }
        travel = l.id
        feil = ""
        info = nil
        Haptikk.trykk(.medium)
        let handling: [String: Any] = ["handling": "start", "lek": l.id, "modus": modus, "sett": SetteKort.liste(l.id)]
        Task {
            // Pluss-lekene: serveren sjekker kontoen til verten når leken starter
            await RomStyring.delt.hentInnlogging()
            do {
                _ = try await RomKlient.delt.gjor(handling)
                Haptikk.melding(.success)
            } catch {
                let f: RomFeil? = error as? RomFeil
                feil = f?.melding ?? T("Fikk ikke startet leken.", "Couldn’t start the game.")
                Haptikk.melding(.error)
                // Lista er lang: beskjeden kommer nederst på skjermen, ikke bare under kortene
                if f?.kode != "pluss" { SkallViewController.delt?.visToast(feil) }
                // Leken krever Pluss hos verten: tilbudet kommer opp. Etter kjøpet starter neste trykk leken.
                if f?.kode == "pluss" { SkallViewController.delt?.visPlussFraRom() }
            }
            travel = ""
        }
    }
}

@MainActor
@Observable
final class RomStyring {
    static let delt = RomStyring()

    /// Appen lager og følger rommene selv. Simulator-sjekken (MV_SJEKK=1) går fortsatt gjennom nettsidens rom til
    /// trykktestene er skrevet om, med mindre MV_EGETROM=1.
    nonisolated static let paa: Bool = {
        let env: [String: String] = ProcessInfo.processInfo.environment
        return env["MV_SJEKK"] != "1" || env["MV_EGETROM"] == "1"
    }()

    /// Rommet eies av appen akkurat nå (laget eller åpnet fra den native forsiden)
    private(set) var aktiv = false
    let lobby = RomLobbyModell()
    /// Skallet viser skjermen («start», «romlobby», «ou», «kort» …) med dataene lekene trenger (plassen i rommet)
    @ObservationIgnored var vis: ((String, [String: Any]) -> Void)? = nil
    @ObservationIgnored private var sistNokkel = ""
    @ObservationIgnored private weak var ark: UIViewController?
    /// Til lydene som følger rommet: var det min tur, hvilken fase, og hvor mange slurker hadde jeg sist
    @ObservationIgnored private var varMinTur = false
    @ObservationIgnored private var sisteFase = ""
    @ObservationIgnored private var sisteSlurker = -1
    /// «Noen spanderer»: siste øyeblikk som er sett, køen som vises ett navn om gangen, og det du selv har kvittert for
    @ObservationIgnored private var skaalSett = -1
    @ObservationIgnored private var skaalKo: [SkaalOyeblikk] = []
    @ObservationIgnored private var skaalI = 0
    @ObservationIgnored private var skaalAv = 0
    @ObservationIgnored private var skaalGaar = false
    @ObservationIgnored private var skaalTv = false
    @ObservationIgnored private var skaalFikkNr = 0
    @ObservationIgnored private var skaalKvittert: Set<Int> = []
    /// Verten har fått vite hvorfor leken ikke gir vorskroner (sies én gang per rom)
    @ObservationIgnored private var kronerSagt = false
    /// Boblene over figurene i festen: siste reaksjon som er vist, og rommet den hørte til
    @ObservationIgnored private var sisteReak = -1
    @ObservationIgnored private var reakKode = ""
    /// Ring of Fire: trekket der du la bort det siste kortet (rofSkjult i rom.js) – da vises kortskjermen med «Hva nå?»
    @ObservationIgnored private var ringSkjult = -1
    /// Rommet (koden) der denne telefonen er forsøkt koblet til kontoen i gjengen («gjeng-meg»)
    @ObservationIgnored private var gjengSjekket = ""
    /// Romkoden fra en delt lenke (ikke QR-koden): blir du med der, spør appen om du sitter sammen med verten
    @ObservationIgnored var spoerKode = ""
    /// Denne telefonen var rommets høyttaler sist (beskjeden kommer én gang)
    @ObservationIgnored private var varHoyttaler = false
    /// Forrige oppdatering viste en lek (da kommer verten tilbake til lekene, ikke til rommet)
    @ObservationIgnored private var varILek = false
    private var rom: RomKlient { RomKlient.delt }

    /// Rommet du var i sist (koden), så forsiden kan tilby veien tilbake
    nonisolated static var sistRom: String {
        get { UserDefaults.standard.string(forKey: "mv_sist_rom") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "mv_sist_rom") }
    }
    /// Navnet ditt, husket på telefonen
    nonisolated static var navn: String {
        get { UserDefaults.standard.string(forKey: "mv_navn") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "mv_navn") }
    }

    private func T(_ no: String, _ en: String) -> String { rom.lang == "en" ? en : no }

    // MARK: Inn og ut av rommet

    func lag(navn: String, lang: String) async throws {
        overta(lang)
        // Innloggingen må være klar før rommet lages: da tar verten med seg figuren og leiligheten sin inn i festen
        await hentInnlogging()
        do {
            let t: RomTilstand = try await rom.lagRom(navn: navn)
            inne(t)
        } catch {
            slippOmUte()
            throw error
        }
    }

    /// Blir med i rommet – eller går tilbake til plassen din om telefonen husker den
    func bliMed(kode: String, navn: String, lang: String) async throws {
        let k: String = RomKlient.rensKode(kode)
        overta(lang)
        if RomKlient.lagretPlass(k) != nil, await rom.fortsett(kode: k), let t = rom.tilstand {
            inne(t)
            return
        }
        // Gjengkveld: med innloggingen kommer medlemmene rett inn, uten venterommet
        await hentInnlogging()
        let spoer: Bool = spoerKode == k
        spoerKode = ""
        do {
            let t: RomTilstand = try await rom.bliMed(kode: k, navn: navn)
            inne(t)
            if spoer && !t.jegErVert && !t.venter { spoerOmNett(t) }
        } catch {
            slippOmUte()
            throw error
        }
    }

    /// Gjengkvelden fra gjengkortet: serveren lager rommet (eller gir deg plass i kvelden som pågår) og varsler gjengen.
    /// Kallet går med kontoen i appen (Konto.swift); rommet går appen inn i selv.
    func startGjeng(id: String, navn: String, lang: String) async throws {
        let l: String = lang == "en" ? "en" : "no"
        func tekst(_ no: String, _ en: String) -> String { l == "en" ? en : no }
        Konto.delt.les()
        guard Konto.delt.innlogget else {
            throw RomFeil(kode: "logg-inn", melding: tekst("Logg inn for å spille med gjengen.", "Log in to play with your crew."), status: 401)
        }
        let kropp: [String: Any] = ["handling": "start-kveld", "id": id, "navn": navn, "rask": true, "leker": [String]()]
        let d: [String: Any] = await Konto.delt.api("api/gjeng", post: kropp, lang: l)
        let feil: String = d["feil"] as? String ?? ""
        if feil == "nett" { throw RomFeil(kode: "nett", melding: tekst("Fikk ikke kontakt. Prøv igjen.", "Couldn’t connect. Try again."), status: 0) }
        if feil == "logg-inn" {
            throw RomFeil(kode: "logg-inn", melding: tekst("Logg inn for å spille med gjengen.", "Log in to play with your crew."), status: 401)
        }
        let kode: String = d["kode"] as? String ?? ""
        let plass = RomKlient.Meg(id: d["id"] as? String ?? "", pollett: d["pollett"] as? String ?? "")
        guard feil.isEmpty, !kode.isEmpty, !plass.id.isEmpty, !plass.pollett.isEmpty else {
            let melding: String = d["melding"] as? String ?? ""
            throw RomFeil(kode: feil.isEmpty ? "server" : feil, melding: melding.isEmpty ? tekst("Det gikk ikke. Prøv igjen.", "That didn’t work. Try again.") : melding, status: 0)
        }
        overta(l)
        if await rom.gaaInn(kode: kode, meg: plass), let t = rom.tilstand {
            inne(t)
            return
        }
        slippOmUte()
        throw RomFeil(kode: "server", melding: tekst("Fikk ikke hentet rommet.", "Couldn’t load the room."), status: 0)
    }

    /// Tilbake til rommet du var i. Nei hvis rommet er borte eller telefonen ikke husker plassen.
    func fortsett(kode: String, lang: String) async -> Bool {
        let k: String = RomKlient.rensKode(kode)
        overta(lang)
        if await rom.fortsett(kode: k), let t = rom.tilstand {
            inne(t)
            return true
        }
        slippOmUte()
        if Self.sistRom == k { Self.sistRom = "" }
        return false
    }

    /// Ut av rommet på denne telefonen, tilbake til forsiden. `igjen`: koden til rommet verten kastet deg ut av –
    /// forsiden viser «Bli med igjen» med den.
    func forlat(melding: String = "", igjen: String = "") {
        guard aktiv else { return }
        aktiv = false
        rom.eier = nil
        rom.steget = nil
        rom.eierUte = nil
        Self.sistRom = ""
        sistNokkel = ""
        gjengSjekket = ""
        lobby.gjengStatus = ""
        lobby.onsket = ""
        lobby.visInviter = false
        lobby.spoerNett = false
        varHoyttaler = false
        EtasjeStyring.felles.festSlutt()
        rom.glem()
        Utdeling.delt.n = 0
        UIApplication.shared.isIdleTimerDisabled = false
        TvSkjerm.delt.url = nil
        tvBedt = false
        ark?.dismiss(animated: true)
        var d: [String: Any] = ["melding": melding]
        if !igjen.isEmpty { d["igjen"] = igjen }
        vis?("start", d)
    }

    /// Du forlater rommet selv: plassen din fjernes i rommet (figuren går ut hos de andre), og du står på forsiden.
    /// Går verten, tar en annen i rommet over som vert.
    func forlatSelv() {
        guard aktiv else { return }
        guard let t = rom.tilstand, !t.venter else { forlat(); return }
        rom.eierUte = nil   // svaret «du er ikke med lenger» skal ikke bli en feilmelding på forsiden
        Task { @MainActor [weak self] in
            let h: [String: Any] = ["handling": "forlat"]
            _ = try? await RomKlient.delt.gjor(h)
            self?.forlat()
        }
    }

    /// Verten tar en spiller ut av rommet – i festen eller midt i en lek. To valg i appens egen meny:
    /// «Kast ut» (ute nå, men kan bli med igjen med koden) og «Steng ute» (kommer ikke inn igjen – spør en gang til).
    func taUt(_ id: String, navn: String) {
        let under: String = T("Kastet ut kan bli med igjen med koden. Stengt ute kommer ikke inn igjen i dette rommet.",
                              "Kicked out can join again with the code. Banned can’t come back into this room.")
        MenyVis.vis(T("Ta ut ", "Take out ") + navn + "?", under: under, lukk: T("Avbryt", "Cancel")) { l in
            l.valg(T("Kast ut", "Kick out"), "rectangle.portrait.and.arrow.right") { [weak self] in
                let h: [String: Any] = ["handling": "kast-ut", "hvem": id]
                self?.gjor(h)
            }
            l.valg(T("Steng ute", "Ban"), "nosign", farlig: true) { [weak self] in self?.stengUte(id, navn: navn) }
        }
    }

    /// «Steng ute» kan ikke angres: ett spørsmål til først
    private func stengUte(_ id: String, navn: String) {
        let under: String = navn + T(" kommer ikke inn igjen i dette rommet. Det kan ikke angres.", " won’t be able to come back into this room. This can’t be undone.")
        MenyVis.vis(T("Stenge ", "Ban ") + navn + T(" ute?", "?"), under: under, lukk: T("Avbryt", "Cancel")) { l in
            l.valg(T("Ja, steng ute", "Yes, ban"), "nosign", farlig: true) { [weak self] in
                let h: [String: Any] = ["handling": "steng-ute", "hvem": id]
                self?.gjor(h)
            }
        }
    }

    /// «Ta ut en spiller» under Mer (også midt i en lek): først hvem, så de to valgene
    private func velgUt() {
        guard let t = rom.tilstand, t.jegErVert else { return }
        let andre: [RomSpiller] = t.spillere.filter { $0.id != t.vert }
        if andre.isEmpty { return }
        MenyVis.vis(T("Hvem skal ut?", "Who goes out?"), lukk: T("Avbryt", "Cancel")) { l in
            for p in andre {
                let id: String = p.id, navn: String = p.navn
                l.valg(navn, "person.fill") { [weak self] in self?.taUt(id, navn: navn) }
            }
        }
    }

    private func overta(_ lang: String) {
        rom.lang = lang == "en" ? "en" : "no"
        rom.eier = { [weak self] t in MainActor.assumeIsolated { self?.oppdater(t) } }
        // Et skritt i leiligheten: bare figurene flytter seg (lobbyen, lydene og leken står som de sto)
        rom.steget = { [weak self] t in MainActor.assumeIsolated { if self?.aktiv == true { EtasjeStyring.felles.fest(t) } } }
        // Rommet er utløpt eller verten tok deg ut: tilbake til forsiden med beskjeden fra serveren.
        // Kastet ut (ikke stengt ute): forsiden får koden, så «Bli med igjen» er ett trykk.
        rom.eierUte = { [weak self] in
            MainActor.assumeIsolated {
                let f: RomFeil? = RomKlient.delt.feil
                let grunn: String = f?.melding ?? ""
                let igjen: String = f?.ute == "kastet" ? RomStyring.sistRom : ""
                self?.forlat(melding: grunn, igjen: igjen)
            }
        }
    }

    private func slippOmUte() {
        guard !aktiv else { return }
        rom.eier = nil
        rom.steget = nil
        rom.eierUte = nil
    }

    private func inne(_ t: RomTilstand) {
        aktiv = true
        Self.sistRom = rom.kode
        sistNokkel = ""
        varMinTur = false; sisteFase = ""; sisteSlurker = -1; skaalSett = -1; skaalKo = []; skaalFikkNr = 0; skaalKvittert = []; kronerSagt = false; ringSkjult = -1
        oppdater(t)
        Task { await hentInnlogging() }
    }

    /// Innloggingen fra kontoen (Konto.swift), så serveren kan sjekke Pluss når verten starter en lek.
    /// Uten konto sendes ingenting.
    func hentInnlogging() async {
        Konto.delt.les()
        let t: String = Konto.delt.token
        rom.innlogging = t.isEmpty ? nil : (token: t, sky: true)
    }

    // MARK: Gjengkvelden

    /// Kobler denne telefonen til kontoen i gjengen (sjekkGjengMedlem i rom.js): da regnes du som medlem i rommet – ser
    /// dem som venter, kan slippe dem inn, og kvelden din havner i sesongtabellen. Én gang per rom, etter at du er inne.
    private func gjengSjekk(_ t: RomTilstand) {
        guard !t.venter, t.raa["gjeng"]?.objekt != nil, let jeg = t.spiller(t.meg), !jeg.medlem else { return }
        guard gjengSjekket != rom.kode else { return }
        gjengSjekket = rom.kode
        let kode: String = rom.kode
        Task {
            await hentInnlogging()
            guard aktiv, rom.kode == kode else { return }
            guard rom.innlogging != nil else { lobby.gjengStatus = "logg-inn"; return }
            let h: [String: Any] = ["handling": "gjeng-meg"]
            do {
                _ = try await rom.gjor(h)
                lobby.gjengStatus = ""
            } catch {
                lobby.gjengStatus = (error as? RomFeil)?.kode ?? "feil"
            }
        }
    }

    /// «Bli med i gjengen» for den som er sluppet inn som medlem (eller er verten): kontoen blir medlem
    func bliMedlem() {
        Haptikk.trykk(.medium)
        Task {
            await hentInnlogging()
            guard rom.innlogging != nil else {
                lobby.gjengStatus = "logg-inn"
                SkallViewController.delt?.visToast(T("Logg inn under Deg først.", "Log in under You first."))
                return
            }
            let h: [String: Any] = ["handling": "gjeng-meg", "bli": true]
            do {
                _ = try await rom.gjor(h)
                lobby.gjengStatus = ""
                Haptikk.melding(.success)
                SkallViewController.delt?.visToast(T("Velkommen i gjengen! 🤝", "Welcome to the crew! 🤝"))
            } catch {
                Haptikk.melding(.error)
                SkallViewController.delt?.visToast((error as? RomFeil)?.melding ?? T("Det gikk ikke.", "That didn’t work."))
            }
        }
    }

    /// Verten eller et medlem slipper inn en som venter – som gjest i kveld, eller invitert inn i gjengen
    func slippInn(_ hvem: String, medlem: Bool) {
        Haptikk.trykk(.medium)
        let h: [String: Any] = ["handling": "slipp-inn", "hvem": hvem, "som": medlem ? "medlem" : "gjest"]
        gjor(h)
    }

    func avvisInn(_ hvem: String) {
        Haptikk.trykk()
        let h: [String: Any] = ["handling": "avvis-inn", "hvem": hvem, "som": "gjest"]
        gjor(h)
    }

    /// Kveldens vinner skriver en ny regel til lovboka (serveren lagrer den i gjengen etter «lov-valg»)
    func lovNy(_ tekst: String) {
        let tx: String = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard tx.count >= 4 else { SkallViewController.delt?.visToast(T("Skriv hele regelen.", "Write the whole rule.")); return }
        spoer(T("Innføre regelen «\(tx)»?", "Introduce the rule “\(tx)”?"), T("Innfør", "Introduce")) { [weak self] in
            let h: [String: Any] = ["handling": "lov-valg", "type": "ny", "tekst": tx]
            self?.gjor(h)
        }
    }

    /// Deler regelen vinneren valgte (bare teksten – bildet til story tegnes fortsatt av nettsiden)
    private func delLov() {
        guard let t = rom.tilstand, let lv = t.raa["kveld"]?["lovValg"], let regel = lv["tekst"]?.tekst, !regel.isEmpty else { return }
        let gjeng: String = t.raa["gjeng"]?["navn"]?.tekst ?? ""
        let opphevet: Bool = lv["type"]?.tekst == "opphev"
        let tekst: String = (opphevet ? T("Opphevet i lovboka til ", "Repealed in the law book of ") : T("Ny regel i lovboka til ", "New rule in the law book of ")) + gjeng + ": «" + regel + "»"
        SkallViewController.delt?.del(tekst: tekst, url: "https://mittvors.no")
    }

    /// En lenke fra oppsummeringen (gjengens side): åpnes der den hører hjemme i appen
    func lenke(_ href: String) {
        guard !href.isEmpty, let u = URL(string: href.hasPrefix("http") ? href : "https://mittvors.no" + href) else { return }
        _ = SkallViewController.delt?.aapneLenke(u)
    }

    // MARK: Hvilken skjerm rommet står på

    /// Samme valg som nettsiden gjorde (rom.js): lekens type avgjør skjermen, uten lek er det lobbyen
    static func skjerm(for t: RomTilstand, ringSkjult: Int = -1) -> String {
        guard let s = t.spill, s != .null else {
            // Kvelden er avsluttet: oppsummeringen. I venterommet til en gjengkveld vises lobbyen (med beskjeden der).
            return (t.raa["ferdig"]?.tall ?? 0) > 0 && !t.venter ? "slutt" : "romlobby"
        }
        let type: String = s["type"]?.tekst ?? ""
        if type == "kort", s["pek"]?.objekt != nil { return "lek" }
        let egne: [String: String] = [
            "veddelopet": "vl", "yatzy": "yz", "pyramiden": "py", "bussruta": "br", "president": "pr", "gris": "gr", "bingo": "bg",
            "tosannheter": "ts", "regelfabrikken": "sd", "overunder": "ou", "opus": "op", "dealer": "ftd", "quiz": "qz",
            "nyhetsrunden": "nr", "pannekort": "pk2", "skal": "sk", "en": "en", "gjettaret": "gy", "powerhour": "ph", "tjueen": "tj", "seksmin": "sm",
        ]
        if let e = egne[type] { return e }
        if let ring = s["ring"], ring != .null, ring != .bool(false) {
            // Ringen er ferdig og det siste kortet er lagt bort: kortskjermen tar over
            let lagtBort: Bool = s["ferdig"]?.bool == true && Int(s["nr"]?.tall ?? 0) == ringSkjult
            if !lagtBort { return "rof" }
        }
        return "kort"
    }

    /// Er det jeg som skal gjøre noe i en lek der turen går på rundgang (erMinTur i rom.js)
    private static func minTur(_ t: RomTilstand) -> Bool {
        guard let s = t.spill, s != .null, let m = t.meg else { return false }
        switch s["type"]?.tekst ?? "" {
        case "bussruta":
            let fase: Int = Int(s["fase"]?.tall ?? 0)
            let iBussen: Bool = fase == 3 && s["buss"]?.tekst == m && (s["bussRekke"]?.tall ?? 0) < (s["maal"]?.tall ?? 0)
            return (fase == 1 && s["aktiv"]?.tekst == m) || iBussen
        case "yatzy": return s["ferdig"]?.bool != true && s["aktiv"]?.tekst == m
        case "overunder", "president": return s["tur"]?.tekst == m
        case "opus": return s["holder"]?.tekst == m
        case "tosannheter": return s["fase"]?.tekst == "skriv" && s["aktiv"]?.tekst == m
        case "forraeder": return s["fase"]?.tekst == "svar" && s["aktiv"]?.tekst == m
        default: return false
        }
    }

    /// Lydene som følger rommet (ta() og sjekkSlurker() i rom.js): din tur, svaret avsløres, og «drikk!» når du får slurker.
    /// Det første svaret etter at du kom inn gir ingen lyd – da er ingenting nytt.
    private func lyder(_ t: RomTilstand) {
        let forste: Bool = sisteSlurker < 0
        let tur: Bool = Self.minTur(t)
        if tur && !varMinTur && !forste { Lyd.spill("tur") }
        varMinTur = tur
        var fase: String = ""
        var konge: Bool = false
        if let s = t.spill, s != .null {
            fase = (s["type"]?.tekst ?? "") + ":" + (s["fase"]?.tekst ?? "") + ":\(Int(s["i"]?.tall ?? 0))"
            konge = s["type"]?.tekst == "quiz" && s["nyKonge"] != nil && s["nyKonge"] != .null && s["nyKonge"] != .bool(false)
        }
        let avslort: [String] = ["nyhetsrunden:svar", "quiz:svar", "forraeder:avslort", "tosannheter:avslort", "gjettaret:fasit"]
        if !forste, fase != sisteFase, avslort.contains(where: { fase.hasPrefix($0) }) { Lyd.spill(konge ? "fanfare" : "svar") }
        sisteFase = fase
        let slurker: Int = t.spiller(t.meg)?.slurker ?? 0
        let nye: Int = slurker - sisteSlurker
        // «Noen spanderer»: rommet sender øyeblikkene (hvem som fikk, hvor mange) noen sekunder etter at giveren trykket – aldri hvem som ga.
        // De vises ett navn om gangen (skaalNeste). Det første svaret etter at du kom inn viser ikke det som alt har vært vist.
        let sk: JSONVerdi? = t.raa["skaal"]
        var iUtdeling: Int = 0
        var skNr: Int = max(skaalSett, 0)
        for x in sk?["ko"]?.liste ?? [] {
            let nr: Int = Int(x["nr"]?.tall ?? 0)
            if nr > skNr { skNr = nr }
            guard skaalSett >= 0, nr > skaalSett, let id = x["id"]?.tekst else { continue }
            let n: Int = Int(x["n"]?.tall ?? 0)
            if id == t.meg { iUtdeling += n }
            skaalKo.append(SkaalOyeblikk(nr: nr, id: id, n: n))
            skaalAv += 1
        }
        skaalSett = skNr
        skaalTv = sk?["tv"]?.bool == true
        if !skaalGaar, !skaalKo.isEmpty { skaalNeste() }
        visSkaalFikk(t)
        // Verten får vite én gang hvorfor leken ikke gir vorskroner (ellers ser det bare ut som om de mangler)
        if !kronerSagt, let hvorfor = t.raa["utenKroner"]?.tekst {
            kronerSagt = true
            SkallViewController.delt?.visToast(hvorfor == "faa" ? T("Ingen vorskroner i denne leken: minst tre må være med.", "No vorskroner for this game: at least three must play.") : T("Ingen vorskroner i denne leken: minst to av dere må være logget inn.", "No vorskroner for this game: at least two of you must be signed in."))
        }
        let alkoholfri: Bool = t.raa["alkoholfri"]?.bool == true
        // Power hour: du trykker «Drukket» selv hvert minutt – da trengs ikke «Drikk!»-varselet
        // Det som kom fra en utdeling, har sin egen skjerm og felles lyd – her gjelder bare resten
        let egne: Int = nye - iUtdeling
        if !forste, egne > 0, nye < 60, !fase.hasPrefix("powerhour:") {
            Lyd.spill("slurk")
            Haptikk.melding(.warning)
            let hva: String = alkoholfri ? (egne == 1 ? T("straffepoeng", "point") : T("straffepoeng", "points")) : (egne == 1 ? T("slurk", "sip") : T("slurker", "sips"))
            SkallViewController.delt?.visToast((alkoholfri ? T("⚠️ STRAFFEPOENG! ", "⚠️ PENALTY! ") : T("🍺 DRIKK! ", "🍺 DRINK! ")) + "\(egne) " + hva)
        }
        sisteSlurker = slurker
    }

    /// Neste navn i køen: banner øverst hos alle andre enn den som fikk, i fire sekunder. Lyden er felles – fra TV-en når den er med,
    /// ellers den samme lyden på alle telefonene, også giverens, så ingen kan høre hvem det kom fra.
    private func skaalNeste() {
        guard !skaalKo.isEmpty, let t = rom.tilstand else { skaalGaar = false; skaalI = 0; skaalAv = 0; return }
        let x: SkaalOyeblikk = skaalKo.removeFirst()
        skaalGaar = true
        skaalI += 1
        if !skaalTv || Lyd.fjern { Lyd.spill("slurk") }
        if x.id != t.meg, let p = t.spiller(x.id) {
            let png: String = FigurTegner.hoder(t)[x.id]?["oi"] ?? ""
            SkallViewController.delt?.visSkaalBanner(SkaalBanner(navn: p.navn, png: png, n: x.n, i: skaalI, av: skaalAv, alkoholfri: t.raa["alkoholfri"]?.bool == true, engelsk: rom.lang == "en"))
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(4000))
            self?.skaalNeste()
        }
    }

    /// Du fikk: hele skjermen til du trykker «Skål, drukket». Har du fått flere, kommer de etter hverandre.
    private func visSkaalFikk(_ t: RomTilstand) {
        var mine: [SkaalOyeblikk] = []
        for x in t.raa["skaal"]?["mine"]?.liste ?? [] {
            let nr: Int = Int(x["nr"]?.tall ?? 0)
            if nr > 0, !skaalKvittert.contains(nr) { mine.append(SkaalOyeblikk(nr: nr, id: t.meg ?? "", n: Int(x["n"]?.tall ?? 0))) }
        }
        guard let x = mine.first else {
            if skaalFikkNr != 0 { skaalFikkNr = 0; SkallViewController.delt?.skjulSkaalFikk() }
            return
        }
        guard skaalFikkNr != x.nr else { return }
        skaalFikkNr = x.nr
        let faatt: Int = t.spiller(t.meg)?.slurker ?? 0
        let mest: Bool = faatt > 0 && !t.spillere.contains { $0.slurker > faatt }
        let png: String = FigurTegner.hoder(t)[t.meg ?? ""]?["oi"] ?? ""
        let nr: Int = x.nr
        Haptikk.melding(.warning)
        SkallViewController.delt?.visSkaalFikk(SkaalFikk(n: x.n, png: png, faatt: faatt, mest: mest, venter: mine.count - 1, alkoholfri: t.raa["alkoholfri"]?.bool == true, engelsk: rom.lang == "en") { [weak self] in
            self?.skaalKvitter(nr)
        })
    }

    private func skaalKvitter(_ nr: Int) {
        Haptikk.valg()
        skaalKvittert.insert(nr)
        skaalFikkNr = 0
        SkallViewController.delt?.skjulSkaalFikk()
        let h: [String: Any] = ["handling": "skaal", "nr": nr]
        gjor(h)
        if let t = rom.tilstand { visSkaalFikk(t) }
    }

    /// Det folk skriver og reagerer med, står som boble over figuren deres i leiligheten (det som skjedde før du kom, vises ikke)
    private func bobler(_ t: RomTilstand) {
        Trygg.delt.rom(t.kode, folk: t.spillere.map { $0.id })
        // Det hver enkelt sist skrev (til «Rapporter meldingen»)
        for x in t.raa["prat"]?.liste ?? [] {
            if let fra = x["fra"]?.tekst, fra != t.meg, let tekst = x["t"]?.tekst { Trygg.delt.husk(fra, nr: Int(x["nr"]?.tall ?? 0), tekst: tekst) }
        }
        let liste: [JSONVerdi] = t.raa["reak"]?.liste ?? []
        let nyeste: Int = Int(liste.last?["nr"]?.tall ?? 0)
        if reakKode != t.kode { reakKode = t.kode; sisteReak = nyeste; return }
        let iLek: Bool = t.spill != nil && t.spill != .null
        for r in liste {
            let nr: Int = Int(r["nr"]?.tall ?? 0)
            guard nr > sisteReak, let fra = r["fra"]?.tekst, !fra.isEmpty else { continue }
            // En slurk sendt til noen er ikke noe figuren sier
            if let til = r["til"]?.tekst, !til.isEmpty { continue }
            if fra != t.meg && Trygg.delt.erSkjult(spiller: fra) { continue }
            let tekst: String = r["t"]?.tekst ?? r["e"]?.tekst ?? ""
            let skrevet: Bool = !(r["t"]?.tekst ?? "").isEmpty
            // Det du selv skrev, står der allerede (si)
            if skrevet && fra == t.meg { continue }
            if !tekst.isEmpty { EtasjeStyring.felles.festSi(fra, tekst, erMeg: fra == t.meg) }
            // Under en lek ser du ikke rommet: da spretter det som ble sagt inn under topplinja
            if skrevet, iLek, let s = SkallViewController.delt, s.presentedViewController == nil {
                let p: RomFolk? = lobby.folk.first { $0.id == fra }
                s.visPratSprett(navn: p?.navn ?? "", tekst: tekst, png: p?.png ?? "")
            }
        }
        if nyeste > sisteReak { sisteReak = nyeste }
    }

    /// Det du skriver står som boble over figuren din med en gang, og går til alle i festen
    func si(_ tekst: String) {
        if let jeg = rom.tilstand?.meg, !jeg.isEmpty { EtasjeStyring.felles.festSi(jeg, tekst, erMeg: true) }
        let h: [String: Any] = ["handling": "si", "tekst": tekst]
        gjor(h)
    }

    /// Har bedt om TV-PIN for denne tilkoblingen (spør én gang, ikke ved hver oppdatering)
    @ObservationIgnored private var tvBedt = false

    /// TV-en via AirPlay: er verten i et rom, henter appen PIN-koden og gir TV-en adressen til storskjermen – uten at noen trykker.
    /// Ellers står ventebildet der. Skjermen holdes våken så lenge TV-en er koblet til.
    func tvSjekk() {
        let koblet: Bool = TvSkjerm.delt.koblet
        if lobby.tvKoblet != koblet { lobby.tvKoblet = koblet }
        if !koblet { tvBedt = false }
        guard aktiv, let t = rom.tilstand, !rom.kode.isEmpty else {
            if TvSkjerm.delt.url != nil { TvSkjerm.delt.url = nil }
            return
        }
        let iLek: Bool = t.spill != nil && t.spill != .null
        let vaaken: Bool = iLek || koblet
        if UIApplication.shared.isIdleTimerDisabled != vaaken { UIApplication.shared.isIdleTimerDisabled = vaaken }
        guard koblet, t.jegErVert else { return }
        let pin: String = t.raa["skjermPin"]?.tekst ?? ""
        if pin.isEmpty {
            if !tvBedt { tvBedt = true; lagTvPin() }
            return
        }
        let sti: String = rom.lang == "en" ? "/tv" : "/no/tv"
        let u: URL? = URL(string: "https://www.mittvors.no" + sti + "?k=" + rom.kode + "&p=" + pin + "&auto=1")
        if TvSkjerm.delt.url != u { TvSkjerm.delt.url = u }
    }

    private func oppdater(_ t: RomTilstand) {
        guard aktiv else { return }
        // Med over nett: rommet husker det (kloden hos de andre), og telefonen spiller felleslyden selv
        // Er verten med over nett uten TV, peker rommet ut én telefon blant dem som sitter sammen som høyttaler
        let overNett: Bool = t.spiller(t.meg)?.nett ?? false
        let hoyttaler: Bool = !overNett && t.meg != nil && t.raa["hoyttaler"]?.tekst == t.meg
        Lyd.overNett = overNett
        if hoyttaler && !varHoyttaler { SkallViewController.delt?.visToast(T("Verten er med over nett – lyden spilles på din telefon", "The host is online – the sound plays on your phone")) }
        varHoyttaler = hoyttaler
        if Lyd.fjern != (overNett || hoyttaler) { Lyd.fjern = overNett || hoyttaler }
        lobby.sett(t, leker: rom.leker, lang: rom.lang)
        tvSjekk()
        // Festen foregår i vertens leilighet: figurene følger rommet hele kvelden (under en lek står den i Stua-arket)
        EtasjeStyring.felles.fest(t)
        if t.spill != nil && t.spill != .null && lobby.visInviter { lobby.visInviter = false }
        bobler(t)
        lyder(t)
        gjengSjekk(t)
        // Kortet som står på skjermen er sett
        if let s = t.spill, s["type"]?.tekst == "kort", let lek = s["lek"]?.tekst, let id = s["kort"]?["id"]?.tekst { SetteKort.merk(lek, id) }
        // «Del ut N» i toppen av lekene. Skjermen holdes våken mens en lek pågår, eller TV-en er koblet til
        Utdeling.delt.tekst = T("Del ut", "Hand out")
        let gi: Int = t.spiller(t.meg)?.gi ?? 0
        if Utdeling.delt.n != gi { Utdeling.delt.n = gi }
        let iLek: Bool = t.spill != nil && t.spill != .null
        // Verten kom tilbake fra en lek («Velg en annen lek»): lekene står oppe, ett trykk starter den neste
        if varILek && !iLek && t.jegErVert && !lobby.oppe { lobby.oppe = true }
        varILek = iLek
        let vaaken: Bool = iLek || TvSkjerm.delt.koblet
        if UIApplication.shared.isIdleTimerDisabled != vaaken { UIApplication.shared.isIdleTimerDisabled = vaaken }
        let hva: String = Self.skjerm(for: t, ringSkjult: ringSkjult)
        let lek: String = t.spill?["lek"]?.tekst ?? t.spill?["type"]?.tekst ?? ""
        // Oppsummeringen tegnes på nytt når tallene endrer seg (noen går, kvelden avsluttes en gang til)
        let nokkel: String = hva == "slutt" ? "slutt|\(t.versjon)" : hva + "|" + lek
        guard nokkel != sistNokkel else { return }
        sistNokkel = nokkel
        var d: [String: Any] = hva == "slutt" ? sluttData(t) : [:]
        d["naa"] = NSNumber(value: t.naa)
        if let m = rom.meg {
            let plass: [String: Any] = ["kode": rom.kode, "id": m.id, "pollett": m.pollett, "lang": rom.lang]
            d["rom"] = plass
        }
        // «Slik spiller dere» når en lek starter (ReglerArk)
        for (k, v) in reglerData(t) { d[k] = v }
        SjekkLogg.skriv("romstyring: \(nokkel)")
        vis?(hva, d)
    }

    /// Kveldens oppsummering (sluttData i rom.js): tallene, kåringene fra serveren og slurketavla – og i en gjengkveld
    /// vinneren og lovboka. Garderoben (ny pynt) hører til kontoen, som nettsiden fortsatt har.
    private func sluttData(_ t: RomTilstand) -> [String: Any] {
        let hoder: [String: [String: String]] = FigurTegner.hoder(t)
        var sumSlurker: Int = 0
        var sumSendt: Int = 0
        for p in t.raa["spillere"]?.liste ?? [] {
            sumSlurker += Int(p["slurker"]?.tall ?? 0)
            sumSendt += Int(p["sendt"]?.tall ?? 0)
        }
        // Lekene i kveld, med ×N for dem som ble spilt flere ganger
        var antall: [String: Int] = [:]
        var rekke: [String] = []
        for x in t.raa["historikk"]?.liste ?? [] {
            guard let n = x.tekst, !n.isEmpty else { continue }
            if antall[n] == nil { rekke.append(n) }
            antall[n, default: 0] += 1
        }
        var leker: [String] = []
        for n in rekke {
            let ganger: Int = antall[n] ?? 1
            leker.append(ganger > 1 ? n + " ×\(ganger)" : n)
        }
        let ferdig: Double = t.raa["ferdig"]?.tall ?? t.naa
        let laget: Double = t.raa["laget"]?.tall ?? ferdig
        let minutter: Int = max(1, Int(((ferdig - laget) / 60000).rounded()))
        let tid: String = minutter >= 60 ? "\(minutter / 60)" + T("t ", "h ") + "\(minutter % 60)m" : "\(minutter) min"
        let f = DateFormatter()
        f.locale = Locale(identifier: rom.lang == "en" ? "en_GB" : "nb_NO")
        f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        let dag: String = f.string(from: Date(timeIntervalSince1970: ferdig / 1000))
        var kaaring: [[String: Any]] = []
        for x in t.raa["kaaringer"]?.liste ?? [] {
            let rad: [String: Any] = ["ikon": x["ikon"]?.tekst ?? "", "tittel": x["tittel"]?.tekst ?? "", "navn": x["navn"]?.tekst ?? "", "tall": x["tall"]?.tekst ?? ""]
            kaaring.append(rad)
        }
        var rangert: [[String: Any]] = []
        for p in t.spillere.sorted(by: { $0.slurker > $1.slurker }) {
            let rad: [String: Any] = ["id": p.id, "navn": p.navn, "slurker": p.slurker, "meg": p.id == t.meg, "png": hoder[p.id]?["n"] ?? ""]
            rangert.append(rad)
        }
        let tall: [[String: Any]] = [
            ["tall": "\(sumSlurker)", "tekst": T("slurker til sammen", "sips in total")],
            ["tall": "\(leker.count)", "tekst": T("leker spilt", "games played")],
            ["tall": "\(sumSendt)", "tekst": T("🍺 sendt", "🍺 sent")],
            ["tall": tid, "tekst": T("i rommet", "in the room")],
        ]
        var d: [String: Any] = [:]
        d["etikett"] = T("Kvelden er over", "The night is over")
        d["tittel"] = T("Kveldens oppsummering", "Tonight’s recap")
        d["dato"] = String(dag.prefix(1)).uppercased() + String(dag.dropFirst())
        d["erVert"] = t.jegErVert
        d["tall"] = tall
        d["kaaring"] = kaaring
        d["lekerTekst"] = leker.isEmpty ? "" : T("Dere spilte: ", "You played: ") + leker.joined(separator: ", ")
        d["tavleTittel"] = T("Slurketavla", "Sip board")
        d["rangert"] = rangert
        d["del"] = T("Del kvelden", "Share the night")
        d["fortsett"] = t.jegErVert ? T("Fortsett kvelden", "Keep the night going") : ""
        d["forlat"] = T("Forlat rommet", "Leave the room")
        // Kveldspoengene: vinneren – og i en gjeng velger vinneren regel til lovboka
        let k: JSONVerdi? = t.raa["kveld"]
        let harKveld: Bool = k?.objekt != nil
        let gjeng: JSONVerdi? = t.raa["gjeng"]
        let gjengNavn: String = gjeng?["navn"]?.tekst ?? ""
        let harGjeng: Bool = gjeng?.objekt != nil
        d["gjengNavn"] = gjengNavn
        if let v = k?["vinner"]?.tekst, !v.isEmpty {
            var poeng: Int = 0
            for x in k?["stilling"]?.liste ?? [] where x["id"]?.tekst == v { poeng = Int(x["p"]?.tall ?? 0) }
            let vNavn: String = t.spiller(v)?.navn ?? ""
            let vinner: [String: Any] = ["navn": vNavn, "tittel": vNavn + T(" vant kvelden!", " won the night!"),
                                         "under": "\(poeng)" + T(" kveldspoeng", " night points"), "meg": v == t.meg, "png": hoder[v]?["n"] ?? ""]
            d["vinner"] = vinner
            if harGjeng {
                if let lv = k?["lovValg"], lv.objekt != nil {
                    let type: String = lv["type"]?.tekst ?? ""
                    let etikett: String = type == "ny" ? T("📜 Ny regel i lovboka", "📜 New rule in the law book")
                        : type == "opphev" ? T("🗑️ Opphevet", "🗑️ Repealed") : T("Lovboka står som den er.", "The law book stays as it is.")
                    let lagret: String = T("Lagret i lovboka til " + gjengNavn + ". Gjelder fra neste kveld – til noen opphever den.",
                                           "Saved in " + gjengNavn + "’s law book. Applies from the next night – until someone repeals it.")
                    let lov: [String: Any] = ["type": type, "etikett": etikett,
                                              "tekst": type == "ingen" ? "" : "«" + (lv["tekst"]?.tekst ?? "") + "»", "strek": type == "opphev",
                                              "under": lv["lagret"]?.bool == true ? lagret : T("Lagrer …", "Saving …"),
                                              "del": type != "ingen" ? T("Del regelen", "Share the rule") : ""]
                    d["lov"] = lov
                } else if v != t.meg {
                    d["lovVenter"] = vNavn + T(" velger en regel til lovboka …", " is picking a rule for the law book …")
                } else {
                    var regler: [[String: Any]] = []
                    for x in gjeng?["regler"]?.liste ?? [] {
                        let rad: [String: Any] = ["id": x["id"]?.tekst ?? "", "tekst": x["tekst"]?.tekst ?? ""]
                        regler.append(rad)
                    }
                    let skriv: [String: Any] = [
                        "etikett": T("Du vant! Skriv en ny regel", "You won! Write a new rule"),
                        "under": T("Regelen gjelder hver gang gjengen spiller – til en senere vinner opphever den, eller flertallet stemmer den bort.",
                                   "The rule applies every time the crew plays – until a later winner repeals it, or the majority votes it out."),
                        "knapp": T("Skriv regelen", "Write the rule"), "plass": T("F.eks. «Alle skåler på norsk dialekt»", "E.g. “Every toast is in a pirate voice”"),
                        "send": T("Innfør", "Introduce"), "avbryt": T("Avbryt", "Cancel"),
                        "opphevEtikett": T("… eller opphev en regel", "… or repeal a rule"), "regler": regler,
                        "ingen": T("La lovboka være som den er", "Leave the law book as it is"),
                    ]
                    d["skrivRegel"] = skriv
                }
            }
        } else if harKveld {
            d["ingenPoeng"] = T("Ingen fikk kveldspoeng i kveld.", "Nobody got night points tonight.")
        }
        if harGjeng {
            d["gjengTekst"] = T("🏆 Kvelden er lagret i sesongtabellen til ", "🏆 Tonight is saved in the season table for ") + gjengNavn + "."
            d["gjengLenke"] = (rom.lang == "en" ? "/crew" : "/no/gjeng") + "?k=" + (gjeng?["kode"]?.tekst ?? "")
        }
        return d
    }

    /// Deler kvelden som tekst (story-bildet tegnes fortsatt bare av nettsiden)
    private func delKvelden() {
        guard let t = rom.tilstand else { return }
        var sum: Int = 0
        for p in t.spillere { sum += p.slurker }
        let leker: Int = t.raa["historikk"]?.liste?.count ?? 0
        let tekst: String = T("Vors med mittvors: \(leker) leker og \(sum) slurker 🍻", "Pre-drinks with mittvors: \(leker) games and \(sum) sips 🍻")
        SkallViewController.delt?.del(tekst: tekst, url: "https://mittvors.no")
    }

    /// Reglene til leken som pågår, slik ReglerArk vil ha dem (tom uten lek eller uten regler)
    private func reglerData(_ t: RomTilstand) -> [String: Any] {
        guard let s = t.spill, s != .null else { return [:] }
        let regler: [String] = Regler.liste(s, engelsk: rom.lang == "en")
        guard !regler.isEmpty else { return [:] }
        let lek: String = s["lek"]?.tekst ?? s["type"]?.tekst ?? ""
        var navn: String = s["navn"]?.tekst ?? ""
        for x in rom.leker?.liste ?? [] where x["id"]?.tekst == lek { navn = x["navn"]?.tekst ?? navn }
        let d: [String: Any] = ["regler": regler, "lekNokkel": lek, "lekNavn": navn,
                                "reglerTittel": T("Slik spiller dere", "How to play"), "reglerKnapp": T("Vi er klare", "We’re ready")]
        return d
    }

    /// Ring of Fire: kortet for trekk `nr` er lagt bort
    func ringLukket(_ nr: Int) {
        ringSkjult = nr
        if let t = rom.tilstand { oppdater(t) }
    }

    // MARK: Rommets egne knapper

    func trykk(_ g: String, _ attrs: [String: String] = [:]) {
        switch g {
        case "mer-ark": visMer()
        case "stua-ark": visArk(RomStuaArk(m: lobby))
        case "skriv-ark": visArk(RomStuaArk(m: lobby, skriver: true), stort: true)
        case "del-ut", "send-velg": visDelUt()
        case "del": inviter()
        case "del-kveld": delKvelden()
        case "fortsett-kvelden":
            let h: [String: Any] = ["handling": "fortsett-kvelden"]
            gjor(h)
        // Lovboka: vinneren opphever en regel, eller lar boka stå (en ny regel skrives i dialogen → lovNy)
        case "lov-opphev":
            guard let regel = attrs["id"], !regel.isEmpty else { return }
            let h: [String: Any] = ["handling": "lov-valg", "type": "opphev", "regel": regel]
            gjor(h)
        case "lov-ingen":
            let h: [String: Any] = ["handling": "lov-valg", "type": "ingen"]
            gjor(h)
        case "lov-del": delLov()
        case "forlat": spoer(T("Forlate rommet?", "Leave the room?"), T("Forlat", "Leave")) { [weak self] in self?.forlatSelv() }
        default: SjekkLogg.skriv("romstyring: «\(g)» har ingen native knapp ennå")
        }
    }

    func inviter() {
        guard !rom.kode.isEmpty else { return }
        let tekst: String = T("Bli med på mittvors! Kode: ", "Join me on mittvors! Code: ") + rom.kode
        // «?n=1» skiller den delte lenka fra QR-koden: den som åpner lenka, får spørsmålet om de sitter sammen med verten
        SkallViewController.delt?.del(tekst: tekst, url: "https://mittvors.no/" + rom.kode + "?n=1")
    }

    /// Svaret på «Sitter du sammen med verten?» (og bryteren i Mer): rommet husker hvem som er med over nett
    func settNett(_ paa: Bool) {
        lobby.spoerNett = false
        let h: [String: Any] = ["handling": "over-nett", "paa": paa]
        gjor(h)
    }

    /// Du kom inn fra en delt lenke. I festen ligger spørsmålet over rommet; midt i en lek kommer det som en vanlig dialog.
    private func spoerOmNett(_ t: RomTilstand) {
        let iLek: Bool = t.spill != nil && t.spill != .null
        guard iLek else { lobby.spoerNett = true; return }
        let vert: String = t.spiller(t.vert)?.navn ?? ""
        let tittel: String = T("Sitter du sammen med ", "Are you sitting with ") + vert + "?"
        let under: String = T("Over nett spilles sanger og lyder på din telefon.", "Online, songs and sounds play on your phone.")
        let ja: String = T("Ja, vi er i samme rom", "Yes, same room"), nei: String = T("Nei, jeg er med over nett", "No, I’m joining online")
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)   // «Bli med»-arket er på vei ned
            guard let s = SkallViewController.delt, self?.aktiv == true else { return }
            let a = UIAlertController(title: tittel, message: under, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: ja, style: .default) { [weak self] _ in self?.settNett(false) })
            a.addAction(UIAlertAction(title: nei, style: .default) { [weak self] _ in self?.settNett(true) })
            (s.presentedViewController ?? s).present(a, animated: true)
        }
    }

    /// «Vis på TV»: verten ber om PIN-koden TV-en spør etter (den kommer med rommet, i lobby.skjermPin)
    func lagTvPin() {
        guard lobby.skjermPin.isEmpty else { return }
        let h: [String: Any] = ["handling": "skjerm-lag"]
        gjor(h)
    }

    /// Sender en handling til rommet og sier fra nederst på skjermen om den ikke gikk
    private func gjor(_ handling: [String: Any]) {
        Task {
            do { _ = try await rom.gjor(handling) }
            catch {
                Haptikk.melding(.error)
                let grunn: String = (error as? RomFeil)?.melding ?? T("Det gikk ikke.", "That didn’t work.")
                SkallViewController.delt?.visToast(grunn)
            }
        }
    }

    /// Mer: lyd, inviter, og vertens valg (avslutt leken / kvelden) – appens egen meny (MenyArk)
    private func visMer() {
        guard let t = rom.tilstand else { return }
        let iLek: Bool = t.spill != nil && t.spill != .null
        let regler: [String: Any] = reglerData(t)
        MenyVis.vis(T("Rom ", "Room ") + rom.kode, lukk: T("Lukk", "Close")) { l in
            l.valg(Lyd.paa ? T("Slå av lyden", "Turn sound off") : T("Slå på lyden", "Turn sound on"), Lyd.paa ? "speaker.slash.fill" : "speaker.wave.2.fill") { Lyd.paa.toggle() }
            // Over nett: felleslyden (sangen, fasiten, kommentatoren) på denne telefonen også. Verten uten TV har den alt.
            // Verten også: er verten borte uten TV, spilles lyden i tillegg på en telefon hos dem som sitter sammen.
            l.valg(Lyd.overNett ? T("Jeg er i samme rom som de andre", "I’m in the same room as the others") : T("Jeg er med over nett", "I’m joining online"), Lyd.overNett ? "person.2.fill" : "wifi") { [weak self] in
                self?.settNett(!Lyd.overNett)
            }
            // Inviter ligger her: i festen åpner den avgangstavla med koden og TV-en, under en lek deler den lenka
            l.valg(T("Inviter", "Invite"), "person.badge.plus") { [weak self] in
                if iLek { self?.inviter() } else { self?.lobby.visInviter = true }
            }
            if !regler.isEmpty {
                l.valg(T("Slik spiller dere", "How to play"), "book.fill") { SkallViewController.delt?.visReglerFraRom(regler) }
            }
            if t.jegErVert {
                // Ta ut en spiller – også midt i en lek (leken går videre uten dem)
                if t.spillere.count > 1 {
                    l.valg(T("Ta ut en spiller", "Take a player out"), "person.fill.xmark") { [weak self] in self?.velgUt() }
                }
                if iLek {
                    l.valg(T("Avslutt leken", "End the game"), "stop.fill") { [weak self] in
                        let h: [String: Any] = ["handling": "avslutt"]
                        self?.gjor(h)
                    }
                }
                l.valg(T("Avslutt kvelden", "End the night"), "moon.fill") { [weak self] in
                    guard let hva = self else { return }
                    hva.spoer(hva.T("Avslutte kvelden for alle?", "End the night for everyone?"), hva.T("Avslutt kvelden", "End the night")) {
                        let h: [String: Any] = ["handling": "avslutt-kvelden"]
                        hva.gjor(h)
                    }
                }
            }
            l.valg(T("Forlat rommet", "Leave the room"), "rectangle.portrait.and.arrow.right", farlig: true) { [weak self] in
                guard let hva = self else { return }
                hva.spoer(hva.T("Forlate rommet?", "Leave the room?"), hva.T("Forlat", "Leave")) { hva.forlatSelv() }
            }
        }
    }

    /// Ett spørsmål før noe som ikke kan angres
    private func spoer(_ tittel: String, _ ja: String, _ gjor: @escaping @MainActor () -> Void) {
        guard let s = SkallViewController.delt else { return }
        let a = UIAlertController(title: tittel, message: nil, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: T("Avbryt", "Cancel"), style: .cancel))
        a.addAction(UIAlertAction(title: ja, style: .destructive) { _ in MainActor.assumeIsolated { gjor() } })
        (s.presentedViewController ?? s).present(a, animated: true)
    }

    private func visDelUt() {
        guard let t = rom.tilstand else { return }
        let gi: Int = t.spiller(t.meg)?.gi ?? 0
        guard gi > 0 else { return }
        let andre: [RomFolk] = lobby.folk.filter { !$0.meg }
        visArk(DelUtArk(folk: andre, gi: gi, alkoholfri: t.raa["alkoholfri"]?.bool == true, engelsk: rom.lang == "en") { [weak self] fordeling in
            var liste: [[String: Any]] = []
            for (id, n) in fordeling where n > 0 { liste.append(["id": id, "n": n]) }
            self?.ark?.dismiss(animated: true)
            guard !liste.isEmpty else { return }
            // Ingen lyd her: telefonen til den som deler ut, skal ikke røpe noe
            let h: [String: Any] = ["handling": "del-ut", "liste": liste]
            self?.gjor(h)
        }, stort: true)
    }

    /// Arket du har oppe, går til full høyde (når tastaturet kommer opp i Stua-arket)
    func stortArk() {
        guard let sp = ark?.sheetPresentationController else { return }
        sp.animateChanges { sp.selectedDetentIdentifier = .large }
    }

    private func visArk<V: View>(_ innhold: V, stort: Bool = false) {
        guard let s = SkallViewController.delt else { return }
        let h = UIHostingController(rootView: innhold)
        if let sp = h.sheetPresentationController {
            sp.detents = [.medium(), .large()]
            sp.prefersGrabberVisible = true
            if stort { sp.selectedDetentIdentifier = .large }
        }
        ark = h
        Haptikk.valg()
        (s.presentedViewController ?? s).present(h, animated: true)
    }
}

// MARK: - Lobbyen

/// Festen (lobbyen) når appen eier rommet: vertens leilighet med alle som er her, «Inviter» øverst, og lekene verten kan starte.
/// Romkoden står ikke på skjermen – den ligger på avgangstavla bak «Inviter» (InviterArk.swift) og på TV-en.
struct RomLobbySkjerm: View {
    @Bindable var m: RomLobbyModell
    /// Den du trykket på i navnerekka (for å legge til som venn)
    /// Du skriver i rommet: tastaturet er oppe, rommet fyller plassen over det, og lekene viker
    @State private var skriver = false
    @Environment(\.accessibilityReduceMotion) private var roligere: Bool

    var body: some View {
        GeometryReader { g in
            let aapen: Bool = m.oppe && m.erVert && !m.venter && !m.ferdig
            let fyll: Bool = skriver || !aapen
            let romH: CGFloat = min(g.size.height * 0.16, 130)
            VStack(spacing: 0) {
                topp.padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 10)
                rom.frame(height: fyll ? nil : romH).frame(maxHeight: fyll ? .infinity : nil)
                if skriver {
                    SkriveLinje(paa: $skriver, engelsk: m.engelsk) { RomStyring.delt.si($0) }
                } else if aapen {
                    panel.padding(.top, 14).transition(.move(edge: .bottom))
                } else {
                    stripe.padding(.top, 10).transition(.move(edge: .bottom))
                }
            }
            .animation(roligere ? nil : .spring(response: 0.38, dampingFraction: 0.86), value: aapen)
        }
        .onAppear { if !m.onsket.isEmpty { m.oppe = true } }
        .background(Tema.oransje.ignoresSafeArea())
        .overlay { if m.spoerNett { NettSporsmaal(vert: m.vertNavn, engelsk: m.engelsk) { RomStyring.delt.settNett($0) }.transition(.opacity) } }
        .animation(roligere ? nil : .easeOut(duration: 0.2), value: m.spoerNett)
        .sheet(isPresented: $m.visInviter) {
            InviterArk(m: m).presentationDetents([.large])
        }
        .sheet(item: $m.info) { l in
            LekInfoArk(l: l, m: m).presentationDetents([.medium, .large])
        }
    }

    /// Festen foregår i vertens leilighet: alle som er i rommet, går rundt der
    private var rom: some View {
        EtasjeFlateVisning(s: EtasjeStyring.felles)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("fest-rom")
    }

    private var hank: some View {
        Capsule().fill(Tema.blekk.opacity(0.35)).frame(width: 44, height: 5).frame(maxWidth: .infinity)
    }

    private func gardin(_ opp: Bool) {
        guard m.oppe != opp else { return }
        Haptikk.valg()
        m.oppe = opp
    }

    /// Stripa nederst når rommet har plassen: hvem som er her, de som venter på å slippe inn, og «Velg lek» som drar gardinen opp
    private var stripe: some View {
        VStack(alignment: .leading, spacing: 12) {
            hank
            navnerad
            if m.venter {
                beskjed(m.T("Venter på å bli sluppet inn", "Waiting to be let in") + (m.gjengNavn.isEmpty ? "" : m.T(" hos ", " at ") + m.gjengNavn))
            } else {
                ventende
                blimedlem
                if m.ferdig { beskjed(m.T("Kvelden er over – takk for i kveld!", "The night is over – thanks for tonight!")) }
                else if m.erVert {
                    Button(action: { gardin(true) }) {
                        HStack(spacing: 10) {
                            Text(m.T("Velg lek", "Pick a game").uppercased()).font(.archivo(20, vekt: 900)).tracking(0.5)
                            Image(systemName: "chevron.up").font(.system(size: 17, weight: .black))
                        }
                        .foregroundColor(Tema.morkBlekk)
                        .frame(maxWidth: .infinity).frame(height: 58)
                        .background(ZStack {
                            RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 4, y: 4)
                            RoundedRectangle(cornerRadius: 14).fill(Tema.gul)
                            RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3)
                        })
                    }
                    .buttonStyle(.plain).padding(.trailing, 4).accessibilityIdentifier("velg-lek")
                } else { beskjed(m.vertNavn + m.T(" velger lek", " is picking a game")) }
            }
            if !m.feil.isEmpty {
                Text(m.feil).font(.archivo(14, vekt: 700)).foregroundColor(Tema.rust).fixedSize(horizontal: false, vertical: true)
            }
            Button(action: { RomStyring.delt.trykk("forlat") }) {
                Text(m.T("Forlat festen", "Leave the party")).font(.archivo(14, vekt: 700)).underline().opacity(0.7).frame(minHeight: 32)
            }
            .buttonStyle(.plain).frame(maxWidth: .infinity)
            .accessibilityIdentifier("forlat")
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22).fill(Tema.papir).ignoresSafeArea(edges: .bottom)
        )
        .foregroundColor(Tema.blekk)
        .simultaneousGesture(DragGesture(minimumDistance: 16).onEnded { v in
            if m.erVert && v.translation.height < -30 { gardin(true) }
        })
    }

    /// Øverst i gardinen: hanken og veien tilbake til rommet (trykk, eller dra ned)
    private var gardinTopp: some View {
        VStack(spacing: 4) {
            hank
            HStack {
                Text(m.T("Velg lek", "Pick a game").uppercased()).font(.archivo(22, vekt: 900)).tracking(-0.3)
                Spacer(minLength: 8)
                Button(action: { gardin(false) }) {
                    HStack(spacing: 6) {
                        Text(m.T("Tilbake til rommet", "Back to the room")).font(.archivo(14, vekt: 800)).underline()
                        Image(systemName: "chevron.down").font(.system(size: 13, weight: .black))
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(.plain).accessibilityIdentifier("gardin-ned")
            }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 16).onEnded { v in
            if v.translation.height > 30 { gardin(false) }
        })
    }

    private var panel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                gardinTopp
                navnerad
                if m.venter {
                    beskjed(m.T("Venter på å bli sluppet inn", "Waiting to be let in") + (m.gjengNavn.isEmpty ? "" : m.T(" hos ", " at ") + m.gjengNavn))
                } else {
                    ventende
                    blimedlem
                    if m.ferdig { beskjed(m.T("Kvelden er over – takk for i kveld!", "The night is over – thanks for tonight!")) }
                    if m.erVert { leker } else if !m.ferdig { beskjed(m.vertNavn + m.T(" velger lek", " is picking a game")) }
                }
                if !m.feil.isEmpty {
                    Text(m.feil).font(.archivo(14, vekt: 700)).foregroundColor(Tema.rust).fixedSize(horizontal: false, vertical: true)
                }
                Button(action: { RomStyring.delt.trykk("forlat") }) {
                    Text(m.T("Forlat festen", "Leave the party")).font(.archivo(14, vekt: 700)).underline().opacity(0.7)
                }
                .buttonStyle(.plain).frame(maxWidth: .infinity).padding(.top, 6)
                .accessibilityIdentifier("forlat")
            }
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 30)
        }
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22).fill(Tema.papir).ignoresSafeArea(edges: .bottom)
        )
        .foregroundColor(Tema.blekk)
    }

    private var tittel: String {
        if !m.gjengNavn.isEmpty { return m.gjengNavn }
        return m.erVert ? m.T("Festen din", "Your party") : m.T("Hos ", "At ") + m.vertNavn
    }

    private var topp: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(tittel.uppercased()).font(.archivo(26, vekt: 900)).tracking(-0.5).lineLimit(1).minimumScaleFactor(0.6)
                    .accessibilityIdentifier("gjengnavn")
                Text(m.folk.count == 1 ? m.T("Bare du så langt", "Just you so far") : "\(m.folk.count)" + m.T(" i leiligheten", " in the apartment"))
                    .font(.archivo(14, vekt: 700))
            }
            .layoutPriority(-1)
            Spacer(minLength: 4)
            if skriver {
                Button(action: { skriver = false }) {
                    Text(m.T("Avbryt", "Cancel")).font(.archivo(15, vekt: 800)).underline().frame(minWidth: 44, minHeight: 48)
                }
                .buttonStyle(.plain).accessibilityIdentifier("skriv-avbryt")
            } else {
                Button(action: { Haptikk.valg(); skriver = true }) {
                    HStack(spacing: 6) {
                        Image(systemName: "bubble.left.fill").font(.system(size: 15, weight: .bold))
                        Text(m.T("Si noe", "Say it").uppercased()).font(.archivo(15, vekt: 900)).lineLimit(1)
                    }
                    .fixedSize()
                    .padding(.horizontal, 12).frame(height: 48)
                    .background(ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(Tema.morkBlekk).offset(x: 3, y: 3)
                        RoundedRectangle(cornerRadius: 12).fill(Tema.gul)
                        RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 3)
                    })
                }
                .buttonStyle(.plain).accessibilityIdentifier("si-noe")
                Button(action: { Haptikk.valg(); m.visInviter = true }) {
                    Image(systemName: "person.badge.plus").font(.system(size: 17, weight: .bold)).frame(width: 44, height: 44)
                        .background(Circle().fill(Tema.kort)).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                        .frame(height: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(m.T("Inviter", "Invite")).accessibilityIdentifier("inviter")
                Button(action: { RomStyring.delt.trykk("mer-ark") }) {
                    Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold)).frame(width: 44, height: 44)
                        .background(Circle().fill(Tema.kort)).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                        .frame(height: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(m.T("Mer", "More")).accessibilityIdentifier("mer")
            }
        }
        .foregroundColor(Tema.morkBlekk)
    }

    /// Hvem som er her, som navnelapper (figurene står i rommet over)
    private var navnerad: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(m.folk) { p in
                    HStack(spacing: 5) {
                        if p.nett { Image(systemName: "globe").font(.system(size: 12, weight: .bold)).accessibilityLabel(m.T("med over nett", "joining online")) }
                        Text(p.navn + (p.vert ? m.T(" · vert", " · host") : "")).font(.archivo(13, vekt: 800)).lineLimit(1)
                    }
                        .padding(.horizontal, 10).frame(height: 30)
                        .foregroundColor(p.vert ? Tema.morkBlekk : Tema.blekk)
                        .background(RoundedRectangle(cornerRadius: 7).fill(p.vert ? Tema.gul : Tema.kort))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Tema.blekk, lineWidth: 2))
                        .contentShape(Rectangle())
                        .onTapGesture { if !p.meg { folkMeny(p) } }
                }
            }
            .padding(.vertical, 1)
        }
    }

    /// Trykk på et navn: legg dem til som venn (de må ha konto, og de må godta), si fra om dem, eller – for verten – ta dem ut
    private func folkMeny(_ p: RomFolk) {
        guard let maal = Trygg.maal(figur: p.id, navn: p.navn) else { return }
        let m: RomLobbyModell = self.m
        let kode: String = m.kode
        let kanFjerne: Bool = m.erVert && !p.vert
        TryggVis.meny(maal, mer: { l in
            l.valg(m.T("Legg til som venn", "Add as a friend"), "person.fill.badge.plus") {
                Task { await Venner.delt.spor(rom: kode, spiller: p.id, navn: p.navn) }
            }
            if kanFjerne {
                l.valg(m.T("Ta ut av rommet", "Take out of the room"), "person.fill.xmark", farlig: true) { RomStyring.delt.taUt(p.id, navn: p.navn) }
            }
        })
    }

    /// Gjengkveld: gjestene som står utenfor. Verten og medlemmene slipper dem inn (som gjest, eller invitert inn i gjengen).
    @ViewBuilder private var ventende: some View {
        if !m.ventende.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(m.T("Vil bli med", "Want to join").uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
                ForEach(m.ventende) { v in
                    VStack(alignment: .leading, spacing: 8) {
                        Text("🚪 " + v.navn).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                        HStack(spacing: 8) {
                            Button(action: { RomStyring.delt.slippInn(v.id, medlem: false) }) { litenKnapp(m.T("Slipp inn", "Let in"), gul: true) }
                                .buttonStyle(.plain).accessibilityIdentifier("slipp-inn")
                            if !m.gjengNavn.isEmpty {
                                Button(action: { RomStyring.delt.slippInn(v.id, medlem: true) }) { litenKnapp(m.T("Som medlem", "As a member"), gul: false) }
                                    .buttonStyle(.plain).accessibilityIdentifier("slipp-inn-medlem")
                            }
                            Spacer(minLength: 0)
                            Button(action: { RomStyring.delt.avvisInn(v.id) }) {
                                Text(m.T("Avvis", "Decline")).font(.archivo(14, vekt: 800)).underline().frame(minWidth: 44, minHeight: 40)
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("avvis-inn")
                        }
                    }
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Tema.kort))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.blekk, lineWidth: 2.5))
                }
            }
        }
    }

    /// Sluppet inn «som medlem» (eller vert uten å være med): bli med i gjengen med kontoen din
    @ViewBuilder private var blimedlem: some View {
        if m.invitert && m.gjengStatus == "ikke-medlem" {
            VStack(alignment: .leading, spacing: 8) {
                Text(m.T("Du er ikke med i ", "You’re not in ") + m.gjengNavn + m.T(" ennå.", " yet.")).font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true)
                Button(action: { RomStyring.delt.bliMedlem() }) { litenKnapp(m.T("Bli med i gjengen", "Join the crew"), gul: true) }
                    .buttonStyle(.plain).accessibilityIdentifier("lov-bli")
            }
        } else if m.invitert && m.gjengStatus == "logg-inn" {
            Text(m.T("🤝 Du er invitert inn i ", "🤝 You’re invited to join ") + m.gjengNavn + m.T(". Logg inn under Deg for å bli medlem.", ". Log in under You to become a member."))
                .font(.archivo(14, vekt: 700)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func litenKnapp(_ tekst: String, gul: Bool) -> some View {
        Text(tekst).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 14).frame(height: 40).foregroundColor(gul ? Tema.morkBlekk : Tema.blekk)
            .background(RoundedRectangle(cornerRadius: 10).fill(gul ? Tema.gul : Tema.kort))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(gul ? Tema.morkBlekk : Tema.blekk, lineWidth: 2))
    }

    private func beskjed(_ tekst: String) -> some View {
        Text(tekst).font(.archivo(20, vekt: 900)).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
    }

    /// Lekvelgeren: den leken som passer best til antallet i rommet står øverst som et stort kort, resten som små kort med symbol
    /// i to kolonner. Ett trykk starter (med flere varianter velger verten i en meny først).
    private var leker: some View {
        let helt: RomLek? = m.anbefalt
        let resten: [RomLek] = m.leker.filter { $0.id != helt?.id }
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(m.T("Velg lek", "Pick a game").uppercased()).font(.archivo(12, vekt: 900)).opacity(0.6)
                Spacer(minLength: 8)
                Text("\(m.folk.count) " + m.T(m.folk.count == 1 ? "spiller" : "spillere", m.folk.count == 1 ? "player" : "players") + " · \(m.leker.count) " + m.T("leker", "games"))
                    .font(.archivo(11, vekt: 900)).lineLimit(1).padding(.horizontal, 8).padding(.vertical, 3)
                    .overlay(Capsule().stroke(Tema.blekk, lineWidth: 1.5))
            }
            if let h = helt { heltKort(h) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(resten) { l in litenStart(l) }
            }
        }
    }

    /// Det anbefalte kortet: symbolet ved navnet (ikke noe stort bilde – mindre rot), så hva leken går ut på og Start
    private func heltKort(_ l: RomLek) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                LekSymbol(id: l.id, navn: l.navn, storrelse: 60)
                VStack(alignment: .leading, spacing: 4) {
                    Text(l.navn.uppercased()).font(.archivo(21, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7)
                    HStack(spacing: 6) {
                        Text(LekeData.romSpillere(l.id)).font(.archivo(12, vekt: 700)).opacity(0.7)
                        if l.pluss { merke("PLUSS") }
                        if l.test { merke("TEST") }
                    }
                }
                Spacer(minLength: 0)
                infoKnapp(l)
            }
            if !l.om.isEmpty {
                Text(l.om).font(.archivo(14, vekt: 500)).opacity(0.85).fixedSize(horizontal: false, vertical: true)
            }
            startKnapp(l)
        }
        .padding(12)
        .background(Tema.kort)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Tema.morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 16).fill(Tema.morkBlekk).offset(x: 4, y: 4))
        .padding(.trailing, 4)
    }

    /// Et lite kort med symbolet: hele kortet er startknappen
    @ViewBuilder private func litenStart(_ l: RomLek) -> some View {
        litenStartKnapp(l).overlay(alignment: .topTrailing) { infoKnapp(l) }
    }

    /// ⓘ: hva leken går ut på og «Se en runde», uten å starte den
    private func infoKnapp(_ l: RomLek) -> some View {
        Button(action: { Haptikk.valg(); m.info = l }) {
            Image(systemName: "info.circle").font(.system(size: 19, weight: .semibold)).foregroundColor(Tema.blekk.opacity(0.7))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(m.T("Om ", "About ") + l.navn)
        .accessibilityIdentifier("info-" + l.id)
    }

    @ViewBuilder private func litenStartKnapp(_ l: RomLek) -> some View {
        if l.moduser.count > 1 {
            Button(action: { m.velgVariant(l) }) { litenKort(l) }
                .buttonStyle(.plain)
            .accessibilityIdentifier("start-" + l.id)
        } else {
            Button(action: { m.start(l, modus: l.moduser.first?.v ?? "*") }) { litenKort(l) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start-" + l.id)
        }
    }

    private func litenKort(_ l: RomLek) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            LekSymbol(id: l.id, navn: l.navn, storrelse: 46)
            Text(l.navn.uppercased()).font(.archivo(14, vekt: 900)).lineLimit(2).minimumScaleFactor(0.75)
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
            HStack(spacing: 6) {
                if m.travel == l.id { ProgressView().controlSize(.small).tint(Tema.blekk) }
                if LekeData.romMin(l.id) > m.folk.count {
                    Text(m.T("Trenger ", "Needs ") + "\(LekeData.romMin(l.id))").font(.archivo(12, vekt: 900)).foregroundColor(Tema.rust)
                } else {
                    Text(LekeData.romSpillere(l.id)).font(.archivo(12, vekt: 700)).opacity(0.7)
                }
                if l.pluss { merke("PLUSS") }
                if l.test { merke("TEST") }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundColor(Tema.blekk)
        .background(Tema.kort)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 3, y: 3))
        .opacity(m.travel.isEmpty || m.travel == l.id ? 1 : 0.5)
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    private func merke(_ t: String) -> some View {
        Text(t).font(.archivo(10, vekt: 900)).padding(.horizontal, 7).padding(.vertical, 3)
            .background(Capsule().fill(Tema.gul)).foregroundColor(Tema.morkBlekk)
    }

    /// Start – med flere varianter (snill/drøy, uke, tiår) velger verten i en meny først
    @ViewBuilder private func startKnapp(_ l: RomLek) -> some View {
        if l.moduser.count > 1 {
            Button(action: { m.velgVariant(l) }) { startEtikett(l) }
                .buttonStyle(.plain)
            .accessibilityIdentifier("start-" + l.id)
        } else {
            Button(action: { m.start(l, modus: l.moduser.first?.v ?? "*") }) { startEtikett(l) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start-" + l.id)
        }
    }

    private func startEtikett(_ l: RomLek) -> some View {
        HStack(spacing: 8) {
            if m.travel == l.id { ProgressView().tint(Tema.morkBlekk) }
            Text(m.T("Start", "Start").uppercased()).font(.archivo(15, vekt: 900))
        }
        .frame(maxWidth: .infinity).frame(height: 46).foregroundColor(Tema.morkBlekk)
        .background(RoundedRectangle(cornerRadius: 12).fill(Tema.gul))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
        .opacity(m.travel.isEmpty || m.travel == l.id ? 1 : 0.5)
    }
}

// MARK: - Med over nett?

/// ⓘ på et lekkort i lekvelgeren: «Se en runde», hva leken går ut på, og Start for verten
struct LekInfoArk: View {
    let l: RomLek
    var m: RomLobbyModell

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    LekSymbol(id: l.id, navn: l.navn, storrelse: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l.navn.uppercased()).font(.archivo(24, vekt: 900)).lineLimit(2).minimumScaleFactor(0.7)
                        Text(LekeData.romSpillere(l.id)).font(.archivo(13, vekt: 700)).opacity(0.7)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 22)
                if SeEnRunde.finnes(l.id) { SeEnRunde(lek: l.id, en: m.engelsk) }
                if !l.om.isEmpty { Text(l.om).font(.archivo(17, vekt: 500)).lineSpacing(3).fixedSize(horizontal: false, vertical: true) }
                if LekeData.romMin(l.id) > m.folk.count {
                    Text(m.T("Trenger ", "Needs ") + "\(LekeData.romMin(l.id)) " + m.T("spillere", "players")).font(.archivo(15, vekt: 900)).foregroundColor(Tema.rust)
                } else if m.erVert {
                    start
                }
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
            .foregroundColor(Tema.blekk)
        }
        .background(Tema.papir.ignoresSafeArea())
    }

    /// Start – med flere varianter velger verten i en meny først
    @ViewBuilder private var start: some View {
        if l.moduser.count > 1 {
            Button(action: { m.velgVariant(l) }) { etikett }.buttonStyle(.plain)
        } else {
            Button(action: { m.start(l, modus: l.moduser.first?.v ?? "*") }) { etikett }.buttonStyle(.plain)
        }
    }

    private var etikett: some View {
        Text((m.T("Start ", "Start ") + l.navn).uppercased()).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity).frame(height: 54).foregroundColor(Tema.morkBlekk)
            .background(RoundedRectangle(cornerRadius: 14).fill(Tema.gul))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 4, y: 4))
            .padding(.trailing, 4).padding(.top, 6)
    }
}

/// «Sitter du sammen med verten?» – ligger over festen når du kom inn fra en delt lenke. Svaret bestemmer hvor lyden spilles,
/// og de andre ser en klode på figuren din. Kan byttes senere under Mer.
struct NettSporsmaal: View {
    let vert: String
    let engelsk: Bool
    let svar: (Bool) -> Void

    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text((vert + T(" sin fest", "’s party")).uppercased()).font(.archivo(12, vekt: 900)).tracking(0.6).opacity(0.6)
            Text((T("Sitter du sammen med ", "Are you sitting with ") + vert + "?").uppercased())
                .font(.archivo(34, vekt: 900)).tracking(-0.5).lineSpacing(-4).minimumScaleFactor(0.6).fixedSize(horizontal: false, vertical: true)
            Text(T("Appen tilpasser lyden etter hvor du er. Du kan bytte senere under Mer.", "The app adjusts the sound to where you are. You can change it later under More."))
                .font(.archivo(15, vekt: 600)).fixedSize(horizontal: false, vertical: true)
            valg("sofa.fill", T("Ja, vi er i samme rom", "Yes, same room"), T("Lyden kommer fra TV-en eller telefonen til ", "The sound comes from the TV or the phone of ") + vert + ".", Tema.gul, id: "nett-nei") { svar(false) }
            valg("globe", T("Nei, jeg er med over nett", "No, I’m joining online"), T("Sanger og lyder spilles på din telefon. Ring de andre ved siden av.", "Songs and sounds play on your phone. Call the others on the side."), Tema.blaa, id: "nett-ja") { svar(true) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.top, 28).padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundColor(Tema.blekk)
        .background(Tema.papir.ignoresSafeArea())
    }

    private func valg(_ symbol: String, _ tittel: String, _ under: String, _ farge: Color, id: String, _ gjor: @escaping () -> Void) -> some View {
        Button(action: { Haptikk.trykk(.medium); gjor() }) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 19, weight: .bold)).frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white)).overlay(Circle().stroke(Tema.morkBlekk, lineWidth: 2.5))
                VStack(alignment: .leading, spacing: 3) {
                    Text(tittel.uppercased()).font(.archivo(20, vekt: 900)).fixedSize(horizontal: false, vertical: true)
                    Text(under).font(.archivo(14, vekt: 600)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .foregroundColor(Tema.morkBlekk)
            .padding(16).frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(ZStack {
                RoundedRectangle(cornerRadius: 14).fill(Tema.morkBlekk).offset(x: 5, y: 5)
                RoundedRectangle(cornerRadius: 14).fill(farge)
                RoundedRectangle(cornerRadius: 14).stroke(Tema.morkBlekk, lineWidth: 3)
            })
        }
        .buttonStyle(.plain).padding(.trailing, 5).accessibilityIdentifier(id)
    }
}

// MARK: - Stua (hvem er her, og slurkene) og Del ut

struct RomStuaArk: View {
    var m: RomLobbyModell
    /// Åpnet fra snakkebobla i leken: tastaturet er klart med en gang
    @State var skriver: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(m.T("Stua", "The living room")).font(.archivo(24, vekt: 900)).padding(.top, 22)
                // Leiligheten med hele gjengen, også mens leken pågår: du kan gå rundt her
                EtasjeFlateVisning(s: EtasjeStyring.felles)
                    .frame(maxWidth: .infinity).frame(height: 250)
                    .padding(.horizontal, -18)
                    .accessibilityIdentifier("stua-rom")
                if skriver {
                    SkriveLinje(paa: $skriver, engelsk: m.engelsk) { RomStyring.delt.si($0) }.padding(.horizontal, -18)
                } else {
                    Button(action: { Haptikk.valg(); RomStyring.delt.stortArk(); skriver = true }) {
                        HStack(spacing: 6) {
                            Image(systemName: "bubble.left.fill").font(.system(size: 15, weight: .bold))
                            Text(m.T("Si noe", "Say it").uppercased()).font(.archivo(15, vekt: 900))
                        }
                        .frame(maxWidth: .infinity).frame(height: 46).foregroundColor(Tema.morkBlekk)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Tema.gul))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Tema.morkBlekk, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("stua-si-noe")
                }
                ForEach(m.folk) { p in
                    HStack(spacing: 10) {
                        Figur(p.png, 44)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.navn + (p.meg ? m.T(" (deg)", " (you)") : "")).font(.archivo(16, vekt: 800)).lineLimit(1)
                            if p.vert { Text(m.T("Vert", "Host")).font(.archivo(11, vekt: 800)).foregroundColor(Tema.rust) }
                        }
                        Spacer()
                        Text("\(p.slurker)").font(.archivo(20, vekt: 900))
                        Text(p.slurker == 1 ? m.T("slurk", "sip") : m.T("slurker", "sips")).font(.archivo(12, vekt: 700)).opacity(0.7)
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(.horizontal, 18).padding(.bottom, 24)
        }
        .background(Tema.papir.ignoresSafeArea())
        .foregroundColor(Tema.blekk)
        // Du ser rommet: det som er sagt, er sett
        .onAppear { m.visPrat = true; m.lesPrat() }
        .onDisappear { m.visPrat = false }
    }
}

// MARK: - Del ut: «Noen spanderer»

/// Ett øyeblikk i køen: hvem som fikk, og hvor mange. Hvem som ga, vet ikke telefonen.
struct SkaalOyeblikk { let nr: Int; let id: String; let n: Int }

/// Papirtonene arket og knappene bruker (faste, like i lyst og mørkt)
private let spHand = Color(red: 1, green: 0.945, blue: 0.871)
private let spAv = Color(red: 0.937, green: 0.902, blue: 0.855)

/// Glasset fra nettsiden (24 × 28): bredt oppe, smalt nede
private struct SlurkGlass: Shape {
    func path(in r: CGRect) -> Path {
        let sx: CGFloat = r.width / 24, sy: CGFloat = r.height / 28
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 4 * sx, y: r.minY + 3 * sy))
        p.addLine(to: CGPoint(x: r.minX + 20 * sx, y: r.minY + 3 * sy))
        p.addLine(to: CGPoint(x: r.minX + 18.2 * sx, y: r.minY + 25 * sy))
        p.addLine(to: CGPoint(x: r.minX + 5.8 * sx, y: r.minY + 25 * sy))
        p.closeSubpath()
        return p
    }
}

/// Banneret alle andre enn mottakeren ser øverst i fire sekunder: figuren, «IDA DRIKKER 2» og plassen i køen.
/// Det tar ikke imot trykk, så leken under virker som før.
struct SkaalBanner: View {
    let navn: String
    let png: String
    let n: Int
    let i: Int
    let av: Int
    let alkoholfri: Bool
    let engelsk: Bool
    @State private var inne = false
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var tittel: String {
        if alkoholfri { return navn + T(" får ", " gets ") + "\(n) " + (n == 1 ? T("straffepoeng", "penalty point") : T("straffepoeng", "penalty points")) }
        return navn + T(" drikker ", " drinks ") + "\(n)"
    }
    private var under: String {
        let hvem: String = alkoholfri ? T("Noen deler ut", "Someone’s handing out") : T("Noen spanderer", "Someone’s buying")
        return av > 1 ? hvem + " · \(i)" + T(" av ", " of ") + "\(av)" : hvem
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Figur(png, 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text(tittel.uppercased()).font(.archivo(30, vekt: 900)).lineLimit(2).minimumScaleFactor(0.6)
                    Text(under).font(.archivo(15, vekt: 800)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .foregroundColor(Tema.morkBlekk)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 6).fill(Tema.oransje))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tema.morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 6).fill(Tema.morkBlekk).offset(x: 5, y: 5))
            .padding(.horizontal, 12).padding(.top, 8)
            .offset(y: inne ? 0 : -160).opacity(inne ? 1 : 0)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { inne = true } }
        .accessibilityElement(children: .combine)
    }
}

/// Mottakerens skjerm: «Noen spanderer på deg», antallet som digre tall, figuren din, og «Skål, drukket» for å kvittere.
/// Den blir stående til du trykker.
struct SkaalFikk: View {
    let n: Int
    let png: String
    /// Slurkene dine i kveld, og om det er flest i rommet
    let faatt: Int
    let mest: Bool
    /// Hvor mange til som venter på deg etter denne
    let venter: Int
    let alkoholfri: Bool
    let engelsk: Bool
    let kvitter: () -> Void
    @State private var inne = false
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var ord: String {
        if alkoholfri { return n == 1 ? T("straffepoeng", "penalty point") : T("straffepoeng", "penalty points") }
        return n == 1 ? T("slurk", "sip") : T("slurker", "sips")
    }
    private var under: String {
        var t: String = T("Fått ", "Got ") + "\(faatt)" + T(" i kveld", " tonight")
        if mest { t += T(" · mest i rommet", " · most in the room") }
        if venter > 0 { t += " · \(venter)" + T(" til venter", " more waiting") }
        return t
    }
    var body: some View {
        VStack(spacing: 0) {
            Text((alkoholfri ? T("Noen gir deg", "Someone hands you") : T("Noen spanderer på deg", "Someone’s buying you")).uppercased())
                .font(.archivo(34, vekt: 900)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(n)").font(.archivo(170, vekt: 900)).monospacedDigit()
                Text(ord.uppercased()).font(.archivo(44, vekt: 900))
            }
            .lineLimit(1).minimumScaleFactor(0.4)
            .scaleEffect(inne ? 1 : 1.5).opacity(inne ? 1 : 0)
            Spacer(minLength: 8)
            Figur(png).frame(maxWidth: 240, maxHeight: 240)
            Button(action: kvitter) {
                Text((alkoholfri ? T("Greit, notert", "Fine, noted") : T("Skål, drukket", "Cheers, done")).uppercased())
                    .font(.archivo(26, vekt: 900)).frame(maxWidth: .infinity).frame(height: 68).foregroundColor(Tema.lys)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Tema.morkBlekk))
                    .background(RoundedRectangle(cornerRadius: 6).fill(Tema.morkBlekk.opacity(0.35)).offset(x: 5, y: 5))
            }
            .buttonStyle(.plain).accessibilityIdentifier("skaal-drukket")
            Text(under).font(.archivo(17, vekt: 800)).multilineTextAlignment(.center).padding(.top, 16)
        }
        .foregroundColor(Tema.morkBlekk)
        .padding(.horizontal, 22).padding(.top, 40).padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tema.gul.ignoresSafeArea())
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15)) { inne = true } }
    }
}

private var skaalBannerVert: UIViewController?
private var skaalBannerArbeid: DispatchWorkItem?
private var skaalFikkVert: UIViewController?
extension SkallViewController {
    /// Flaten over alt annet, også over ark som er oppe: vinduet (eller skallet selv før det står i et vindu)
    private var skaalFlate: UIView { view.window ?? view }

    /// Banneret øverst i knappe fire sekunder. Det tar ikke imot trykk.
    func visSkaalBanner(_ banner: SkaalBanner) {
        skaalBannerArbeid?.cancel(); skaalBannerVert?.view.removeFromSuperview()
        let flate: UIView = skaalFlate
        let vert = UIHostingController(rootView: banner)
        vert.view.backgroundColor = .clear
        vert.view.isUserInteractionEnabled = false
        vert.view.frame = flate.bounds
        vert.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        flate.addSubview(vert.view)
        // Har du selv fått, ligger skjermen din øverst
        if let over = skaalFikkVert?.view, over.superview === flate { flate.bringSubviewToFront(over) }
        skaalBannerVert = vert
        let arbeid = DispatchWorkItem {
            UIView.animate(withDuration: 0.25, animations: { vert.view.alpha = 0 }) { _ in vert.view.removeFromSuperview(); if skaalBannerVert === vert { skaalBannerVert = nil } }
        }
        skaalBannerArbeid = arbeid
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(3800), execute: arbeid)
    }

    /// Mottakerens skjerm: står til den kvitteres (skjulSkaalFikk)
    func visSkaalFikk(_ skjerm: SkaalFikk) {
        skaalFikkVert?.view.removeFromSuperview()
        let flate: UIView = skaalFlate
        let vert = UIHostingController(rootView: skjerm)
        vert.view.backgroundColor = .clear
        vert.view.frame = flate.bounds
        vert.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        flate.addSubview(vert.view)
        skaalFikkVert = vert
    }

    func skjulSkaalFikk() {
        guard let vert = skaalFikkVert else { return }
        skaalFikkVert = nil
        UIView.animate(withDuration: 0.2, animations: { vert.view.alpha = 0 }) { _ in vert.view.removeFromSuperview() }
    }
}

/// Giverens ark: trykk på dem som skal drikke, ett glass per trykk (eller pluss og minus). Øverst står hvor mange du har igjen,
/// og på hvert kort hvor mange den personen får og hva hen har fått i kveld. Ingenting høres eller synes i rommet når du sender –
/// det kommer noen sekunder senere, uten avsender.
struct DelUtArk: View {
    let folk: [RomFolk]
    let gi: Int
    let alkoholfri: Bool
    let engelsk: Bool
    let send: ([String: Int]) -> Void
    @State private var n: [String: Int] = [:]

    private var sum: Int { n.values.reduce(0, +) }
    private var igjen: Int { gi - sum }
    private func T(_ no: String, _ en: String) -> String { engelsk ? en : no }
    private var haandTekst: String {
        if igjen == 0 { return T("Alle \(gi) er plassert", "All \(gi) are placed") }
        if sum == 0 { return alkoholfri ? T("Trykk på den som skal få", "Tap whoever should get them") : T("Trykk på den som skal drikke", "Tap whoever should drink") }
        return "\(igjen)" + T(" igjen – send nå eller spar dem", " left – send now or save them")
    }
    private var sendTekst: String {
        if sum == 0 { return T("Velg hvem", "Choose who") }
        return igjen > 0 ? T("Send \(sum) i skjul", "Send \(sum) in secret") : T("Send i skjul", "Send in secret")
    }
    private func leggTil(_ id: String) {
        guard igjen > 0 else { return }
        Haptikk.trykk()
        n[id, default: 0] += 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text((T("Del ut ", "Hand out ") + "\(gi)").uppercased()).font(.archivo(40, vekt: 900)).padding(.top, 24)
            HStack(spacing: 12) {
                if gi <= 8 {
                    HStack(spacing: 5) {
                        ForEach(0..<gi, id: \.self) { i in
                            SlurkGlass().fill(i < igjen ? Tema.gul : Color.clear)
                                .overlay(SlurkGlass().stroke(Tema.morkBlekk, style: StrokeStyle(lineWidth: 2.2, lineJoin: .round, dash: i < igjen ? [] : [3, 2.5])))
                                .frame(width: 20, height: 24)
                        }
                    }
                }
                Text(haandTekst).font(.archivo(16, vekt: 800)).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).padding(.vertical, 8).frame(minHeight: 50)
            .background(RoundedRectangle(cornerRadius: 6).fill(spHand))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tema.morkBlekk, lineWidth: 2.5))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
                    ForEach(folk) { p in kort(p) }
                    if folk.count > 1 { alleKort }
                }
                .padding(.top, 12).padding(.trailing, 10).padding(.bottom, 6)
            }
            Button(action: { send(n) }) {
                Text(sendTekst.uppercased()).font(.archivo(24, vekt: 900)).frame(maxWidth: .infinity).frame(height: 64)
                    .foregroundColor(Tema.morkBlekk.opacity(sum == 0 ? 0.55 : 1))
                    .background(RoundedRectangle(cornerRadius: 6).fill(sum == 0 ? spAv : Tema.gul))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tema.morkBlekk.opacity(sum == 0 ? 0.55 : 1), lineWidth: 3))
                    .background(RoundedRectangle(cornerRadius: 6).fill(sum == 0 ? Color.clear : Tema.morkBlekk).offset(x: 5, y: 5))
            }
            .buttonStyle(.plain).disabled(sum == 0)
            .accessibilityIdentifier("del-ut-send")
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "eye.slash").font(.system(size: 17, weight: .bold))
                Text(T("Ingen ser at det var deg. Telefonen er stille, og rommet får vite det om noen sekunder.", "Nobody sees it was you. Your phone stays silent, and the room finds out in a few seconds."))
                    .font(.archivo(15, vekt: 600)).fixedSize(horizontal: false, vertical: true)
            }
            .opacity(0.8)
        }
        .padding(.horizontal, 18).padding(.bottom, 18)
        .background(Tema.lys.ignoresSafeArea())
        .foregroundColor(Tema.morkBlekk)
    }

    /// Én person: trykk på figuren for å gi et glass. Merket oppe til høyre viser hvor mange hen får.
    private func kort(_ p: RomFolk) -> some View {
        let ant: Int = n[p.id] ?? 0
        return VStack(spacing: 6) {
            Button(action: { leggTil(p.id) }) {
                VStack(spacing: 3) {
                    Figur(p.png, 62)
                    Text(p.navn.uppercased()).font(.archivo(16, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                    Text(T("fått ", "got ") + "\(p.slurker)" + T(" i kveld", " tonight")).font(.archivo(12, vekt: 700)).opacity(0.8).lineLimit(1).minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(igjen == 0)
            .accessibilityLabel(T("Én til ", "One for ") + p.navn)
            HStack(spacing: 6) {
                steg("minus", paa: ant > 0) { n[p.id] = max(0, ant - 1) }
                steg("plus", paa: igjen > 0) { n[p.id] = ant + 1 }
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(ant > 0 ? Tema.gul : Color.white))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tema.morkBlekk, lineWidth: 2.5))
        .background(RoundedRectangle(cornerRadius: 6).fill(Tema.morkBlekk).offset(x: 3, y: 3))
        .overlay(alignment: .topTrailing) {
            if ant > 0 {
                Text("\(ant)").font(.archivo(24, vekt: 900)).monospacedDigit().frame(minWidth: 38, minHeight: 38)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Tema.oransje))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Tema.morkBlekk, lineWidth: 2.5))
                    .offset(x: 10, y: -10)
            }
        }
    }

    /// «Én til alle»: ett glass til hver, når du har nok igjen
    private var alleKort: some View {
        let kan: Bool = igjen >= folk.count
        return Button(action: { Haptikk.trykk(); for p in folk { n[p.id, default: 0] += 1 } }) {
            VStack(spacing: 4) {
                Text(T("Én til alle", "One each").uppercased()).font(.archivo(16, vekt: 900)).multilineTextAlignment(.center)
                Text(T("krever ", "needs ") + "\(folk.count)").font(.archivo(12, vekt: 700))
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(RoundedRectangle(cornerRadius: 6).fill(spHand))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Tema.morkBlekk, style: StrokeStyle(lineWidth: 2.5, dash: [6, 4])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!kan).opacity(kan ? 1 : 0.45)
        .accessibilityIdentifier("del-ut-alle")
    }

    private func steg(_ symbol: String, paa: Bool, _ gjor: @escaping () -> Void) -> some View {
        Button(action: { Haptikk.trykk(); gjor() }) {
            Image(systemName: symbol).font(.system(size: 15, weight: .heavy)).frame(maxWidth: .infinity).frame(height: 40)
                .foregroundColor(Tema.morkBlekk.opacity(paa ? 1 : 0.4))
                .background(RoundedRectangle(cornerRadius: 4).fill(paa ? Tema.lys : spAv))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Tema.morkBlekk.opacity(paa ? 1 : 0.4), lineWidth: 2.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!paa)
        .accessibilityLabel(symbol == "minus" ? T("Én færre", "One fewer") : T("Én flere", "One more"))
    }
}
