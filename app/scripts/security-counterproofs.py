#!/usr/bin/env python3
"""Contre-epreuves des regles de securite du lot 4a-3 : pour chaque regle, on la CASSE (mutation du source), on verifie que le test
cible ECHOUE, puis on la retablit et on verifie que le test REUSSIT. Sortie : un tableau ; code de sortie != 0 si une mutation n'est
pas detectee ou si le retablissement ne rend pas le test vert.

Usage : scripts/security-counterproofs.py [motif-de-nom ...]   (sans argument : toutes les mutations)
Les fichiers sources sont sauvegardes en memoire et TOUJOURS restaures (meme en cas d'interruption).
Delai depasse ou interruption : tous les descendants de `swift test` sont arretes (SIGTERM puis SIGKILL), meme ceux qui ont change
de groupe de processus (swiftpm-testing-helper). SECURITY_SCRATCH_PATH=<dossier> (facultatif) : --scratch-path <dossier>/<paquet>."""
import atexit, os, signal, subprocess, sys, time

APP = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
KIT = "HubHelperKit/Sources/HubHelperKit/"
CORE = "HubCore/Sources/HubCore/"
SHARED = "HubShared/Sources/HubShared/"

# (nom, paquet, fichier, [(avant, apres), ...], filtre de test)
MUTATIONS = [
    ("git : credential.helper non reinitialise", "HubHelperKit", KIT + "GitEngine.swift", [('"credential.helper=",\n', '')], "GitEngineTests"),
    ("git : redirections suivies", "HubHelperKit", KIT + "GitEngine.swift", [('"http.followRedirects=false"', '"http.followRedirects=true"')], "GitEngineTests"),
    ("git : core.hooksPath non neutralise", "HubHelperKit", KIT + "GitEngine.swift", [('"core.hooksPath=/dev/null",\n', '')], "GitEngineTests"),
    ("git : `--` retire avant l'URL", "HubHelperKit", KIT + "GitEngine.swift", [('"--", policy.resolveURL(repository)', 'policy.resolveURL(repository)')], "GitEngineTests"),
    ("git : modele (--template=) non vide -> hooks copies", "HubHelperKit", KIT + "GitEngine.swift", [('"--template=", ', '')], "CloneTests"),
    ("git : environnement herite en entier", "HubHelperKit", KIT + "GitEngine.swift",
     [("for name in proxyVariables { if let value = inherited[name] { env[name] = value } }", "for (name, value) in inherited { env[name] = value }")], "GitEngineTests"),
    ("git : config utilisateur chargee + hooks neutralises retires (piege utilisateur)", "HubHelperKit", KIT + "GitEngine.swift",
     [('"core.hooksPath=/dev/null",\n', ''), ('for name in proxyVariables { if let value = inherited[name] { env[name] = value } }', 'for (name, value) in inherited { env[name] = value }')],
     "HostileRepositoryTests"),
    ("askpass : hote non verifie", "HubHelperKit", KIT + "AskpassBroker.swift",
     [("\"Password for '\\(scheme)://\\(username)@\\(host)': \")", "\"Password for \"*)")], "AskpassTests"),
    ("askpass : tube non ferme cote ecriture (seconde invite bloquee au lieu de fin de fichier)", "HubHelperKit", KIT + "AskpassBroker.swift",
     [("        close(writeEnd)\n        guard wroteNewline else {", "        guard wroteNewline else {")], "AskpassTests"),
    ("askpass : script 0755", "HubHelperKit", KIT + "AskpassBroker.swift", [("O_EXCL | O_CLOEXEC, 0o700)", "O_EXCL | O_CLOEXEC, 0o755)"), ("fchmod(scriptFD, 0o700)", "fchmod(scriptFD, 0o755)")], "AskpassTests"),
    ("askpass : cleanup non idempotent (double close)", "HubHelperKit", KIT + "AskpassBroker.swift", [("        guard first else { return }\n", ""), ("        if first { close(tokenReadFD) }", "        _ = first; close(tokenReadFD)")], "AskpassTests"),
    ("PathPolicy : racines autorisees ignorees", "HubHelperKit", KIT + "PathPolicy.swift",
     [("PathComponentRules.isPath(path, equalToOrUnder: $0) && !PathComponentRules.bytesEqual(path, $0)", "true")], "PathPolicyTests"),
    ("PathPolicy : liste de refus ignoree", "HubHelperKit", KIT + "PathPolicy.swift",
     [("guard !deniedPrefixes.contains(where: { PathComponentRules.isPath(path, equalToOrUnder: $0) }) else { throw .denied }", "")], "PathPolicyTests"),
    ("PathPolicy : proprietaire non verifie", "HubHelperKit", KIT + "PathPolicy.swift", [("guard final.st_uid == userID else { close(current); throw .notOwnedByUser }", "")], "PathPolicyTests"),
    ("PathPolicy : point de montage accepte", "HubHelperKit", KIT + "PathPolicy.swift", [("guard !isMountPoint else { close(current); throw .mountPoint }", "")], "PathPolicyTests"),
    ("PathPolicy : liens symboliques suivis (canonique + O_NOFOLLOW retires)", "HubHelperKit", KIT + "PathPolicy.swift",
     [("guard canonicalPath == path else {", "guard canonicalPath == canonicalPath else {"), ("O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)\n            let failure = errno", "O_RDONLY | O_DIRECTORY | O_CLOEXEC)\n            let failure = errno")],
     "PathPolicyTests"),
    ("Reaper : signal sans verifier la date de demarrage (PID reutilise)", "HubHelperKit", KIT + "Reaper.swift",
     [("if let liveStart, liveStart == git.start, inspector.isRunning(pid: git.pid) {", "if liveStart != nil, inspector.isRunning(pid: git.pid) {")], "ReaperTests"),
    ("Reaper : signal sans verifier l'executable", "HubHelperKit", KIT + "Reaper.swift",
     [("if Self.processMatches(open: open, pid: git.pid, inspector: inspector) {", "if true {")], "ReaperTests"),
    ("Reaper : suppression d'un nom quelconque (forme .hub-partial-<UUID> non exigee)", "HubHelperKit", KIT + "Reaper.swift",
     [("guard let id = SafeFileSystem.cloneID(fromPartialName: open.partialName), id.rawValue == open.cloneID else { return false }", "")], "ReaperTests"),
    ("Reaper : instance proprietaire vivante traitee quand meme", "HubHelperKit", KIT + "Reaper.swift",
     [("if isAlive(open.owner), open.owner != current {", "if false {"), ("if open.owner == current { report.skippedLiveOwners.append(open.cloneID); return }", "")], "ReaperTests"),
    ("Registre : identite de dossier ignoree (pas d'idempotence)", "HubHelperKit", KIT + "ProjectRegistry.swift",
     [("if let index = entries.firstIndex(where: { $0.folder == handle.identity }) {", "if let index = entries.firstIndex(where: { _ in false }) {")], "RegistryTests"),
    ("XPC service : exigence de signature non posee sur la connexion", "HubHelperKit", KIT + "XPCServer.swift",
     [("        newConnection.setCodeSigningRequirement(requirement)\n", "")], "XPCTests"),
    ("XPC service : connexion acceptee sans exigence (echec ouvert)", "HubHelperKit", KIT + "XPCServer.swift",
     [("        guard let requirement, SigningRequirement.isWellFormed(requirement) else {\n            log.error(\"connexion refusee : exigence de signature absente ou mal formee\")\n            return false\n        }", "        let requirement = requirement ?? \"anchor apple\"")], "XPCTests"),
    ("XPC service : version de protocole non controlee", "HubHelperKit", KIT + "XPCServer.swift",
     [("guard service.protocolVersion.isCompatible(with: request.protocolVersion) else {", "guard true else {")], "XPCTests"),
    ("Helper : second clonage accepte (busy retire)", "HubHelperKit", KIT + "HelperService.swift", [("guard active == nil else { throw .busy }", "")], "CloneTests"),
    ("Helper : sortie de git non nettoyee des secrets", "HubHelperKit", KIT + "HelperService.swift", [("appendTail(safe, to: &state)", "appendTail(text, to: &state)")], "AskpassTests"),
    ("Helper : jeton de confirmation rejouable", "HubHelperKit", KIT + "HelperService.swift", [("        tokens[confirmation] = nil      // usage unique\n", "")], "ConfigurationTests"),
    ("Contrat : exigence sans `anchor apple generic`", "HubShared", SHARED + "XPCWire.swift", [('identifier \\"\\(identifier)\\" and anchor apple generic and certificate', 'identifier \\"\\(identifier)\\" and certificate')], "WireAndCleanupTests"),
    ("Adaptateur : exigence du service non posee cote app", "HubCore", CORE + "Clone/XPCProjectHelperClient.swift", [("        created.setCodeSigningRequirement(requirement)    // AVANT resume()\n", "")], "XPCProjectHelperClientTests"),
    ("Adaptateur : connexion ouverte sans exigence (echec ouvert)", "HubCore", CORE + "Clone/XPCProjectHelperClient.swift",
     [("        guard let requirement, SigningRequirement.isWellFormed(requirement) else { throw .unauthorizedClient }\n", "        let requirement = requirement ?? \"anchor apple\"\n")], "XPCProjectHelperClientTests"),
    ("CloneService : nettoyage annonce « confirme » par defaut", "HubCore", CORE + "Clone/CloneService.swift", [("machine.failureCleanup ?? .notConfirmed", "machine.failureCleanup ?? .confirmed")], "CloneRestartAndCleanupTests"),
    ("CloneService : relance qui echoue supprime la ligne interrompue", "HubCore", CORE + "Clone/CloneService.swift",
     [("if resumed { try? await projects.markClone(reservation.id, state: .interrupted, keepPartialPath: false) } else { await release(reservation.id) }", "await release(reservation.id)")], "CloneRestartAndCleanupTests"),
    # --- Lot 4a-3 correctifs d'audit (F-30 a F-45) ---
    ("F-31 : .git/config ouvert sans O_NONBLOCK (un FIFO gele)", "HubHelperKit", KIT + "SafeFileSystem.swift",
     [("relativePath[relativePath.count - 1], O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)", "relativePath[relativePath.count - 1], O_RDONLY | O_NOFOLLOW | O_CLOEXEC)")], "FifoGitConfigTests"),
    ("F-31 : fichier non regulier (S_ISREG) accepte", "HubHelperKit", KIT + "SafeFileSystem.swift",
     [("guard fstat(file, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG, info.st_uid == owner, info.st_size <= limit else { return .unsafe }\n        var data = Data()\n        var buffer = [UInt8](repeating: 0, count: 16 * 1024)\n        while true {\n            let n = read(file, &buffer, buffer.count)\n            if n < 0 { if errno == EINTR { continue }; return .unsafe }\n            if n == 0 { break }\n            data.append(contentsOf: buffer[0..<n])\n            if data.count > limit { return .unsafe }\n        }\n        return .data(data)\n    }\n\n    /// Lit un fichier regulier designe par un CHEMIN",
       "guard fstat(file, &info) == 0, info.st_uid == owner, info.st_size <= limit else { return .unsafe }\n        var data = Data()\n        var buffer = [UInt8](repeating: 0, count: 16 * 1024)\n        while true {\n            let n = read(file, &buffer, buffer.count)\n            if n < 0 { if errno == EINTR { continue }; return .unsafe }\n            if n == 0 { break }\n            data.append(contentsOf: buffer[0..<n])\n            if data.count > limit { return .unsafe }\n        }\n        return .data(data)\n    }\n\n    /// Lit un fichier regulier designe par un CHEMIN")], "FifoGitConfigTests"),
    ("F-31 : proprietaire du fichier non verifie", "HubHelperKit", KIT + "SafeFileSystem.swift", [("info.st_uid == owner, info.st_size <= limit", "info.st_size <= limit")], "FifoGitConfigTests"),
    ("F-30 : config.json plus faible que le defaut applique au demarrage", "HubHelperKit", KIT + "HelperService.swift",
     [("stored.isWithinBounds, !stored.isWeakening(from: .default) {", "stored.isWithinBounds {")], "TamperedStateTests"),
    ("F-30 : affaiblissement confirme persiste sur disque", "HubHelperKit", KIT + "HelperService.swift",
     [("        guard !proposed.isWeakening(from: .default) else { return }\n", "")], "TamperedStateTests"),
    ("F-30 : identite de dossier du registre non comparee", "HubHelperKit", KIT + "ProjectRegistry.swift", [("let handle = try? policy.open(location), handle.identity == entry.folder,", "let handle = try? policy.open(location),")], "TamperedStateTests"),
    ("F-30 : origine du registre crue au lieu d'etre relue dans .git/config", "HubHelperKit", KIT + "ProjectRegistry.swift",
     [("return RegisteredProject(id: entry.id, folder: handle.identity, repository: origin)", "_ = origin; return RegisteredProject(id: entry.id, folder: handle.identity, repository: entry.repository)")], "TamperedStateTests"),
    ("F-32 : verrou apres refus repetes retire", "HubHelperKit", KIT + "HelperService.swift", [("        if let until = lockedUntil, start < until { throw .limitReached }\n", "")], "WeakeningConfirmationTests"),
    ("F-32 : delai minimal entre dialogues retire", "HubHelperKit", KIT + "HelperService.swift", [("        if let last = lastPromptEnd, start - last < limits.minimumInterval { throw .limitReached }\n", "")], "WeakeningConfirmationTests"),
    ("F-32 : dialogues simultanees acceptes", "HubHelperKit", KIT + "HelperService.swift", [("        guard !promptInFlight else { throw .limitReached }\n", "")], "WeakeningConfirmationTests"),
    ("F-32 : jeton de confirmation sans expiration", "HubHelperKit", KIT + "HelperService.swift", [("expires: end + limits.tokenLifetime)", "expires: ContinuousClock.now + .seconds(86_400))")], "WeakeningConfirmationTests"),
    ("F-32 : table des jetons non bornee", "HubHelperKit", KIT + "HelperService.swift", [("while tokenOrder.count > limits.maxPendingTokens {", "while tokenOrder.count > 100_000 {")], "WeakeningConfirmationTests"),
    ("F-32 : dialogue sans l'ecart exact (nouvelle valeur omise)", "HubHelperKit", KIT + "ConfirmationText.swift", [("\\(difference.old) \u2192 \\(difference.new)\"", "\\(difference.old)\"")], "WeakeningConfirmationTests"),
    ("F-32 : bouton par defaut du dialogue = Autoriser", "HubHelperKit", KIT + "HelperEntry.swift",
     [("kCFUserNotificationDefaultButtonTitleKey: cancel, kCFUserNotificationAlternateButtonTitleKey: allow", "kCFUserNotificationDefaultButtonTitleKey: allow, kCFUserNotificationAlternateButtonTitleKey: cancel")], "WeakeningConfirmationTests"),
    ("F-34 : logique restrictive (composants caches, .app, Applications/bin) retiree", "HubHelperKit", KIT + "PathPolicy.swift",
     [("        guard !Self.isRestricted(components: Array(components.dropFirst(PathComponentRules.components(of: root).count)),\n                                 underHome: PathComponentRules.bytesEqual(root, home)) else { throw .denied }\n", "")], "PathPolicyRestrictiveTests"),
    ("F-33 : marques combinantes acceptees dans un composant", "HubShared", SHARED + "PathComponentRules.swift", [("case .nonspacingMark, .spacingMark, .enclosingMark, .format, .control, .lineSeparator, .paragraphSeparator: true", "case .format, .control, .lineSeparator, .paragraphSeparator: true")], "PathComponentRulesTests"),
    ("F-33 : prefixe compare par Character (contournement par marque combinante)", "HubShared", SHARED + "PathComponentRules.swift",
     [("        let p = Array(path.utf8), q = Array(prefix.utf8)\n        guard !q.isEmpty, p.count >= q.count, p[0..<q.count].elementsEqual(q) else { return false }\n        return p.count == q.count || p[q.count] == 0x2F", "        return path == prefix || path.hasPrefix(prefix + \"/\")")], "PathComponentRulesTests"),
    ("F-34 : FolderName accepte `.app`", "HubShared", SHARED + "Project.swift", [(" !PathComponentRules.hasAppSuffix(raw),", "")], "PathComponentRulesTests"),
    ("F-34 : FolderName accepte un nom cache (.hub-partial-)", "HubShared", SHARED + "Project.swift", [("!PathComponentRules.isHidden(raw), ", "")], "PathComponentRulesTests"),
    ("F-36 : apostrophe refusee dans le dossier du helper", "HubHelperKit", KIT + "AskpassBroker.swift", [("$0 >= 0x20 && $0 != 0x7F }", "$0 >= 0x20 && $0 != 0x7F && $0 != 0x27 }")], "AskpassTests"),
    ("F-36 : jeton relu depuis un tube nomme (fd 3 abandonne)", "HubHelperKit", KIT + "AskpassBroker.swift", [("IFS= read -r token <&\\(childDescriptor) || exit 1", "IFS= read -r token < /dev/null || exit 1")], "AskpassTests"),
    ("F-37 : controle prealable qui LIT le jeton (kSecReturnData)", "HubCore", CORE + "Clone/CloneService.swift", [("exists = try await github.storedTokenExists()", "exists = try await github.credentialForClone() != nil")], "CloneServiceTests"),
    ("F-37 : hasStoredToken qui lit la valeur", "HubCore", CORE + "GitHub/GitHubAccount.swift", [("(try? await store.exists()) ?? false", "((try? await store.load()) ?? nil) != nil")], "GitHubAccountTests"),
    ("F-39 : taille du dossier partiel calculee sur l'acteur (bloquant)", "HubHelperKit", KIT + "HelperService.swift",
     [("    @concurrent\n    private func supervise", "    private func supervise"), ("let size = await Self.measure(sizer, path: path, limit: policy.maxPartialBytes)", "let size = sizer(path, policy.maxPartialBytes) { false }")], "SizeMonitoringTests"),
    ("F-40 : core.protectNTFS retire", "HubHelperKit", KIT + "GitEngine.swift", [('            "core.protectNTFS=true",\n', "")], "GitEngineTests"),
    ("F-40 : transfer.bundleURI retire", "HubHelperKit", KIT + "GitEngine.swift", [('            "transfer.bundleURI=false",\n', "")], "GitEngineTests"),
    ("F-42 : identite du processus (0,0) acceptee", "HubHelperKit", KIT + "ProcessSupport.swift", [("guard let start = inspector.start(of: pid), start.seconds > 0 else { throw IdentityUnavailable() }", "let start = inspector.start(of: pid) ?? ProcessStart(seconds: 0, microseconds: 0)")], "CurrentIdentityTests"),
    ("F-45 : Reaper tolere tout executable nomme git apres le shim", "HubHelperKit", KIT + "Reaper.swift", [("guard isToolsGit(current) else { return false }", "guard (current as NSString).lastPathComponent == \"git\" else { return false }")], "ReaperTests"),
    ("F-45 : motif npm_ retire du nettoyeur de secrets", "HubCore", SHARED + "SecretScrubber.swift", [('        Rule("npm_[A-Za-z0-9]{16,}"),\n', "")], "SecretScrubberTests"),
    ("F-45 : motif ya29. retire du nettoyeur de secrets", "HubCore", SHARED + "SecretScrubber.swift", [('        Rule("ya29\\\\.[A-Za-z0-9_\\\\-]{16,}"),\n', "")], "SecretScrubberTests"),
    ("F-45 : motif glpat- retire du nettoyeur de secrets", "HubCore", SHARED + "SecretScrubber.swift", [('        Rule("glpat-[A-Za-z0-9_\\\\-]{16,}"),\n', "")], "SecretScrubberTests"),
    # --- F-47 : executable journalise instable (hard links du shim), fenetre spawn -> journal, survivants ---
    ("F-47 : executable compare par chaine (identite de fichier retiree : python3/xcrun refuses)", "HubHelperKit", KIT + "Reaper.swift",
     [("return preExec.contains { path in path == journaled || FileIdentity(path: path) == journaledID }", "return journaled == GitPolicy.productionExecutable")], "ShimIdentityTests"),
    ("F-47 : chemin journalise absent (fenetre spawn -> journal) refuse", "HubHelperKit", KIT + "Reaper.swift",
     [("guard open.gitExecutable != nil else { return inspector.processGroup(of: pid) == pid }", "guard open.gitExecutable != nil else { return false }")], "ShimIdentityTests"),
    ("F-47 : chemin absent accepte meme hors chef de groupe", "HubHelperKit", KIT + "Reaper.swift",
     [("guard open.gitExecutable != nil else { return inspector.processGroup(of: pid) == pid }", "guard open.gitExecutable != nil else { return true }")], "ShimIdentityTests"),
    ("F-47 : cloneReaped ecrit malgre un processus ignore ou survivant", "HubHelperKit", KIT + "Reaper.swift",
     [("        if let unresolved {\n", "        if let unresolved, unresolved.isEmpty {\n")], "ShimIdentityTests"),
    ("F-47 : PID journalise seulement apres l'attente de l'exec du shim", "HubHelperKit", KIT + "HelperService.swift",
     [("let identity = configuration.inspector.start(of: process.pid).map {", "let identity = await settledExecutablePath(of: process.pid).flatMap { _ in configuration.inspector.start(of: process.pid) }.map {"),
      ("partialName: partial, git: identity))\n        if let path", "partialName: partial, git: identity, gitExecutable: configuration.git.executable))\n        if let path")], "ShimIdentityTests"),
]

