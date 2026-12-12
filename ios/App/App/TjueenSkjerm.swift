import SwiftUI
import UIKit
import WebKit

/// 21 med terninger som native skjerm: ett felles tall stiger mot 21. Den som har turen, triller én eller to
/// terninger på sin egen telefon. Akkurat 21 = del ut 3, over 21 = du sprakk og drikker det du gikk over.
/// Skjermen leser rommet selv (LekKobling/RomKlient) og sender kastet rett dit (tjVisning/tjHandling i rom.ts).
struct TjFolk: Identifiable { let id: String; let navn: String; let png: String; let tur: Bool; let status: String }
struct TjSist { let id: String; let terninger: [Int]; let sum: Int; let foer: Int; let etter: Int; let utfall: String; let slurker: Int; let tekst: String }
struct TjPlass: Identifiable { let id: String; let navn: String; let png: String; let sprekk: Int; let blink: Int; let slurker: Int }

struct TjData {
    var en = false
    var fase = "klar", lengde = 5, sprekk = 0, tall = 0, nr = 0, vert = false, vertNavn = ""
    var tur = "", turNavn = "", min = false
    var folk: [TjFolk] = [], sist: TjSist? = nil, tavle: [TjPlass] = []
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
        sprekk = tall(s["sprekk"])
        self.tall = tall(s["tall"])
        nr = tall(s["nr"])
        vert = t.jegErVert
        vertNavn = t.spiller(t.vert)?.navn ?? "?"
        tur = s["tur"]?.tekst ?? ""
        turNavn = t.spiller(tur)?.navn ?? "?"
        min = tur == meg && fase == "spill"

        let stat: [String: JSONVerdi] = s["stat"]?.objekt ?? [:]
        let turId: String = tur
        let iSpill: Bool = fase == "spill"
        folk = t.spillere.map { p in
            let x: JSONVerdi = stat[p.id] ?? .null
            let sp: Int = tall(x["sprekk"])
            let bl: Int = tall(x["blink"])
            var status: String = "–"
            if iSpill && p.id == turId { status = T("har turen", "to roll") }
            else if sp > 0 || bl > 0 {
                let a: String = bl > 0 ? T("traff 21", "hit 21") : ""
                let b: String = sp > 0 ? T("sprakk ", "bust ") + String(sp) : ""
                status = a.isEmpty ? b : b.isEmpty ? a : a + " · " + b
            }
            return TjFolk(id: p.id, navn: p.id == meg ? T("Du", "You") : p.navn, png: figurPng(hoder, p.id), tur: iSpill && p.id == turId, status: status)
        }

        if let x = s["sist"], x != .null {
            let id: String = x["id"]?.tekst ?? ""
            let du: Bool = id == meg
            let hvem: String = du ? T("Du", "You") : (t.spiller(id)?.navn ?? "?")
            let terninger: [Int] = (x["t"]?.liste ?? []).map { Int($0.tall ?? 1) }
            let sum: Int = tall(x["sum"])
            let foer: Int = tall(x["for"])
            let etter: Int = tall(x["etter"])
            let utfall: String = x["utfall"]?.tekst ?? "vanlig"
            let slurker: Int = tall(x["slurker"])
            var tekst: String = hvem + T(" trillet ", " rolled ") + String(sum)
            if utfall == "sprekk" {
                tekst = hvem + T(" sprakk: ", " went bust: ") + String(foer) + " + " + String(sum) + " = " + String(etter) + " · " + (du ? T("drikk ", "drink ") : T("drikker ", "drinks ")) + String(slurker)
            } else if utfall == "blink" {
                tekst = hvem + T(" traff akkurat 21 · ", " hit exactly 21 · ") + (du ? T("del ut 3", "hand out 3") : T("deler ut 3", "hands out 3"))
            } else if utfall == "lykke" {
                tekst = T("Lykketall ", "Lucky ") + String(etter) + "! " + (du ? T("Alle de andre drikker 1", "Everyone else drinks 1") : T("Alle unntatt ", "Everyone but ") + hvem + T(" drikker 1", " drinks 1"))
            }
            sist = TjSist(id: id, terninger: terninger, sum: sum, foer: foer, etter: etter, utfall: utfall, slurker: slurker, tekst: tekst)
        }
        tavle = (s["tavle"]?.liste ?? []).map { x in
            let id: String = x["id"]?.tekst ?? ""
            return TjPlass(id: id, navn: id == meg ? T("Du", "You") : (x["navn"]?.tekst ?? "?"), png: figurPng(hoder, id), sprekk: tall(x["sprekk"]), blink: tall(x["blink"]), slurker: tall(x["slurker"]))
        }
        stua = T("Stua", "Lounge"); mer = T("Mer", "More")
    }
}

