// LAGET AV scripts/bygg-figur.mjs – ikke rediger for hånd. Kilden er src/klient/stua.js.
enum HodeData {
    static let blekk: String = "#16120F"
    /// Håret bak hodet, på hodet og munnene: SVG-biter med {h} der hårfargen skal inn
    static let bak: [String: String] = [
        "lang": "<path d=\"M-24 18v-20a24 24 0 0 1 48 0v20h-8v-16q-16-6-32 0v16z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "krus": "<g fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\"><circle cx=\"-17\" cy=\"-13\" r=\"8\"/><circle cx=\"17\" cy=\"-13\" r=\"8\"/><circle cx=\"-7\" cy=\"-22\" r=\"8\"/><circle cx=\"7\" cy=\"-22\" r=\"8\"/><circle cx=\"0\" cy=\"-26\" r=\"7\"/></g>",
        "hestehale": "<path d=\"M18 -12q14 2 13 22q-8-5-11-14\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
    ]
    static let haar: [String: String] = [
        "kort": "<path d=\"M-22 -4a22 22 0 0 1 44 0q-6-9-14-9q-4 6-10 6q-6-7-12 0q-5-2-8 3z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "lang": "<path d=\"M-22 -4a22 22 0 0 1 44 0q-9-6-22-6t-22 6z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "lue": "<path d=\"M-22 -6a22 22 0 0 1 44 0z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/><rect x=\"-24\" y=\"-9\" width=\"48\" height=\"7\" rx=\"3.5\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\"/><circle cx=\"0\" cy=\"-30\" r=\"5\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\"/>",
        "krus": "<path d=\"M-22 -4a22 22 0 0 1 44 0q-9-6-22-6t-22 6z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "hestehale": "<path d=\"M-22 -4a22 22 0 0 1 44 0q-9-6-22-6t-22 6z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "bolle": "<circle cx=\"0\" cy=\"-25\" r=\"9\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\"/><path d=\"M-22 -4a22 22 0 0 1 44 0q-9-6-22-6t-22 6z\" fill=\"{h}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "snau": "",
    ]
    static let munn: [String: String] = [
        "smil": "<path d=\"M-5 15q5 4 10 0\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2.6\" stroke-linecap=\"round\"/>",
        "glis": "<path d=\"M-6 13h12q-1 7-6 7t-6-7z\" fill=\"#16120F\"/><path d=\"M-4 13h8v2h-8z\" fill=\"#FFF8EE\"/>",
        "o": "<ellipse cx=\"0\" cy=\"15\" rx=\"2.6\" ry=\"3\" fill=\"#16120F\"/>",
        "tunge": "<path d=\"M-5 14q5 4 10 0\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2.6\" stroke-linecap=\"round\"/><path d=\"M1 16q2 4 5 0\" fill=\"#FF5B1F\" stroke=\"#16120F\" stroke-width=\"2\"/>",
        "sur": "<path d=\"M-5 16q5-3 10 0\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2.6\" stroke-linecap=\"round\"/>",
        "flat": "<path d=\"M-5 15q5-2 10 0\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2.6\" stroke-linecap=\"round\"/>",
        "oi": "<ellipse cx=\"0\" cy=\"16\" rx=\"4.5\" ry=\"5.5\" fill=\"#16120F\"/><ellipse cx=\"0\" cy=\"18\" rx=\"2.5\" ry=\"2\" fill=\"#FF5B1F\"/>",
    ]
    static let alias: [String: String] = [
        "sidebena": "kort",
        "quiff": "kort",
        "hanekam": "kort",
        "midtskill": "kort",
        "undercut": "kort",
        "mullet": "lang",
        "pannelugg": "lang",
        "langrett": "lang",
        "fletter": "lang",
        "tuer": "bolle",
        "afro": "krus",
        "langkrus": "krus",
    ]
    /// Skuldrene per kropp («» = nøytral, jente, gutt) med {t} der fargen på overdelen skal inn; vipper (jente) og bryn (gutt)
    static let skuldre: [String: String] = [
        "": "<path d=\"M-27 50q1-26 27-26t27 26z\" fill=\"{t}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "jente": "<path d=\"M-22 50q0-25 22-25t22 25z\" fill=\"{t}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
        "gutt": "<path d=\"M-29 50v-12q0-13 13-14h32q13 1 13 14v12z\" fill=\"{t}\" stroke=\"#16120F\" stroke-width=\"3\" stroke-linejoin=\"round\"/>",
    ]
    static let vipper: String = "<path d=\"M-13 .4l-3.4-2M-11.4 -1.6l-2.2-3.2M13 .4l3.4-2M11.4 -1.6l2.2-3.2\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2\" stroke-linecap=\"round\"/>"
    static let bryn: String = "<path d=\"M-12.5 -6h8.5M4 -6h8.5\" fill=\"none\" stroke=\"#16120F\" stroke-width=\"2.6\" stroke-linecap=\"round\"/>"
    /// Frisyrene en jente eller gutt får uten eget valg (id-en velger blant de åtte)
    static let kroppHaar: [String: [String]] = ["jente": ["lang", "hestehale", "pannelugg", "langrett", "fletter", "bolle", "tuer", "langkrus"], "gutt": ["kort", "sidebena", "quiff", "undercut", "midtskill", "krus", "kort", "sidebena"]]
    static let topp: [String] = ["#FF5B1F", "#63E2A8", "#FFD23F", "#FF9CC2", "#FFF8EE", "#1C1B1F", "#5A8DEE"]
    static let hud: [String] = ["#F2C6A0", "#E9B48F", "#C98D63", "#8D5A3B", "#5E3A24"]
    static let haarfarge: [String] = ["#16120F", "#7A4A2A", "#FFD23F", "#FF5B1F", "#FF9CC2", "#63E2A8", "#E8C15C"]
    static let haartype: [String] = ["kort", "lang", "lue", "krus", "hestehale"]
    static let munntype: [String] = ["smil", "glis", "tunge", "o", "smil"]
    /// Frisyrene en spiller kan velge selv (pynt.haar)
    static let valg: Set<String> = ["kort", "midtskill", "undercut", "mullet", "lang", "lue", "krus", "hestehale", "bolle", "snau", "sidebena", "quiff", "hanekam", "pannelugg", "langrett", "fletter", "tuer", "afro", "langkrus"]
    /// id → «topp|hud|hår|frisyre|munn» slik nettsiden regner det ut
    static let prover: [String: String] = [
        "0": "#FF5B1F|#5E3A24|#63E2A8|kort|smil",
        "a": "#1C1B1F|#F2C6A0|#16120F|lang|smil",
        "Vert": "#1C1B1F|#F2C6A0|#E8C15C|lue|smil",
        "747210864d79": "#FFD23F|#5E3A24|#FF5B1F|lang|smil",
        "f4302b288e93": "#63E2A8|#F2C6A0|#16120F|kort|o",
        "æøå": "#FFF8EE|#C98D63|#FF9CC2|kort|tunge",
    ]
    /// «id|kropp» → frisyre
    static let kroppProver: [String: String] = [
        "a|jente": "hestehale",
        "a|gutt": "sidebena",
        "Vert|jente": "fletter",
        "Vert|gutt": "midtskill",
        "747210864d79|jente": "tuer",
        "747210864d79|gutt": "kort",
    ]
}
