import Foundation

// Sonde XPC de TEST (jamais livree) : se connecte au service `HubHelper.xpc` embarque dans le bundle qui la contient et envoie un message
// vide, SANS exigence de signature cote client. Affiche ACCEPTED si le service a repondu, REFUSED si la connexion a ete rejetee
// (exigence de signature du SERVICE), TIMEOUT sinon. Avec `--relaunch` : appelle une seconde fois, 6 s plus tard, sur la MEME connexion
// (le script tue le service entre-temps : le second appel doit relancer une instance a la demande).
@objc(HubHelperXPCProtocol) protocol Probe {
    func perform(_ request: Data, credential: Data?, reply: @escaping @Sendable (Data) -> Void)
}

let connection = NSXPCConnection(serviceName: "com.bricecourault.luinaharness.helper")
connection.remoteObjectInterface = NSXPCInterface(with: Probe.self)
connection.resume()

func callOnce() -> String {
    let done = DispatchSemaphore(value: 0)
    nonisolated(unsafe) var result = "TIMEOUT"
    let proxy = connection.remoteObjectProxyWithErrorHandler { error in
        result = "REFUSED (code \((error as NSError).code))"
        done.signal()
    } as? Probe
    proxy?.perform(Data("{}".utf8), credential: nil) { reply in
        result = "ACCEPTED (reponse de \(reply.count) octets)"
        done.signal()
    }
    _ = done.wait(timeout: .now() + 15)
    return result
}

if CommandLine.arguments.contains("--relaunch") {
    print("FIRST \(callOnce())")
    fflush(stdout)
    Thread.sleep(forTimeInterval: 6)
    print("SECOND \(callOnce())")
} else {
    print(callOnce())
}