@MainActor
@Observable
final class TjModell: HarFigurer {
    var d: TjData? = nil
    let blokker = KortModell()
    private let kobling = LekKobling("tj")
    @ObservationIgnored private var sender = false
    /// Kastet lyden sist ble spilt for (nil = nettopp kommet inn: ingen lyd for det som alt har skjedd)
    @ObservationIgnored private var sistNr: Int? = nil
    @ObservationIgnored private var megId = ""
    @ObservationIgnored weak var nett: WKWebView? { didSet { blokker.nett = nett; kobling.nett = nett } }

    private let hvaNaa = HvaNaa("tjueen", igjen: ("Spill igjen", "Play again"), under: ("Like mange sprekker en gang til", "The same number of busts once more"))
    init() { kobling.endret = { [weak self] in self?.bygg() }; hvaNaa.blokker = blokker }

    func sett(_ dict: [String: Any]) {
        blokker.sett(["blokker": dict["slutt"] as? [[String: Any]] ?? [], "naa": dict["naa"] ?? 0])
        kobling.ta(dict) { _ in [] }
        bygg()
    }

    /// Leken er over på denne telefonen
    func slipp() { kobling.slipp(); hvaNaa.nullstill(); d = nil; sender = false; sistNr = nil }

    private func bygg() {
        hvaNaa.oppdater(koblet: kobling.direkte)
        guard let t = kobling.tilstand("tjueen") else { return }
        megId = t.meg ?? ""
        let ny = TjData(rom: t, hoder: kobling.hoder)
        // Lyd: bare det som gjelder deg, eller hele rommet (lykketall) – TV-en tar resten
        if let forrige = sistNr, ny.nr != forrige, let x = ny.sist {
            if x.utfall == "lykke" { Lyd.spill("lykketall") }
            else if x.id == megId, x.utfall == "sprekk" { Lyd.spill("sprekk"); Haptikk.melding(.error) }
            else if x.id == megId, x.utfall == "blink" { Lyd.spill("blink"); Haptikk.melding(.success) }
        }
        sistNr = ny.nr
        withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { d = ny }
    }

    func lengde(_ n: Int) { send(["handling": "tj-lengde", "antall": n], "tj-lengde") }
    func start() { send(["handling": "tj-start"], "tj-start", stil: .medium) }
    func hopp() { send(["handling": "tj-hopp"], "tj-hopp") }
    func trill(_ n: Int) {
        guard d?.min == true else { return }
        Lyd.spill("terning")
        send(["handling": "tj-trill", "n": n], "tj-trill", stil: .medium)
    }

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

struct TjueenSkjerm: View {
    var m: TjModell

