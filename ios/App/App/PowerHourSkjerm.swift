import SwiftUI
import UIKit
import WebKit

/// Power hour som native skjerm: verten velger 20, 40 eller 60 minutter og starter klokka. Hvert hele minutt er en
/// skål – skjermen blir gul, og du trykker «Drukket» før neste skål for å holde rekka di.
/// Skjermen leser rommet selv (LekKobling/RomKlient). Serveren har ingen klokke som går: alt regnes ut her fra
/// starttidspunktet og serverens tid (phVisning i rom.ts), så alle telefonene og TV-en skåler i samme sekund.
struct PhFolk: Identifiable { let id: String; let navn: String; let png: String; let sist: Int; let rekke: Int; let over: Bool }
struct PhPlass: Identifiable { let id: String; let navn: String; let png: String; let antall: Int; let best: Int; let fullfort: Bool }

struct PhData {
    var en = false
    var fase = "klar", lengde = 40, vert = false, vertNavn = "", nokkel = ""
    /// Serverens klokke i millisekunder: når klokka startet, når den ble satt på pause (0 = går) og når leken er over
    var start: Double = 0, pauset: Double = 0, slutt: Double = 0
    var folk: [PhFolk] = [], megSist = 0, megOver = false
    var tavle: [PhPlass] = []
    var stua = "Stua", mer = "Mer"

    init(rom t: RomTilstand, hoder: [String: [String: String]]) {
        let s: JSONVerdi = t.spill ?? .null
        let eng: Bool = t.lang == "en"
        en = eng
        func T(_ no: String, _ e: String) -> String { eng ? e : no }
        func tall(_ v: JSONVerdi?) -> Int { Int(v?.tall ?? 0) }
        let meg: String = t.meg ?? ""

        fase = s["fase"]?.tekst ?? "klar"
        lengde = max(1, tall(s["lengde"]))
        vert = t.jegErVert
        vertNavn = t.spiller(t.vert)?.navn ?? "?"
        start = s["start"]?.tall ?? 0
        pauset = s["pauset"]?.tall ?? 0
        slutt = s["slutt"]?.tall ?? 0
        nokkel = "\(tall(s["runde"])):\(Int(start))"

        let sist: [String: JSONVerdi] = s["sist"]?.objekt ?? [:]
        let rekke: [String: JSONVerdi] = s["rekke"]?.objekt ?? [:]
        let over: [String] = (s["over"]?.liste ?? []).compactMap(\.tekst)
        folk = t.spillere.map { p in
            PhFolk(id: p.id, navn: p.id == meg ? T("Du", "You") : p.navn, png: figurPng(hoder, p.id), sist: tall(sist[p.id]), rekke: tall(rekke[p.id]), over: over.contains(p.id))
        }
        megSist = tall(sist[meg])
        megOver = over.contains(meg)
        tavle = (s["tavle"]?.liste ?? []).map { x in
            let id: String = x["id"]?.tekst ?? ""
            return PhPlass(id: id, navn: id == meg ? T("Du", "You") : (x["navn"]?.tekst ?? "?"), png: figurPng(hoder, id),
                           antall: tall(x["antall"]), best: tall(x["best"]), fullfort: x["fullfort"]?.bool ?? false)
        }
        stua = T("Stua", "Lounge"); mer = T("Mer", "More")
    }

    /// Hvilken skål vi er på: 0 før den første, så 1 … lengde
    func skaal(_ naa: Double) -> Int {
        guard start > 0 else { return 0 }
        let gaatt: Double = (pauset > 0 ? pauset : naa) - start
        return max(0, min(lengde, Int((gaatt / 60000).rounded(.down))))
    }
    /// Klokka er ute (et halvt minutt etter siste skål, så alle rekker å trykke)
    func ute(_ naa: Double) -> Bool { fase == "ferdig" || (fase == "gaar" && pauset == 0 && slutt > 0 && naa >= slutt) }
    /// Sekunder til neste skål (eller til klokka er ute), og hvor langt minuttet har kommet (0–1)
    func tid(_ naa: Double, _ m: Int) -> (sek: Int, del: Double) {
        let tidNaa: Double = pauset > 0 ? pauset : naa
        let siste: Bool = m >= lengde
        let igjen: Double = siste ? slutt - tidNaa : start + Double(m + 1) * 60000 - tidNaa
        let sek: Int = max(0, Int((igjen / 1000).rounded(.up)))
        let del: Double = siste ? 1 : max(0, min(1, 1 - igjen / 60000))
        return (sek: sek, del: del)
    }
}