backups = {}
def restore():
    for path, content in backups.items():
        with open(path, "w", encoding="utf-8", newline="") as f: f.write(content)
    backups.clear()
atexit.register(restore)

SIGNALS = (signal.SIGTERM, signal.SIGINT, signal.SIGHUP)
hold_signals, pending_signal = False, False

def _terminated(signum, frame):
    global pending_signal
    if hold_signals:   # lancement en cours : on attend de connaitre le PID pour pouvoir l'arreter
        pending_signal = True
        return
    for s in SIGNALS: signal.signal(s, signal.SIG_IGN)   # un second Ctrl-C n'interrompt pas le nettoyage
    sys.exit(130)      # remonte la pile : arret des descendants (run_tests), puis restauration des sources (finally / atexit)
for _sig in SIGNALS:
    signal.signal(_sig, _terminated)

def process_table():
    """{pid: (ppid, date de demarrage)} de tous les processus."""
    out = subprocess.run(["/bin/ps", "-axo", "pid=,ppid=,lstart="], capture_output=True, text=True, check=True, timeout=30).stdout
    table = {}
    for line in out.splitlines():
        pid, ppid, start = line.split(None, 2)
        table[int(pid)] = (int(ppid), start.strip())
    return table

def send(pids, signum):
    for pid in pids:
        try: os.kill(pid, signum)
        except (ProcessLookupError, PermissionError): pass

