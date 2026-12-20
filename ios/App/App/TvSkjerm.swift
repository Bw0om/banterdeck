import UIKit
import WebKit
import Capacitor

/// TV-en via AirPlay: når telefonen speiles, tar appen over TV-en og viser storskjermen (mittvors.no/no/tv) der,
/// mens telefonen beholder sin egen visning. Appen sier hvilken adresse TV-en skal vise (RomStyring.tvSjekk).
final class TvSkjerm {
    static let delt = TvSkjerm()
    var url: URL? { didSet { last() } }
    private(set) var vindu: UIWindow?
    private weak var nett: WKWebView?
    var koblet: Bool { vindu != nil }
    var vedEndring: ((Bool) -> Void)?
    /// Appen selv (RomStyring) får vite at TV-en kom eller gikk
    var vedKobling: ((Bool) -> Void)?
    /// iOS 27: appen får TV-skjermen bare så lenge denne registreringen holdes
    private var registrering: Any?

    /// Fra iOS 27 må appen be om den eksterne skjermen selv, ellers speiles bare telefonen. Eldre iOS kobler den til av seg selv.
    func registrer(paa vc: UIViewController) {
        if #available(iOS 27.0, *) {
            guard registrering == nil else { return }
            let k = UISceneConfiguration(name: "TV", sessionRole: .windowExternalDisplayNonInteractive)
            k.delegateClass = TvSceneDelegate.self
            registrering = vc.registerSceneAccessory(UISceneAccessory.externalNonInteractive(sceneConfiguration: k))
        }
    }

    func kobleTil(_ scene: UIWindowScene) {
        let v = UIWindow(windowScene: scene)
        let vc = UIViewController()
        vc.view.backgroundColor = UIColor(red: 1, green: 0.973, blue: 0.933, alpha: 1)
        let k = WKWebViewConfiguration()
        k.allowsInlineMediaPlayback = true
        k.mediaTypesRequiringUserActionForPlayback = []   // lyden fra storskjermen skal gå uten at noen trykker på TV-en
        let w = WKWebView(frame: vc.view.bounds, configuration: k)
        w.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        w.isOpaque = false
        w.backgroundColor = vc.view.backgroundColor
        vc.view.addSubview(w)
        v.rootViewController = vc
        v.isHidden = false
        vindu = v
        nett = w
        last()
        vedEndring?(true)
        vedKobling?(true)
    }

    func kobleFra() {
        vindu?.isHidden = true
        vindu = nil
        nett = nil
        vedEndring?(false)
        vedKobling?(false)
    }

    private func last() {
        guard let w = nett else { return }
        if let u = url {
            if w.url != u { w.load(URLRequest(url: u)) }
        } else {
            w.loadHTMLString(ventHtml, baseURL: nil)
        }
    }

    // Vises på TV-en til rommet har en storskjerm-lenke
    private var ventHtml: String { "<!doctype html><meta charset=\"utf-8\"><body style=\"margin:0;height:100vh;display:grid;place-items:center;background:#FFF8EE;font-family:-apple-system,sans-serif;font-size:6vh;font-weight:900;color:#16120F\"><div style=\"text-align:center\"><span style=\"background:#FFD23F;border:.4vh solid #16120F;border-radius:2vh;padding:1vh 3vh;box-shadow:.8vh .8vh 0 #16120F\">mittvors</span><p style=\"font-size:4vh;font-weight:700;margin:5vh 0 0\">" + (UserDefaults.standard.string(forKey: "mv_spraak") == "en" ? "Create a room on your phone" : "Lag et rom på telefonen") + "</p></div></body>" }
}

/// Scenen for den eksterne skjermen (AirPlay eller HDMI)
class TvSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        TvSkjerm.delt.kobleTil(ws)
        window = TvSkjerm.delt.vindu
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        TvSkjerm.delt.kobleFra()
    }
}

/// Capacitor-plugin: nettsiden styrer TV-en. Skjerm.vis({url}), Skjerm.skjul(), Skjerm.status() → {koblet}; hendelsen «koblet».
@objc(SkjermPlugin)
public class SkjermPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "SkjermPlugin"
    public let jsName = "Skjerm"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "vis", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "skjul", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "status", returnType: CAPPluginReturnPromise)
    ]

    public override func load() {
        TvSkjerm.delt.vedEndring = { [weak self] k in
            self?.notifyListeners("koblet", data: ["koblet": k])
        }
    }

    @objc func vis(_ call: CAPPluginCall) {
        guard let s = call.getString("url"), let u = URL(string: s) else { call.reject("url mangler"); return }
        DispatchQueue.main.async {
            TvSkjerm.delt.url = u
            call.resolve(["koblet": TvSkjerm.delt.koblet])
        }
    }

    @objc func skjul(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            TvSkjerm.delt.url = nil
            call.resolve()
        }
    }

    @objc func status(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            call.resolve(["koblet": TvSkjerm.delt.koblet])
        }
    }
}

/// Sidene ligger som mapper i app-pakken (no/rom/index.html), slik Astro bygger dem. Capacitors egen ruter
/// sender alt uten filendelse til én index.html (laget for apper med én side) – denne finner riktig fil.
struct MittvorsRuter: Router {
    var basePath: String = ""
    func route(for path: String) -> String {
        let fm = FileManager.default
        var sti = path
        if sti.hasSuffix("/") { sti.removeLast() }
        if !sti.isEmpty && !URL(fileURLWithPath: sti).pathExtension.isEmpty && fm.fileExists(atPath: basePath + sti) { return basePath + sti }
        if fm.fileExists(atPath: basePath + sti + "/index.html") { return basePath + sti + "/index.html" }
        if fm.fileExists(atPath: basePath + sti + ".html") { return basePath + sti + ".html" }
        return basePath + (fm.fileExists(atPath: basePath + "/404.html") ? "/404.html" : "/index.html")
    }
}

/// Én skjerm i skallet (én per fane), med Skjerm- og Skall-pluginene registrert. `startSti` er siden skjermen starter på
/// (f.eks. «no/rom» for Spill-fanen) – uten den starter den på forsiden, som velger språk selv.
class MittvorsViewController: CAPBridgeViewController {
    var startSti: String?
    /// Dra fra venstre kant for å gå tilbake til forrige side (av i Spill-fanen, så ingen drar seg ut av et rom ved et uhell)
    var tilbakeSveip = false

    convenience init(startSti: String?) {
        self.init(nibName: nil, bundle: nil)
        self.startSti = startSti
    }

    override open func instanceDescriptor() -> InstanceDescriptor {
        let d = super.instanceDescriptor()
        if let sti = startSti, !sti.isEmpty { d.appStartPath = sti }
        return d
    }

    override open func router() -> Router {
        return MittvorsRuter()
    }
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(SkjermPlugin())
        bridge?.registerPluginInstance(SkallPlugin())
        // Hold-trykk på en lenke skal ikke vise forhåndsvisning med nettadressen – det er en app, ikke en nettside
        webView?.allowsLinkPreview = false
        webView?.allowsBackForwardNavigationGestures = tilbakeSveip
    }
}
