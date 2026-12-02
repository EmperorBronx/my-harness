import HubHelperKit

// Service XPC `HubHelper.xpc` (lot 4a-3) : non sandboxe PAR CONCEPTION (il lance `git`, ecrit dans les dossiers choisis par
// l'utilisateur, lit `~/.claude` plus tard). Toute la logique est dans HubHelperKit (testable sans XPC).
HubHelperEntry.run()
