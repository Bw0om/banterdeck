import UIKit
import JavaScriptCore

/// Én ting i rommet, ferdig til å vises: et møbel eller en figur som bilde. Bildet lages én gang per utseende (`id`) –
/// står tingen stille, er det samme bilde som sist, og skjermen trenger ikke tegne noe nytt.
/// `merke` sier hva det er når noen trykker på det: «i:3» (møbel nr. 3), «f:ida» (en figur), «dyr:0», «meg».
struct EtasjeDel {
    let id: Int
    let merke: String
    let liste: SvgListe
    let bilde: UIImage?
    let rute: CGRect
    /// Figurer og dyr: bildet er tegnet uten plassen, og flyttes hit. Samme bilde brukes da om igjen uansett hvor de står eller går.
    var flytt: CGPoint = .zero
}

/// Et lag som ligger over eller under tingene (markeringen på gulvet, snakkebobler og navn)
struct EtasjeLag {
    let bilde: UIImage
    let rute: CGRect
}

/// Et plagg i garderoben: figuren din med plagget på
struct EtasjePlagg: Identifiable {
    let id: String, navn: String, under: String
    let sjelden: Int
    let paa: Bool
    let bilde: UIImage?
}

/// Garderoben slik kjernen har satt den opp: fanene, plaggene i fanen, fargene og det du prøver uten å eie
struct EtasjeGarderobe {
    var fane: String = "haar"
    var faner: [EtasjeValg] = []
    var kort: [EtasjePlagg] = []
    var note: String = ""
    var fargenavn: String = ""
    var farger: [String] = []
    var farge: String = ""
    /// Det du har på nå, som «Hår: Kort»
    var paa: [String] = []
    var kjop: [String] = []
    var sum: Int = 0
    var laast: [String] = []
    var saldo: Int = 0
    var figur: UIImage? = nil
}

/// Ett bilde av etasjen, slik kjernen regnet det ut
struct EtasjeBilde {
    var vb: CGSize = CGSize(width: 600, height: 500)
    var statisk: UIImage? = nil
    var flatt: UIImage? = nil
    var merke: EtasjeLag? = nil
    var skilt: EtasjeLag? = nil
    /// Der figuren din står (i bildets punkter), så flata kan følge den når rommet er zoomet inn
    var meg: CGPoint? = nil
    /// Du er i din egen leilighet
    var mitt: Bool = true
    /// Noen går, eller en figur ser annerledes ut enn i forrige bilde: da tegnes det ofte. Ellers sjelden.
    var rorer: Bool = false
    /// Noe går i løkka (møbler som rører seg, dans, spilling): da tegnes det 24 ganger i sekundet, med ferdige bilder
    var anim: Bool = false
    var deler: [EtasjeDel] = []
    var status: String = ""
    /// Lydene kjernen ba om siden forrige bilde (kjøp, sett ned, bytt …)
    var lyder: [String] = []
    var tittel: String = ""
    var oppgang: Bool = false
    var kort: String = ""
    var rom: String = ""
    var liker: Int = 0
    var likt: Bool = false
    var gave: String = ""
    var innred: Bool = false
    /// Tilbudet i et bytte som pågår (tom tekst når ingen bytter). Endres teksten, er tilbudet endret.
    var bytte: String = ""
    var saldo: Int = 0
    var valgt: EtasjeValgt? = nil
    var prover: Int = 0
    var proveSum: Int = 0
}

/// Det som er valgt mens du innreder: en vare fra katalogen (`vare`), et møbel i rommet (`ting`) eller noe på veggen (`vegg`)
struct EtasjeValgt: Equatable {
    var type: String
    var navn: String
    var hint: String
    var prove: Bool
    var pris: Int
}

