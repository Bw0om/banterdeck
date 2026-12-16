import UIKit

/// Lekene appen har med seg: lista, lekesidene og bildene (mappa Leker i app-pakken – leker.json og PNG-er, laget av scripts/bygg-leker.mjs).
/// Leker-fanen leser herfra, så lista og lekesidene vises med en gang – uten å vente på nettsiden.
enum LekeData {
    private static let alt: [String: Any] = {
        guard let url: URL = Bundle.main.url(forResource: "leker", withExtension: "json", subdirectory: "Leker"),
              let data: Data = try? Data(contentsOf: url),
              let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
        return d
    }()

    /// Fila er med i app-pakken (ellers faller Leker-fanen tilbake til det nettsiden sender)
    static var finnes: Bool { !alt.isEmpty }

    private static func paa(_ lang: String) -> [String: Any] {
        (alt[lang] as? [String: Any]) ?? (alt["no"] as? [String: Any]) ?? [:]
    }

    /// Det LekerModell.sett venter: tekstene og lista (bildene som navn i «bilde»)
    static func liste(_ lang: String) -> [String: Any] {
        let d: [String: Any] = paa(lang)
        var ut: [String: Any] = [:]
        if let t = d["tekst"] { ut["tekst"] = t }
        if let l = d["leker"] { ut["leker"] = l }
        return ut
    }

    /// Det LekesideModell.sett venter for én lek – nil om leken ikke har en side i appen (den har egen side på nettet)
    static func side(_ slug: String, lang: String) -> [String: Any]? {
        guard !slug.isEmpty, let sider = paa(lang)["sider"] as? [String: Any] else { return nil }
        return sider[slug] as? [String: Any]
    }

    /// Leken en adresse i Leker-fanen hører til («/no/drinking-games/gris/» → «gris») – nil om adressen ikke er en lekeside appen har
    static func slug(forSti sti: String, lang: String) -> String? {
        let s: String = rens(sti)
        guard let sider = paa(lang)["sider"] as? [String: Any] else { return nil }
        for (slug, v) in sider {
            if let d = v as? [String: Any], let href = d["href"] as? String, rens(href) == s { return slug }
        }
        return nil
    }

    /// Adressen uten «index.html» og skråstrek til slutt, så sider i app-pakken og lenker kan sammenlignes
    static func rens(_ sti: String) -> String {
        var s: String = sti
        if let q = s.firstIndex(where: { $0 == "?" || $0 == "#" }) { s = String(s[..<q]) }
        if s.hasSuffix("index.html") { s.removeLast("index.html".count) }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    // MARK: Lekene i rommet (lekvelgeren i festen)
    /// Rommets lek-id → lekesiden den hører til (romlenke.ts). De fleste heter det samme.
    private static let romSlug: [String: String] = ["skal": "skal-refleksen", "overunder": "over-eller-under", "dealer": "fuck-the-dealer", "quiz": "kategorier", "gjettaret": "gjett-aret", "powerhour": "power-hour", "tjueen": "21-med-terninger"]
    private static func romLek(_ id: String) -> [String: Any]? {
        let slug: String = romSlug[id] ?? id
        let liste = (paa("no")["leker"] as? [[String: Any]]) ?? []
        return liste.first { ($0["slug"] as? String) == slug }
    }
    /// Symbolet til en lek i rommet (scripts/lekesymboler.mjs, tegnet i 3x)
    static func romSymbol(_ id: String) -> UIImage? { bilde("symbol-" + id, skala: 3) }
    /// «3+» – hvor mange leken trenger
    static func romSpillere(_ id: String) -> String { (romLek(id)?["pl"] as? String) ?? (id == "quiz" ? "3+" : "2+") }
    static func romMin(_ id: String) -> Int { (romLek(id)?["min"] as? Int) ?? (id == "quiz" ? 3 : 2) }
    /// Navnet på en lek ut fra id-en (statistikken har bare id-er): lekelista i app-pakken, så sofa-lekene.
    /// En id appen ikke kjenner navnet på, kommer tilbake som den er.
    static func romNavn(_ id: String, lang: String) -> String {
        if id == "egen-kortstokk" { return lang == "en" ? "Own deck" : "Egen kortstokk" }
        let slug: String = romSlug[id] ?? id
        for sprak in [lang, "no"] {
            let liste: [[String: Any]] = (paa(sprak)["leker"] as? [[String: Any]]) ?? []
            if let navn = liste.first(where: { ($0["slug"] as? String) == slug })?["navn"] as? String, !navn.isEmpty { return navn }
        }
        return EnData.lekInfo(id, en: lang == "en")?.navn ?? id
    }

    // MARK: Bildene
    private static let buffer: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.countLimit = 120; return c }()
    static func bilde(_ navn: String?, skala: CGFloat = 2) -> UIImage? {
        guard let n: String = navn, !n.isEmpty else { return nil }
        if let b = buffer.object(forKey: n as NSString) { return b }
        guard let url: URL = Bundle.main.url(forResource: n, withExtension: "png", subdirectory: "Leker"),
              let data: Data = try? Data(contentsOf: url), let img = UIImage(data: data, scale: skala) else { return nil }
        buffer.setObject(img, forKey: n as NSString)
        return img
    }

    // MARK: Det telefonen husker (før lå dette bare hos nettsiden: la_age_ok og bd_alkoholfri)
    static var alderOk: Bool {
        get { UserDefaults.standard.bool(forKey: "mv_alder_ok") }
        set { UserDefaults.standard.set(newValue, forKey: "mv_alder_ok") }
    }
    /// nil = ikke valgt i appen ennå (da gjelder det nettsiden husker, første gang)
    static var alkfriValgt: Bool? { UserDefaults.standard.object(forKey: "mv_alkfri") as? Bool }
    static var alkfri: Bool {
        get { alkfriValgt ?? false }
        set { UserDefaults.standard.set(newValue, forKey: "mv_alkfri") }
    }
}
