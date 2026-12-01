/// Currency text for generated PDF invoices.
///
/// The PDF base font (Helvetica) cannot draw currency signs such as the UAE
/// Dirham sign (U+20C3) or ₹ — they print as a box or vanish. Invoices spell
/// the currency as its ISO code instead: "⃃120" → "AED 120".
const Map<String, String> _pdfCurrencySigns = {
  '⃃': 'AED ',
  '₹': 'INR ',
  '€': 'EUR ',
  '£': 'GBP ',
  '¥': 'JPY ',
};

/// [text] with every currency sign the PDF font can't draw replaced by its
/// code. Anything else is left untouched.
String pdfCurrency(String text) {
  var out = text;
  _pdfCurrencySigns.forEach((sign, code) => out = out.replaceAll(sign, code));
  return out;
}