@MainActor
@Observable
final class PhModell: HarFigurer {
    var d: PhData? = nil
    let blokker = KortModell()
    private let kobling = LekKobling("ph")
    /// Serverens klokke minus telefonens: alle skåler i samme sekund
    @ObservationIgnored private(set) var avvik: Double = 0
    @ObservationIgnored private var avvikFra: Double = 0
    @ObservationIgnored private var sender = false
    /// Følger klokka mens leken går: skål-lyden hvert minutt, og beskjed til rommet når tida er ute
    @ObservationIgnored private var vakt: Task<Void, Never>? = nil
    @ObservationIgnored private var sistSkaal: Int = -1
    @ObservationIgnored private var sluttSendt = ""
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    private let hvaNaa = HvaNaa("powerhour", igjen: ("Spill igjen", "Play again"), under: ("Like lenge en gang til", "The same length once more"))
    init() { kobling.endret = { [weak self] in self?.bygg() }; hvaNaa.blokker = blokker }

    var naa: Double { Date().timeIntervalSince1970 * 1000 + avvik }

    func sett(_ dict: [String: Any]) {
        blokker.sett(["blokker": dict["slutt"] as? [[String: Any]] ?? [], "naa": dict["naa"] ?? 0])
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); hvaNaa.nullstill(); stoppVakt(); d = nil; sender = false; sluttSendt = "" }

    private func stoppVakt() { vakt?.cancel(); vakt = nil; sistSkaal = -1 }

    private func bygg() {
        hvaNaa.oppdater(koblet: kobling.direkte)
        guard let t = kobling.tilstand("powerhour") else { return }
        if t.naa > 0 && t.naa != avvikFra { avvikFra = t.naa; avvik = t.naa - Date().timeIntervalSince1970 * 1000 }
        let ny = PhData(rom: t, hoder: kobling.hoder)
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { d = ny }
        if ny.fase == "gaar" {
            if vakt == nil {
                vakt = Task { [weak self] in
                    while !Task.isCancelled {
                        self?.tikk()
                        try? await Task.sleep(nanoseconds: 250_000_000)
                    }
                }
            }
        } else {
            stoppVakt()
        }
    }

    private func tikk() {
        guard let d, d.fase == "gaar" else { return }
        let tid: Double = naa
        let m: Int = d.skaal(tid)
        if sistSkaal >= 0 && m > sistSkaal && d.pauset == 0 { Lyd.spill("skaal"); Haptikk.trykk(.heavy) }
        sistSkaal = m
        if d.vert && d.ute(tid) && sluttSendt != d.nokkel {
            sluttSendt = d.nokkel
            Task { _ = await kobling.gjor(["handling": "ph-slutt"], ellers: "ph-slutt") }
        }
    }

    func lengde(_ n: Int) { send(["handling": "ph-lengde", "antall": n], "ph-lengde") }
    func start() { send(["handling": "ph-start"], "ph-start", stil: .medium) }
    func pause() { send(["handling": "ph-pause"], "ph-pause") }
    func avslutt() { send(["handling": "ph-avslutt"], "ph-avslutt") }
    func over() { send(["handling": "ph-over"], "ph-over") }
    func drukket() { send(["handling": "ph-drukket"], "ph-drukket", stil: .medium) }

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

