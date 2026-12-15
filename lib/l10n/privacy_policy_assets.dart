/// Política de privacidad por idioma (HU-014 R5). El texto vive en
/// `docs/privacy/`, que también publica GitHub Pages: la app y la web leen los
/// mismos archivos. Existen los 9 idiomas de la app y de la ficha de la tienda (P7);
/// un idioma sin política propia mostraría la versión en inglés.
const Map<String, String> _privacyPolicyAssets = {
  'es': 'docs/privacy/es.md',
  'en': 'docs/privacy/en.md',
  'pt': 'docs/privacy/pt.md',
  'de': 'docs/privacy/de.md',
  'fr': 'docs/privacy/fr.md',
  'it': 'docs/privacy/it.md',
  'ja': 'docs/privacy/ja.md',
  'ko': 'docs/privacy/ko.md',
  'ar': 'docs/privacy/ar.md',
};

const String _fallbackLanguage = 'en';

/// Idiomas con política propia.
Iterable<String> get privacyPolicyLanguages => _privacyPolicyAssets.keys;

/// Asset de la política para [languageCode], o el inglés si no tiene.
String privacyPolicyAsset(String languageCode) =>
    _privacyPolicyAssets[languageCode] ?? _privacyPolicyAssets[_fallbackLanguage]!;
