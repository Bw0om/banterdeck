import UIKit
import JavaScriptCore

/// Én ting i rommet, ferdig til å tegnes: et møbel (som bilde, laget én gang) eller en figur (som tegneordre, ny hvert bilde).
/// `merke` sier hva det er når noen trykker på det: «i:3» (møbel nr. 3), «f:ida» (en figur), «dyr:0», «meg».
struct EtasjeDel {
    let merke: String
    let liste: SvgListe
    let bilde: UIImage?
    let rute: CGRect
}

/// Ett bilde av etasjen, slik kjernen regnet det ut
struct EtasjeBilde {
    var vb: CGSize = CGSize(width: 600, height: 500)
    var statisk: UIImage? = nil
    var flatt: UIImage? = nil
    var merke: SvgListe? = nil
    var skilt: SvgListe? = nil
    var deler: [EtasjeDel] = []
    var status: String = ""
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
    private var figurer: [String: SvgListe] = [:]
    private var statiskV: Int = -1
    private var flattV: Int = -1
    private var statisk: UIImage?
    private var flatt: UIImage?
    private var opptatt: Bool = false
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
    }

    /// Ett steg fram (kalles fra hovedtråden). Er kjernen ikke ferdig med forrige steg, hoppes dette over.
    @discardableResult
    func steg(_ ms: Double, ferdig: @escaping (EtasjeBilde) -> Void) -> Bool {
        if opptatt { return false }
        opptatt = true
        ko.async { [weak self] in
            let b: EtasjeBilde? = self?.lagBilde(ms)
            DispatchQueue.main.async {
                self?.opptatt = false
                if let b = b { ferdig(b) }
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

    private func lagBilde(_ ms: Double) -> EtasjeBilde? {
        let tekst: String = tekstFra("steg", [ms])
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
            flatt = SvgListe(tekstFra("lag", ["f"])).bilde(rute: helt, tetthet: tetthet)?.bilde
        }
        b.statisk = statisk
        b.flatt = flatt
        if let m = d["m"] as? String, !m.isEmpty { b.merke = SvgListe(m) }
        if let k = d["k"] as? String, !k.isEmpty { b.skilt = SvgListe(k) }

        var brukt: Set<Int> = []
        var nyeFigurer: [String: SvgListe] = [:]
        for rad in d["d"] as? [[Any]] ?? [] {
            guard rad.count == 3, let type = (rad[0] as? NSNumber)?.intValue, let merke = rad[2] as? String else { continue }
            if type == 0, let id = (rad[1] as? NSNumber)?.intValue {
                brukt.insert(id)
                if let f = faste[id] {
                    b.deler.append(EtasjeDel(merke: merke, liste: f.liste, bilde: f.bilde, rute: f.rute))
                } else {
                    let liste = SvgListe(tekstFra("svg", [id]))
                    let ferdig = liste.bilde(tetthet: tetthet)
                    let del = EtasjeDel(merke: merke, liste: liste, bilde: ferdig?.bilde, rute: ferdig?.rute ?? liste.ramme)
                    faste[id] = del
                    b.deler.append(del)
                }
            } else if let svg = rad[1] as? String {
                // En figur som står stille gir samme tekst som sist: da gjenbrukes tegneordrene
                let liste: SvgListe = figurer[svg] ?? SvgListe(svg)
                nyeFigurer[svg] = liste
                b.deler.append(EtasjeDel(merke: merke, liste: liste, bilde: nil, rute: liste.ramme))
            }
        }
        figurer = nyeFigurer
        if faste.count > 160 { faste = faste.filter { brukt.contains($0.key) } }

        b.status = d["st"] as? String ?? ""
        b.tittel = d["ti"] as? String ?? ""
        b.oppgang = (d["op"] as? NSNumber)?.boolValue ?? false
        b.kort = d["ko"] as? String ?? ""
        b.rom = d["rom"] as? String ?? ""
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

    /// En figur (SVG fra kjernen) som bilde til profilkortet
    static func figurbilde(_ svg: String) -> UIImage? {
        SvgListe(svg).bilde(rute: CGRect(x: -38, y: -132, width: 76, height: 146), tetthet: 3)?.bilde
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
                linje += "\(b.deler.count) deler, \(somBilde) som bilde, vegger \(b.statisk == nil ? "FEIL mangler" : "OK"), rom \(b.rom)"
                if b.deler.count < 5 { linje += " FEIL for få deler" }
            } else {
                linje += "FEIL ingen bilder"
            }
            if !m.feil.isEmpty { linje += " FEIL " + m.feil.prefix(3).joined(separator: "; ") }
            SjekkLogg.skriv(linje)
        }
    }
}