/// Kjører etasje-kjernen (Etasje/motor.js, laget av scripts/bygg-etasje.mjs) i JavaScriptCore – uten nettside og uten
/// nettvisning. Kjernen holder rommet, gangen, sittingen, dyrene og praten og sier hva som skal tegnes; appen tegner
/// (SvgListe) og sender trykkene inn. Alt går på en egen kø, så skjermen aldri venter på kjernen.
final class EtasjeMotor {
    private let ko = DispatchQueue(label: "no.mittvors.etasje", qos: .userInitiated)
    private var app: JSValue?
    private var kontekst: JSContext?
    private var faste: [Int: EtasjeDel] = [:]
    private var forrigeFigurer: [Int] = []
    private var forrigeDyr: [Int] = []
    private var merkeTekst: String = ""
    private var merkeLag: EtasjeLag?
    private var skiltTekst: String = ""
    private var skiltLag: EtasjeLag?
    private var plaggbilder: [String: UIImage] = [:]
    private static var lagringsfil: URL? {
        guard let mappe = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return nil }
        return mappe.appendingPathComponent("leilighet.json")
    }
    private var statiskV: Int = -1
    private var flattV: Int = -1
    private var statisk: UIImage?
    private var flatt: UIImage?
    private var opptatt: Bool = false
    /// Det kjernen svarte forrige steg (bare på køen `ko`)
    private var sistSteg: String = ""
    private var feil: [String] = []
    /// Punkter per SVG-enhet i de ferdige bildene
    private let tetthet: CGFloat = 2

    init() {
        ko.async { [weak self] in self?.last() }
    }

    private func last() {
        guard let url = Bundle.main.url(forResource: "motor", withExtension: "js", subdirectory: "Etasje"),
              let kode = try? String(contentsOf: url, encoding: .utf8), let c = JSContext() else {
            feil.append("fant ikke Etasje/motor.js")
            return
        }
        c.exceptionHandler = { [weak self] _, unntak in
            let tekst: String = unntak?.toString() ?? "ukjent feil"
            self?.feil.append(tekst)
        }
        c.evaluateScript(kode, withSourceURL: url)
        let a: JSValue = c.objectForKeyedSubscript("APP")
        if a.isUndefined || a.isNull {
            feil.append("APP mangler i motor.js")
            return
        }
        kontekst = c
        app = a
        // Det som er ditt (figuren, klærne, møblene, Sekken, vorskronene) ligger på telefonen fra sist
        if let fil = Self.lagringsfil, let lagret = try? String(contentsOf: fil, encoding: .utf8), !lagret.isEmpty {
            a.invokeMethod("last", withArguments: [lagret])
        }
    }

    /// Skriver det som er ditt til telefonen. Rommene ligger ennå ikke på serveren, så dette er det som overlever en omstart.
    /// `svar` får det samme som ble skrevet (på hovedtråden), så det kan sendes til serveren.
    func lagre(svar: ((String) -> Void)? = nil) {
        ko.async { [weak self] in
            guard let tekst = self?.tekstFra("lagre", []), tekst.count > 20, let fil = Self.lagringsfil else { return }
            try? tekst.write(to: fil, atomically: true, encoding: .utf8)
            if let svar = svar { DispatchQueue.main.async { svar(tekst) } }
        }
    }

    /// Ett steg fram (kalles fra hovedtråden). Er kjernen ikke ferdig med forrige steg, hoppes dette over.
    /// `ferdig` får nil når bildet er akkurat det samme som sist: da er det ingenting å tegne, og klokka kan gå saktere.
    @discardableResult
    func steg(_ ms: Double, ferdig: @escaping (EtasjeBilde?) -> Void) -> Bool {
        if opptatt { return false }
        opptatt = true
        ko.async { [weak self] in
            let b: EtasjeBilde? = self?.lagBilde(ms, bareNytt: true)
            DispatchQueue.main.async {
                self?.opptatt = false
                ferdig(b)
            }
        }
        return true
    }

    /// Kall en av dørene i `APP` (trykk, klikk, etasjer, kort …). Svaret kommer på hovedtråden.
    func kall(_ metode: String, _ arg: [Any] = [], svar: ((String) -> Void)? = nil) {
        ko.async { [weak self] in
            guard let app = self?.app else { return }
            let v: JSValue = app.invokeMethod(metode, withArguments: arg)
            let tekst: String = v.isString ? v.toString() : ""
            if let svar = svar { DispatchQueue.main.async { svar(tekst) } }
        }
    }

    private func tekstFra(_ metode: String, _ arg: [Any]) -> String {
        guard let app = app else { return "" }
        let v: JSValue = app.invokeMethod(metode, withArguments: arg)
        return v.isString ? v.toString() : ""
    }

    /// Ferdige bilder huskes så lenge de får plass (rundt 80 MB), så en løkke som går rundt igjen ikke tegnes på nytt.
    /// Blir det for mye, kastes de som er brukt minst nylig – aldri noe som står på skjermen nå.
    private var sistBrukt: [Int: Int] = [:]
    private var storrelse: [Int: Int] = [:]
    private var sumByte: Int = 0
    private var flattHusk: [String: UIImage] = [:]
    private var tellBilde: Int = 0
    private static let maksByte: Int = 80 * 1024 * 1024

    private static func byte(_ bilde: UIImage?) -> Int {
        guard let cg = bilde?.cgImage else { return 256 }
        return cg.bytesPerRow * cg.height + 256
    }

    private func ryddFaste(_ brukt: Set<Int>) {
        if sumByte <= Self.maksByte && faste.count <= 3000 { return }
        let gamle: [Int] = faste.keys.filter { !brukt.contains($0) }.sorted { (sistBrukt[$0] ?? 0) < (sistBrukt[$1] ?? 0) }
        for id in gamle {
            if sumByte <= Self.maksByte * 3 / 4 && faste.count <= 2200 { break }
            faste.removeValue(forKey: id)
            sumByte -= storrelse.removeValue(forKey: id) ?? 0
            sistBrukt.removeValue(forKey: id)
        }
    }

    private func lagBilde(_ ms: Double, bareNytt: Bool = false) -> EtasjeBilde? {
        let tekst: String = tekstFra("steg", [ms])
        if bareNytt {
            if tekst == sistSteg { return nil }
            sistSteg = tekst
        }
        guard let data = tekst.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        var b = EtasjeBilde()
        if let vb = d["vb"] as? [NSNumber], vb.count == 2 { b.vb = CGSize(width: vb[0].doubleValue, height: vb[1].doubleValue) }
        let helt = CGRect(origin: .zero, size: b.vb)
        let sv: Int = (d["s"] as? NSNumber)?.intValue ?? 0
        if sv != statiskV {
            statiskV = sv
            statisk = SvgListe(tekstFra("lag", ["s"])).bilde(rute: helt, tetthet: tetthet)?.bilde
        }
        let fv: Int = (d["f"] as? NSNumber)?.intValue ?? 0
        if fv != flattV {
            flattV = fv
            // Diskogulvet skifter farge i ring: de siste gulvene huskes, så samme gulv ikke tegnes på nytt
            let tekst: String = tekstFra("lag", ["f"])
            let nokkel: String = "\(Int(helt.width))x\(Int(helt.height))|" + tekst
            if let kjent = flattHusk[nokkel] {
                flatt = kjent
            } else {
                flatt = SvgListe(tekst).bilde(rute: helt, tetthet: tetthet)?.bilde
                if flattHusk.count >= 8 { flattHusk.removeAll() }
                if let f = flatt { flattHusk[nokkel] = f }
            }
        }
        b.statisk = statisk
        b.flatt = flatt
        // Markeringen og skiltene (snakkebobler, navn) lages på nytt bare når de er endret
        let m: String = d["m"] as? String ?? ""
        if m != merkeTekst { merkeTekst = m; merkeLag = Self.lag(m) }
        let k: String = d["k"] as? String ?? ""
        if k != skiltTekst { skiltTekst = k; skiltLag = Self.lag(k) }
        b.merke = merkeLag
        b.skilt = skiltLag
        if let me = d["me"] as? [NSNumber], me.count == 2 { b.meg = CGPoint(x: me[0].doubleValue, y: me[1].doubleValue) }

        var brukt: Set<Int> = []
        var figurer: [Int] = []
        var dyr: [Int] = []
        for rad in d["d"] as? [[Any]] ?? [] {
            guard rad.count >= 3, let type = (rad[0] as? NSNumber)?.intValue, let id = (rad[1] as? NSNumber)?.intValue, let merke = rad[2] as? String else { continue }
            brukt.insert(id)
            if type == 1 { if merke.hasPrefix("dyr:") { dyr.append(id) } else { figurer.append(id) } }
            sistBrukt[id] = tellBilde
            // Plassen kommer for seg (fjerde og femte tall) når bildet er tegnet uten den
            var flytt: CGPoint = .zero
            if rad.count >= 5, let fx = (rad[3] as? NSNumber)?.doubleValue, let fy = (rad[4] as? NSNumber)?.doubleValue { flytt = CGPoint(x: fx, y: fy) }
            if let f = faste[id] {
                b.deler.append(f.merke == merke && flytt == .zero ? f : EtasjeDel(id: id, merke: merke, liste: f.liste, bilde: f.bilde, rute: f.rute.offsetBy(dx: flytt.x, dy: flytt.y), flytt: flytt))
            } else {
                let liste = SvgListe(tekstFra("svg", [id]))
                let ferdig = liste.bilde(tetthet: tetthet)
                let del = EtasjeDel(id: id, merke: merke, liste: liste, bilde: ferdig?.bilde, rute: ferdig?.rute ?? liste.ramme)
                faste[id] = del
                let n: Int = Self.byte(del.bilde)
                storrelse[id] = n
                sumByte += n
                b.deler.append(flytt == .zero ? del : EtasjeDel(id: id, merke: merke, liste: liste, bilde: del.bilde, rute: del.rute.offsetBy(dx: flytt.x, dy: flytt.y), flytt: flytt))
            }
        }
        tellBilde += 1
        // a: 1 = noe går i løkka (dans, møbler som rører seg), 2 = bare et kjæledyr som står og puster
        let lokke: Int = (d["a"] as? NSNumber)?.intValue ?? 0
        b.anim = lokke == 1
        // Bytter en figur bilde fordi den danser i løkka, er det ikke «rører seg»: da holder løkkas 24 bilder i sekundet.
        // Et dyr som puster har under 8 bilder i sekundet, og da holder klokkas vanlige 10 – men en figur som bytter
        // bilde ved siden av dyret (hopper ned i en sofa) skal fortsatt gå mykt.
        b.rorer = (d["g"] as? NSNumber)?.intValue == 1 || (lokke != 1 && figurer != forrigeFigurer) || (lokke == 0 && dyr != forrigeDyr)
        forrigeFigurer = figurer
        forrigeDyr = dyr
        ryddFaste(brukt)

        b.status = d["st"] as? String ?? ""
        b.lyder = d["ly"] as? [String] ?? []
        b.tittel = d["ti"] as? String ?? ""
        b.oppgang = (d["op"] as? NSNumber)?.boolValue ?? false
        b.kort = d["ko"] as? String ?? ""
        b.rom = d["rom"] as? String ?? ""
        b.mitt = (d["mitt"] as? NSNumber)?.intValue != 0
        b.gave = d["gave"] as? String ?? ""
        b.innred = (d["inn"] as? NSNumber)?.intValue == 1
        b.bytte = d["by"] as? String ?? ""
        b.saldo = (d["saldo"] as? NSNumber)?.intValue ?? 0
        if let v = d["v"] as? [String: Any], let type = v["t"] as? String {
            b.valgt = EtasjeValgt(type: type, navn: v["navn"] as? String ?? "", hint: v["hint"] as? String ?? "",
                                  prove: (v["prove"] as? NSNumber)?.intValue == 1, pris: (v["pris"] as? NSNumber)?.intValue ?? 0)
        }
        if let pr = d["pr"] as? [NSNumber], pr.count == 2 {
            b.prover = pr[0].intValue
            b.proveSum = pr[1].intValue
        }
        if let lik = d["lik"] as? [NSNumber], lik.count == 2 {
            b.liker = lik[0].intValue
            b.likt = lik[1].intValue == 1
        }
        return b
    }

    /// Det lille bildet av en vare i katalogen. Svaret kommer på hovedtråden.
    func mini(_ id: String, svar: @escaping (UIImage?) -> Void) {
        ko.async { [weak self] in
            var ut: UIImage? = nil
            let tekst: String = self?.tekstFra("mini", [id]) ?? ""
            if let data = tekst.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               let vb = d["vb"] as? [NSNumber], vb.count == 4, let svg = d["svg"] as? String {
                let rute = CGRect(x: vb[0].doubleValue, y: vb[1].doubleValue, width: vb[2].doubleValue, height: vb[3].doubleValue)
                ut = SvgListe(svg).bilde(rute: rute, tetthet: 2)?.bilde
            }
            DispatchQueue.main.async { svar(ut) }
        }
    }

    private static func lag(_ svg: String) -> EtasjeLag? {
        if svg.isEmpty { return nil }
        let liste = SvgListe(svg)
        guard let ferdig = liste.bilde(rute: liste.ramme.insetBy(dx: -8, dy: -8), tetthet: 2) else { return nil }
        return EtasjeLag(bilde: ferdig.bilde, rute: ferdig.rute)
    }

    /// Garderoben. `valg` er et trykk som skal gjøres først (bytte plagg, farge, kjøpe …). Svaret kommer på hovedtråden.
    func garderobe(fane: String, valg: [String: Any]?, svar: @escaping (EtasjeGarderobe) -> Void) {
        ko.async { [weak self] in
            guard let s = self else { return }
            if let valg = valg { _ = s.tekstFra("gardValg", [valg]) }
            let tekst: String = s.tekstFra("garderobe", [fane])
            var g = EtasjeGarderobe()
            // Svarer alltid, også når noe gikk galt: arket skal aldri bli stående og laste
            guard let data = tekst.data(using: .utf8), let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                DispatchQueue.main.async { svar(g) }
                return
            }
            g.fane = d["fane"] as? String ?? fane
            for p in d["faner"] as? [[String]] ?? [] where p.count == 2 { g.faner.append(EtasjeValg(id: p[0], navn: p[1])) }
            var rute = CGRect(x: -36, y: -128, width: 72, height: 140)
            if let vb = d["vb"] as? [NSNumber], vb.count == 4 { rute = CGRect(x: vb[0].doubleValue, y: vb[1].doubleValue, width: vb[2].doubleValue, height: vb[3].doubleValue) }
            if s.plaggbilder.count > 240 { s.plaggbilder.removeAll() }
            for k in d["kort"] as? [[String: Any]] ?? [] {
                guard let id = k["id"] as? String else { continue }
                let svg: String = k["svg"] as? String ?? ""
                let nokkel: String = "\(rute.minY)|\(rute.height)|" + svg
                var bilde: UIImage? = s.plaggbilder[nokkel]
                if bilde == nil {
                    bilde = SvgListe(svg).bilde(rute: rute, tetthet: 4)?.bilde
                    s.plaggbilder[nokkel] = bilde
                }
                g.kort.append(EtasjePlagg(id: id, navn: k["navn"] as? String ?? id, under: k["under"] as? String ?? "", sjelden: (k["sj"] as? NSNumber)?.intValue ?? 0,
                                          paa: (k["paa"] as? NSNumber)?.intValue == 1, bilde: bilde))
            }
            g.note = d["note"] as? String ?? ""
            if let f = d["farger"] as? [String: Any] {
                g.fargenavn = f["navn"] as? String ?? ""
                g.farger = f["liste"] as? [String] ?? []
                g.farge = f["valgt"] as? String ?? ""
            }
            for p in d["paa"] as? [[String: Any]] ?? [] {
                g.paa.append((p["hva"] as? String ?? "") + ": " + (p["navn"] as? String ?? ""))
            }
            g.kjop = d["kjop"] as? [String] ?? []
            g.sum = (d["sum"] as? NSNumber)?.intValue ?? 0
            g.laast = d["laast"] as? [String] ?? []
            g.saldo = (d["saldo"] as? NSNumber)?.intValue ?? 0
            g.figur = Self.figurbilde(d["figur"] as? String ?? "")
            DispatchQueue.main.async { svar(g) }
        }
    }

    /// Figuren din slik den ser ut nå. Svaret kommer på hovedtråden.
    func figur(svar: @escaping (UIImage?) -> Void) {
        ko.async { [weak self] in
            let bilde: UIImage? = Self.figurbilde(self?.tekstFra("figur", []) ?? "")
            DispatchQueue.main.async { svar(bilde) }
        }
    }

    /// Hode og overkropp av en spiller som PNG, til lobbyen og spillene. `fig`: figuren rommet sendte (JSON), eller ""
    /// – da tegner kjernen en fast figur ut fra `nokkel`. `uttrykk`: "", "oi" eller "flat". Venter på kjernen (noen få
    /// millisekunder; første gang til den er lest inn), for skjermene bygger hodene sine i ett tak. nil = kjernen svarte ikke.
    func portrett(fig: String, nokkel: String, uttrykk: String, bredde: CGFloat, pynt: String = "") -> Data? {
        ko.sync { () -> Data? in
            // pynt: gjestens egne valg fra nettsiden (hår, hud, farger) – brukes bare når det ikke finnes en lagret figur
            let svg: String = self.tekstFra("portrett", [fig, nokkel, uttrykk, pynt])
            if svg.isEmpty { return nil }
            let rute = CGRect(x: -28, y: -118, width: 60, height: 92)
            return SvgListe(svg).bilde(rute: rute, tetthet: max(1, bredde * 2 / rute.width))?.bilde.pngData()
        }
    }

    /// En av de faste figurene (DEMOFOLK) i en positur, til «Se en runde» i lekvelgeren. `pose`: JSON som { "h": -90 } eller "".
    /// Venter på kjernen, som portrett. nil = kjernen svarte ikke.
    func demo(_ navn: String, r: Int, pose: String) -> UIImage? {
        ko.sync { () -> UIImage? in
            let svg: String = self.tekstFra("demo", [navn, r, pose])
            if svg.isEmpty { return nil }
            return SvgListe(svg).bilde(rute: CGRect(x: -40, y: -108, width: 80, height: 112), tetthet: 3)?.bilde
        }
    }

    /// En figur (SVG fra kjernen) som bilde til profilkortet
    static func figurbilde(_ svg: String) -> UIImage? {
        SvgListe(svg).bilde(rute: CGRect(x: -38, y: -132, width: 76, height: 146), tetthet: 4)?.bilde
    }

    /// Simulator-sjekken: starter kjernen, og kommer det møbler og figurer ut som kan tegnes?
    static func selvtest() {
        guard SjekkLogg.paa else { return }
        let m = EtasjeMotor()
        m.ko.async {
            var siste: EtasjeBilde? = nil
            for _ in 0..<20 { siste = m.lagBilde(33) }
            var linje: String = "etasje: "
            if let b = siste {
                let somBilde: Int = b.deler.filter { $0.bilde != nil }.count
                linje += "\(b.deler.count) deler, \(somBilde) som bilde, vegger \(b.statisk == nil ? "FEIL mangler" : "OK"), rom \(b.rom), hjemme \(b.mitt)"
                if b.deler.count < 5 { linje += " FEIL for få deler" }
            } else {
                linje += "FEIL ingen bilder"
            }
            if !m.feil.isEmpty { linje += " FEIL " + m.feil.prefix(3).joined(separator: "; ") }
            SjekkLogg.skriv(linje)
        }
    }
}