    var body: some View {
        ZStack {
            papir.ignoresSafeArea()
            if let d = m.d {
                VStack(spacing: 0) {
                    Topplinje(tittel: tittel(d), chip: chip(d), uthevet: d.min, enLinje: true, stua: d.stua, mer: d.mer, trykk: { m.trykk($0) })
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            if d.fase == "ferdig" { slutt(d) }
                            else if d.fase == "klar" { klar(d) }
                            else { spill(d) }
                        }
                        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 24)
                    }
                }
            }
        }
        .foregroundColor(blekk)
    }

    private func T(_ d: TjData, _ no: String, _ eng: String) -> String { d.en ? eng : no }
    private func tittel(_ d: TjData) -> String {
        if d.fase == "spill" { return T(d, "21 med terninger · sprekk ", "21 with dice · bust ") + String(min(d.lengde, d.sprekk + 1)) + T(d, " av ", " of ") + String(d.lengde) }
        return T(d, "21 med terninger · ", "21 with dice · ") + String(d.lengde) + T(d, " sprekker", " busts")
    }
    private func chip(_ d: TjData) -> String {
        if d.fase == "ferdig" { return T(d, "Ferdig", "Done") }
        if d.fase == "klar" { return T(d, "Klar?", "Ready?") }
        return d.min ? T(d, "Din tur", "Your turn") : d.turNavn + T(d, " triller", " rolls")
    }

    // MARK: Før start

    @ViewBuilder private func klar(_ d: TjData) -> some View {
        HStack(spacing: 12) {
            Terning(n: 6, farge: Color.white, prikk: morkBlekk, strek: morkBlekk).frame(width: 72, height: 72)
            Terning(n: 5, farge: Color.white, prikk: morkBlekk, strek: morkBlekk).frame(width: 72, height: 72)
        }.padding(.vertical, 14)
        Text(T(d, "Tallet stiger mot 21. Treff akkurat og del ut 3. Går du over, drikker du det du gikk over.", "The number climbs towards 21. Hit it exactly and hand out 3. Go over and you drink what you went over by."))
            .font(.archivo(15, vekt: 700)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).opacity(0.75)
        if d.vert {
            HStack(spacing: 8) {
                lengdeKort(d, 5, T(d, "Kort", "Short"))
                lengdeKort(d, 10, T(d, "Vanlig", "Regular"))
            }
            let forst: String = d.tur.isEmpty ? "" : (d.folk.first { $0.id == d.tur }?.navn ?? d.turNavn)
            stor(T(d, "Start", "Start"), under: forst.isEmpty ? "" : forst + T(d, forst == "Du" ? " triller først" : " triller først", forst == "You" ? " roll first" : " rolls first"), farge: gul) { m.start() }
        } else {
            Text(d.vertNavn + T(d, " starter leken …", " starts the game …")).font(.archivo(15, vekt: 700)).opacity(0.7)
        }
    }

    private func lengdeKort(_ d: TjData, _ n: Int, _ navn: String) -> some View {
        let paa: Bool = d.lengde == n
        return Button(action: { m.lengde(n) }) {
            VStack(spacing: 2) {
                Text((String(n) + T(d, " sprekker", " busts")).uppercased()).font(.archivo(17, vekt: 900)).lineLimit(1).minimumScaleFactor(0.7)
                Text(navn).font(.archivo(11, vekt: 700)).lineLimit(1).opacity(0.75)
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 4).frame(maxWidth: .infinity).frame(height: 64)
            .background(RoundedRectangle(cornerRadius: 10).fill(paa ? gul : Color.white)).overlay(RoundedRectangle(cornerRadius: 10).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 10).fill(morkBlekk).offset(x: 3, y: 3))
        }.buttonStyle(.plain)
    }

    // MARK: Leken

    @ViewBuilder private func spill(_ d: TjData) -> some View {
        flate(d)
        if d.min {
            HStack(spacing: 10) {
                stor(T(d, "1 terning", "1 die"), under: T(d, "legger til 1–6", "adds 1–6"), farge: Color.white) { m.trill(1) }
                stor(T(d, "2 terninger", "2 dice"), under: T(d, "legger til 2–12", "adds 2–12"), farge: gul) { m.trill(2) }
            }
            if d.tall > 0 {
                let igjen: Int = 21 - d.tall
                Text(igjen <= 12 ? T(d, "Du trenger ", "You need ") + String(igjen) + T(d, " for å treffe 21", " to hit 21") : String(igjen) + T(d, " igjen til 21", " left to 21"))
                    .font(.archivo(13, vekt: 700)).opacity(0.7)
            }
        } else {
            Text(d.turNavn + T(d, " triller på sin telefon …", " rolls on their phone …")).font(.archivo(14, vekt: 700)).opacity(0.7)
        }
        kort(VStack(spacing: 0) {
            ForEach(d.folk) { f in
                HStack(spacing: 8) {
                    Figur(f.png, 32)
                    Text(f.navn).font(.archivo(15, vekt: 800)).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(f.status).font(.archivo(14, vekt: 900)).lineLimit(1).foregroundColor(f.tur ? rust : blekk).opacity(f.status == "–" ? 0.4 : 1)
                }
                .padding(.vertical, 7)
            }
        })
        if d.vert && !d.min {
            lenke(T(d, "Hopp over ", "Skip ") + d.turNavn) { m.hopp() }
        }
    }

    /// Tallet, stigen mot 21 og det siste kastet. Sprekk = oransje, akkurat 21 = gult, lykketall = mint.
    private func flate(_ d: TjData) -> some View {
        let utfall: String = d.sist?.utfall ?? ""
        let fersk: Bool = utfall == "sprekk" || utfall == "blink"
        let vist: Int = fersk ? (d.sist?.etter ?? d.tall) : d.tall
        let ny: Int = utfall == "sprekk" ? 0 : (d.sist?.sum ?? 0)
        let farget: Bool = fersk || utfall == "lykke"
        let bunn: Color = utfall == "sprekk" ? oransje : utfall == "blink" ? gul : utfall == "lykke" ? mint : kortFarge
        let tekst: Color = farget ? morkBlekk : blekk
        let fare: Bool = !farget && d.tall >= 15
        let under: String = utfall == "sprekk" ? T(d, "over 21", "over 21") : T(d, "av 21", "of 21")
        return VStack(spacing: 8) {
            Text(String(vist)).font(.archivo(112, vekt: 900)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                .foregroundColor(fare ? rust : tekst).contentTransition(.numericText()).frame(height: 104)
            Text(under.uppercased()).font(.archivo(12, vekt: 900)).opacity(0.65)
            stige(min(21, vist), ny, strek: tekst, blink: utfall == "blink")
            if let x = d.sist {
                HStack(spacing: 10) {
                    ForEach(Array(x.terninger.enumerated()), id: \.offset) { par in
                        if par.offset > 0 { Text("+").font(.archivo(24, vekt: 900)) }
                        Terning(n: par.element, farge: Color.white, prikk: morkBlekk, strek: morkBlekk).frame(width: 58, height: 58)
                    }
                }
                .padding(.top, 6)
                .id(d.nr).transition(.scale(scale: 0.6).combined(with: .opacity))
                Text(x.tekst).font(.archivo(15, vekt: 800)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                if fersk {
                    Text((d.min ? T(d, "Du starter", "You start") : d.turNavn + T(d, " starter", " starts")) + T(d, " på 0", " at 0")).font(.archivo(13, vekt: 700)).opacity(0.8)
                }
            } else {
                Text(T(d, "Første kast. Én eller to terninger?", "First roll. One die or two?")).font(.archivo(15, vekt: 800)).padding(.top, 6)
            }
        }
        .foregroundColor(tekst)
        .padding(.horizontal, 14).padding(.vertical, 14).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(bunn)).overlay(RoundedRectangle(cornerRadius: 14).stroke(tekst, lineWidth: 3))
        .background(RoundedRectangle(cornerRadius: 14).fill(tekst).offset(x: 4, y: 4))
    }

    /// 21 ruter: gule er tallet før kastet, oransje er det som nettopp kom til, den siste er målet
    private func stige(_ tall: Int, _ ny: Int, strek: Color, blink: Bool) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 2) {
                ForEach(1...21, id: \.self) { i in
                    let farge: Color = i <= tall - ny ? (blink ? oransje : gul) : i <= tall ? oransje : i == 21 ? mint : papir
                    RoundedRectangle(cornerRadius: 3).fill(farge).frame(height: 20).overlay(RoundedRectangle(cornerRadius: 3).stroke(strek, lineWidth: 1.5))
                }
            }
            HStack {
                Text("0"); Spacer(); Text("7"); Spacer(); Text("14"); Spacer(); Text("21")
            }
            .font(.archivo(11, vekt: 800)).opacity(0.65)
        }
    }

    // MARK: Til slutt

    @ViewBuilder private func slutt(_ d: TjData) -> some View {
        if let verst = d.tavle.first {
            VStack(spacing: 6) {
                Text(T(d, "Sprakk mest", "Most busts").uppercased()).font(.archivo(13, vekt: 900)).opacity(0.7)
                Figur(verst.png, 84)
                Text(verst.navn).font(.archivo(28, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                Text(String(verst.sprekk) + T(d, verst.sprekk == 1 ? " sprekk" : " sprekker", verst.sprekk == 1 ? " bust" : " busts") + " · " + String(verst.slurker) + T(d, verst.slurker == 1 ? " slurk" : " slurker", verst.slurker == 1 ? " sip" : " sips"))
                    .font(.archivo(14, vekt: 800))
            }
            .foregroundColor(morkBlekk).padding(.vertical, 16).frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(gul)).overlay(RoundedRectangle(cornerRadius: 14).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 14).fill(morkBlekk).offset(x: 4, y: 4))
        }
        if d.tavle.count > 1 {
            kort(VStack(spacing: 0) {
                ForEach(Array(d.tavle.dropFirst())) { p in
                    let blink: String = p.blink > 0 ? T(d, "traff 21 · ", "hit 21 · ") : ""
                    HStack(spacing: 8) {
                        Figur(p.png, 32)
                        Text(p.navn).font(.archivo(15, vekt: 800)).lineLimit(1)
                        Spacer(minLength: 6)
                        Text(blink + T(d, "sprakk ", "bust ") + String(p.sprekk)).font(.archivo(14, vekt: 900)).lineLimit(1)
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
    private func stor(_ tekst: String, under: String, farge: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text(tekst.uppercased()).font(.archivo(19, vekt: 900)).lineLimit(1).minimumScaleFactor(0.6)
                if !under.isEmpty { Text(under).font(.archivo(11, vekt: 700)).lineLimit(1).minimumScaleFactor(0.7).opacity(0.75) }
            }
            .foregroundColor(morkBlekk).padding(.horizontal, 10).frame(maxWidth: .infinity).frame(minHeight: 72)
            .background(RoundedRectangle(cornerRadius: 12).fill(farge)).overlay(RoundedRectangle(cornerRadius: 12).stroke(morkBlekk, lineWidth: 3))
            .background(RoundedRectangle(cornerRadius: 12).fill(morkBlekk).offset(x: 4, y: 4))
        }.buttonStyle(.plain)
    }
    private func lenke(_ tekst: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(tekst).font(.archivo(14, vekt: 800)).underline().opacity(0.75).padding(.vertical, 11).frame(maxWidth: .infinity)
        }.buttonStyle(.plain)
    }
}