def kill_tree(proc, grace=5):
    """Arrete `proc` et tous ses descendants (par PPID, donc quel que soit leur groupe). L'arbre est releve AVANT de tuer le parent :
    ensuite les orphelins sont rattaches a launchd et introuvables. Chaque processus est d'abord fige (SIGSTOP) pour qu'il ne cree plus
    d'enfant pendant le releve. La date de demarrage evite de signaler un PID reutilise."""
    if proc.poll() is not None: return
    found = {}
    while True:
        table = process_table()
        tree = {proc.pid} | set(found)
        while True:
            more = {pid for pid, (ppid, _) in table.items() if ppid in tree} - tree
            if not more: break
            tree |= more
        new = [pid for pid in tree if pid not in found and pid in table]
        if not new: break
        send(new, signal.SIGSTOP)
        found.update({pid: table[pid][1] for pid in new})
    def alive():
        proc.poll()   # recolte le parent direct (sinon il reste zombie)
        table = process_table()
        return [pid for pid, start in found.items() if pid in table and table[pid][1] == start and not (pid == proc.pid and proc.returncode is not None)]
    send(found, signal.SIGTERM)
    send(found, signal.SIGCONT)
    deadline = time.monotonic() + grace
    while alive() and time.monotonic() < deadline: time.sleep(0.1)
    send(alive(), signal.SIGKILL)
    deadline = time.monotonic() + grace
    while alive() and time.monotonic() < deadline: time.sleep(0.1)
    survivors = alive()
    if survivors: print(f"ATTENTION : processus encore vivants apres SIGKILL : {survivors}", file=sys.stderr, flush=True)