struct PowerHourSkjerm: View {
    var m: PhModell
    @State private var spor = false
    private let gronn = Color(red: 0.043, green: 0.478, blue: 0.278)

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                // Klokka tegnes fire ganger i sekundet rett fra starttidspunktet – rommet trenger ikke si fra hvert sekund
                TimelineView(.periodic(from: .now, by: 0.25)) { tid in
                    innhold(d, tid.date.timeIntervalSince1970 * 1000 + m.avvik)
                }
            }
        }
        .foregroundColor(blekk)
        .confirmationDialog(m.d?.en == true ? "End Power hour now?" : "Avslutte Power hour nå?", isPresented: $spor, titleVisibility: .visible) {
            Button(m.d?.en == true ? "End now" : "Avslutt nå", role: .destructive) { m.avslutt() }
            Button(m.d?.en == true ? "Keep going" : "Fortsett", role: .cancel) {}
        }
    }

    private func T(_ d: PhData, _ no: String, _ eng: String) -> String { d.en ? eng : no }

    private func innhold(_ d: PhData, _ naa: Double) -> some View {
        let nr: Int = d.skaal(naa)
        let ute: Bool = d.ute(naa)
        let venter: Bool = d.fase == "gaar" && !ute && nr >= 1 && d.megSist < nr && !d.megOver && d.pauset == 0
        var chip: String = T(d, "Klar?", "Ready?")
        if ute { chip = T(d, "Ferdig", "Done") }
        else if d.fase == "gaar" && d.pauset > 0 { chip = T(d, "Pause", "Paused") }
        else if venter { chip = T(d, "Skål!", "Cheers!") }
        else if d.fase == "gaar" && nr >= d.lengde { chip = T(d, "Siste skål", "Last cheers") }
        else if d.fase == "gaar" { chip = T(d, "Minutt ", "Minute ") + String(nr + 1) }
        let tittel: String = "Power hour · " + String(d.lengde) + T(d, d.lengde == 1 ? " minutt" : " minutter", d.lengde == 1 ? " minute" : " minutes")
        return VStack(spacing: 0) {
            Topplinje(tittel: tittel, chip: chip, uthevet: venter, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if ute { slutt(d) }
                    else if d.fase == "klar" { klar(d) }
                    else { gaar(d, naa, nr, venter) }
                }
                .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
            }
        }
    }

    // MARK: Før klokka starter

    @ViewBuilder private func klar(_ d: PhData) -> some View {
        ring(String(d.lengde), T(d, "slurker", "sips"), 1)
        Text(T(d, "Én slurk hvert minutt. Trykk «Drukket» før neste skål for å holde rekka.", "One sip every minute. Tap “Done” before the next cheers to keep your streak."))
            .font(.archivo(15, vekt: 700)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).opacity(0.75)
        if d.vert {
            HStack(spacing: 8) {
                lengdeKort(d, 20, T(d, "Oppvarming", "Warm-up"))
                lengdeKort(d, 40, T(d, "Vanlig vors", "Regular"))
                lengdeKort(d, 60, T(d, "Ekte power hour", "Real power hour"))
            }
            stor(T(d, "Start klokka", "Start the clock")) { m.start() }
            Text(T(d, "Sett på spillelista deres først", "Put your playlist on first")).font(.archivo(14, vekt: 700)).opacity(0.7)
        } else {
            Text(d.vertNavn + T(d, " starter klokka …", " starts the clock …")).font(.archivo(15, vekt: 700)).opacity(0.7)
        }
    }

    private func lengdeKort(_ d: PhData, _ n: Int, _ navn: String) -> some View {
        let paa: Bool = d.lengde == n
        return Button(action: { m.lengde(n) }) {
            VStack(spacing: 2) {
                Text(String(n) + " MIN").font(.archivo(18, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                Text(navn).font(.archivo(11, vekt: 700)).lineLimit(1).minimumScaleFactor(0.6).opacity(0.75)
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 4).frame(maxWidth: .infinity).frame(height: 64)
            .background(RoundedRectangle(cornerRadius: 10).fill(paa ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 3, y: 3))
        }.buttonStyle(.plain)
    }

    // MARK: Mens klokka går

    @ViewBuilder private func gaar(_ d: PhData, _ naa: Double, _ nr: Int, _ venter: Bool) -> some View {
        let t: (sek: Int, del: Double) = d.tid(naa, nr)
        if venter {
            skaalKort(d, nr, t.sek)
        } else {
            let under: String = d.pauset > 0 ? T(d, "pause", "paused") : nr >= d.lengde ? T(d, "sek igjen", "sec left") : T(d, "sek til skål", "sec to cheers")
            ring(String(t.sek), under, t.del)
        }
        ruter(d, nr)
        kort(VStack(spacing: 0) {
            ForEach(d.folk) { f in
                HStack(spacing: 8) {
                    Figur(f.png, 32).opacity(f.over ? 0.4 : 1)
                    Text(f.navn).font(.archivo(15, vekt: 800)).lineLimit(1).opacity(f.over ? 0.5 : 1)
                    Spacer(minLength: 6)
                    status(d, f, nr)
                }
                .padding(.vertical, 7)
            }
        })
        if d.pauset > 0 {
            if d.vert { stor(T(d, "Fortsett", "Resume")) { m.pause() } }
            else { Text(d.vertNavn + T(d, " har satt klokka på pause", " has paused the clock")).font(.archivo(14, vekt: 700)).opacity(0.7) }
        }
        VStack(spacing: 0) {
            lenke(d.megOver ? T(d, "Jeg er med igjen", "I am back in") : T(d, "Jeg står over", "I am sitting out")) { m.over() }
            if d.vert {
                if d.pauset == 0 { lenke(T(d, "Pause", "Pause")) { m.pause() } }
                lenke(T(d, "Avslutt nå", "End now")) { spor = true }
            }
        }
    }

    /// Rekka til én spiller akkurat nå: «13 på rad», «Røk på 9» eller «Står over»
    private func status(_ d: PhData, _ f: PhFolk, _ nr: Int) -> some View {
        var tekst: String = T(d, "Klar", "Ready")
        var farge: Color = blekk
        if f.over { tekst = T(d, "Står over", "Sitting out") }
        else if f.sist > 0 && f.sist >= nr - 1 { tekst = String(f.rekke) + T(d, " på rad", " in a row"); farge = gronn }
        else if nr >= 2 { tekst = T(d, "Røk på ", "Broke at ") + String(f.sist + 1); farge = rust }
        return Text(tekst).font(.archivo(14, vekt: 900)).foregroundColor(farge).lineLimit(1).opacity(f.over ? 0.5 : 1)
    }

    /// Ringen som fylles gjennom minuttet, med sekundene til neste skål i midten
    private func ring(_ stort: String, _ lite: String, _ del: Double) -> some View {
        ZStack {
            Circle().stroke(blekk.opacity(0.14), lineWidth: 14)
            Circle().trim(from: 0, to: CGFloat(del)).stroke(oransje, style: StrokeStyle(lineWidth: 14, lineCap: .round)).rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: del)
            VStack(spacing: 0) {
                Text(stort).font(.archivo(76, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text(lite.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.65)
            }
        }
        .frame(width: 208, height: 208).padding(.vertical, 8)
    }

    /// Skålen: gult kort med én stor knapp
    private func skaalKort(_ d: PhData, _ nr: Int, _ sek: Int) -> some View {
        let med: [PhFolk] = d.folk.filter { !$0.over }
        let drukket: Int = med.filter { $0.sist == nr }.count
        let oppe: String = T(d, "Skål nr ", "Cheers no. ") + String(nr) + T(d, " av ", " of ") + String(d.lengde)
        let nede: String = String(drukket) + T(d, " av ", " of ") + String(med.count) + T(d, " har drukket · neste om ", " have had theirs · next in ") + String(sek) + " s"
        return VStack(spacing: 12) {
            Text(oppe.uppercased()).font(.archivo(13, vekt: 900))
            Text(T(d, "SKÅL!", "CHEERS!")).font(.archivo(84, vekt: 900)).lineLimit(1).minimumScaleFactor(0.5)
            Button(action: { m.drukket() }) {
                Text(T(d, "DRUKKET", "DONE")).font(.archivo(38, vekt: 900)).foregroundColor(morkBlekk)
                    .frame(maxWidth: .infinity).frame(height: 132)
                    .background(RoundedRectangle(cornerRadius: 14).fill(oransje)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 4))
                    .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
            }.buttonStyle(.plain)
            Text(nede).font(.archivo(13, vekt: 800)).monospacedDigit()
        }
        .foregroundColor(morkBlekk).padding(.horizontal, 16).padding(.vertical, 18).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    /// Tjue ruter for hele leken: gule er tatt, den oransje er der dere er nå
    private func ruter(_ d: PhData, _ nr: Int) -> some View {
        let per: Int = max(1, d.lengde / 20)
        let antall: Int = min(20, d.lengde)
        let kolonner: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: 4), count: 10)
        let hint: String = per == 1 ? T(d, "Hver rute er ett minutt", "Each box is one minute") : per == 2 ? T(d, "Hver rute er to minutter", "Each box is two minutes") : T(d, "Hver rute er tre minutter", "Each box is three minutes")
        return VStack(spacing: 6) {
            LazyVGrid(columns: kolonner, spacing: 4) {
                ForEach(0..<antall, id: \.self) { i in
                    let farge: Color = nr >= (i + 1) * per ? gul : nr >= i * per ? oransje : kortFarge
                    RoundedRectangle(cornerRadius: 3).fill(farge).frame(height: 14).overlay(RoundedRectangle(cornerRadius: 3).stroke(blekk, lineWidth: 2))
                }
            }
            Text(hint).font(.archivo(12, vekt: 700)).opacity(0.65)
        }
    }

    // MARK: Til slutt

    @ViewBuilder private func slutt(_ d: PhData) -> some View {
        let full: [PhPlass] = d.tavle.filter { $0.fullfort }
        VStack(spacing: 8) {
            Text((full.isEmpty ? T(d, "Ingen holdt rekka helt inn", "Nobody kept the streak all the way") : T(d, "Holdt rekka helt inn", "Kept the streak all the way")).uppercased())
                .font(.archivo(13, vekt: 900)).multilineTextAlignment(.center)
            if !full.isEmpty {
                LazyVGrid(columns: benkKolonner(72), spacing: 8) {
                    ForEach(full) { p in
                        VStack(spacing: 2) {
                            Figur(p.png, 56)
                            Text(p.navn).font(.archivo(14, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(width: 72)
                    }
                }
            }
        }
        .foregroundColor(morkBlekk).padding(.vertical, 16).padding(.horizontal, 12).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        kort(VStack(spacing: 0) {
            ForEach(d.tavle.sorted { $0.best > $1.best }) { p in
                HStack(spacing: 8) {
                    Figur(p.png, 32)
                    Text(p.navn + " · " + String(p.antall) + T(d, p.antall == 1 ? " skål" : " skåler", " cheers")).font(.archivo(15, vekt: 800)).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 6)
                    Text(String(p.best) + T(d, " på rad", " in a row")).font(.archivo(15, vekt: 900)).lineLimit(1)
                }
                .padding(.vertical, 7)
            }
        })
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
