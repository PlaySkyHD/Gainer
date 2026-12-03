/// Pfad des Einladungslinks. iOS öffnet ihn als Universal Link in der App.
const invitationLinkPath = '/accept-invitation';

/// Ob [link] den Einladungspfad trägt, egal von welchem Host. Solche Links
/// darf Flutters Navigator nie sehen: Er fände keine Route und schriebe den
/// Link samt Token ins Gerätelog.
bool hasInvitationPath(Uri link) => link.path == invitationLinkPath;

/// Ob [link] ein Einladungslink ist, dem die App vertraut: `https` mit genau
/// dem Host und Port der API ([apiOrigin]) oder die reine Pfadform. Ein
/// eigenes Schema (`gainer://`) zählt nicht, weil jede App es öffnen kann.
bool isTrustedInvitationLink(Uri link, {required Uri apiOrigin}) {
  if (!hasInvitationPath(link)) return false;
  final pathOnly = !link.hasScheme && !link.hasAuthority;
  if (pathOnly) return true;
  return link.scheme == 'https' &&
      link.host.toLowerCase() == apiOrigin.host.toLowerCase() &&
      link.port == apiOrigin.port;
}

/// Token eines Einladungslinks: aus dem Fragment (`#token=…`, so erzeugt es
/// der Server, damit es keinen Server erreicht) oder aus der älteren
/// Query-Form (`?token=…`). Leer, wenn der Link keines trägt.
String invitationTokenOf(Uri link) {
  final fromFragment = _tokenIn(link.fragment);
  return fromFragment.isNotEmpty ? fromFragment : _tokenIn(link.query);
}

/// Token aus einer Eingabe im Feld „Einladungscode oder Einladungslink“:
/// ein ganzer Link (Fragment- oder Query-Form, beliebiger Host, weil der
/// Nutzer ihn selbst einfügt), die Pfadform oder der reine Code.
String extractInvitationToken(String value) {
  final input = value.trim();
  final uri = Uri.tryParse(input);
  if (uri == null ||
      !hasInvitationPath(uri) ||
      (!uri.hasScheme && !input.startsWith(invitationLinkPath))) {
    return input;
  }
  return invitationTokenOf(uri);
}

/// `token` aus einem Fragment oder Query-String; kaputte Kodierung ergibt leer.
String _tokenIn(String parameters) {
  if (parameters.isEmpty) return '';
  try {
    return Uri.splitQueryString(parameters)['token']?.trim() ?? '';
  } on ArgumentError {
    return '';
  } on FormatException {
    return '';
  }
}