TIMEOUT = 600
def run_tests(package, flt):
    """(reussi, sortie). Un blocage (delai depasse) est un ECHEC DU TEST (sortie « TIMEOUT »), jamais une detection valide."""
    global hold_signals
    cmd = ["swift", "test", "--package-path", os.path.join(APP, package)] + (["--filter", flt] if flt else [])
    scratch = os.environ.get("SECURITY_SCRATCH_PATH")
    if scratch: cmd += ["--scratch-path", os.path.join(os.path.abspath(scratch), package)]
    proc = None
    try:
        hold_signals = True
        # Session distincte : le Ctrl-C du terminal n'atteint que ce script, qui arrete l'arbre tant qu'il est encore entier.
        proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                errors="replace", start_new_session=True)
        hold_signals = False
        if pending_signal: _terminated(signal.SIGTERM, None)
        out, err = proc.communicate(timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, "TIMEOUT"
    finally:
        hold_signals = False
        if proc is not None:
            kill_tree(proc)   # sans effet si `swift test` s'est termine normalement
            for pipe in (proc.stdout, proc.stderr): pipe.close()
    return proc.returncode == 0, out + err

selected = sys.argv[1:]
rows, bad = [], 0
for name, package, rel, edits, flt in MUTATIONS:
    if flt is None or (selected and not any(s in name for s in selected)): continue
    path = os.path.join(APP, rel)
    original = open(path, encoding="utf-8", newline="").read()
    backups[path] = original
    mutated = original
    for before, after in edits:
        if before not in mutated:
            rows.append((name, "MUTATION NON APPLICABLE", "")); bad += 1; mutated = None
            print(f"{'ECHEC : MUTATION NON APPLICABLE':42} | {name}", flush=True); break
        mutated = mutated.replace(before, after, 1)
    if mutated is None:
        backups.pop(path); continue
    try:
        with open(path, "w", encoding="utf-8", newline="") as f: f.write(mutated)
        broken_ok, _ = run_tests(package, flt)
    finally:
        restore()
    fixed_ok, _ = run_tests(package, flt)
    if broken_ok is None:
        verdict = "ECHEC : le test BLOQUE au lieu d'echouer"
    elif broken_ok:
        verdict = "ECHEC : mutation NON detectee"
    elif not fixed_ok:
        verdict = "ECHEC : retabli mais rouge"
    else:
        verdict = "OK (casse -> ROUGE, retabli -> VERT)"
    if not verdict.startswith("OK"): bad += 1
    rows.append((name, verdict, flt))
    print(f"{verdict:42} | {name}  [{flt}]", flush=True)

print(f"\n{len(rows) - bad}/{len(rows)} contre-epreuves reussies")
sys.exit(1 if bad else 0)
