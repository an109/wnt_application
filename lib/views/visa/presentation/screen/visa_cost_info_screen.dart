import 'package:flutter/material.dart';
import 'package:wander_nova/common_widgets/glass_frame.dart';
import 'package:wander_nova/core/resources/app_palette.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../UI_helper/currency_converter.dart';
import '../../../../core/utils/storage/shared_preference.dart';
import '../../../../injection_container.dart' as di;
import '../../../Visa_popularDestinaton/domain/entities/visa_destination_entity.dart';
import '../../data/visa_form_data.dart' show visaOccupationFor;
import '../utils/visa_rules.dart';
import '../utils/visa_theme.dart';
import '../widgets/visa_checkout_sheets.dart' show visaValidityDays, VisaInsurancePlan;
import '../widgets/visa_flag.dart';
import '../widgets/visa_sheets.dart';
import '../widgets/visa_tracker_sheet.dart';
import 'visa_apply_flow_screen.dart';

/// Details page of visas that are not visa-free / on arrival
/// (Figma "View more costvisa…", Indonesia sample).
class VisaCostInfoScreen extends StatefulWidget {
  final VisaPopularDestinationEntity destination;
  final VisaTypeEntity? initialType;

  const VisaCostInfoScreen({super.key, required this.destination, this.initialType});

  @override
  State<VisaCostInfoScreen> createState() => _VisaCostInfoScreenState();
}

// enum _Tab { price, document, timeline }
enum _Tab { price, document, timeline, faqs }

class _VisaCostInfoScreenState extends State<VisaCostInfoScreen> {
  static const _employment = [
    ('Employed', Icons.work_outline, Color(0xFF2563EB)),
    ('Self Employed', Icons.storefront_outlined, Color(0xFFF07A2D)),
    ('Not Working', Icons.home_outlined, Color(0xFF0EA5E9)),
    ('Student', Icons.school_outlined, Color(0xFFDC2626)),
  ];

  final _scroll = ScrollController();
  final _keys = {for (final t in _Tab.values) t: GlobalKey()};
  _Tab _tab = _Tab.price;
  bool _tabScrolling = false;

  late VisaTypeEntity? _type = widget.initialType ?? _d.primaryType;
  late final DateTime _visaOn;
  late DateTime _enter;
  int _travellers = 1;
  String _employmentStatus = 'Employed';
  bool _docsOpen = true;
  final Set<String> _ticked = {};
  String _faqQuery = '';

  VisaPopularDestinationEntity get _d => widget.destination;
  String get _country => _d.shortName;
  VisaProcessing? get _processing => _type?.parsedProcessing ?? _d.fastestProcessing;

  @override
  void initState() {
    super.initState();
    _visaOn = _processing?.guaranteedFrom(DateTime.now()) ?? DateTime.now().add(const Duration(days: 7));
    _enter = DateUtils.dateOnly(_visaOn);
    _scroll.addListener(_syncTab);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Highlights the tab of the section at the top of the viewport.
  // void _syncTab() {
  //   if (_tabScrolling) return;
  //   _Tab current = _Tab.price;
  //   for (final t in _Tab.values) {
  //     final ctx = _keys[t]?.currentContext;
  //     if (ctx == null) continue;
  //     final box = ctx.findRenderObject() as RenderBox;
  //     if (box.localToGlobal(Offset.zero).dy < 200) current = t;
  //   }
  //   if (current != _tab) setState(() => _tab = current);
  // }
  void _syncTab() {
    if (_tabScrolling) return;
    _Tab current = _Tab.price;
    for (final t in _Tab.values) {
      final ctx = _keys[t]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox;
      if (box.localToGlobal(Offset.zero).dy < 200) current = t;
    }
    // If scrolled to the bottom, highlight the last tab (timeline)
    if (_scroll.hasClients &&
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 1) {
      current = _Tab.values.last;
    }
    if (current != _tab) setState(() => _tab = current);
  }

  Future<void> _jump(_Tab t) async {
    final ctx = _keys[t]?.currentContext;
    if (ctx == null) return;
    setState(() {
      _tab = t;
      _tabScrolling = true;
    });
    await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    _tabScrolling = false;
  }

  String get _purpose {
    final t = (_type?.title ?? '').toLowerCase();
    if (t.contains('business')) return 'Business';
    if (t.contains('transit')) return 'Transit';
    if (t.contains('student') || t.contains('study')) return 'Study';
    return 'Tourism';
  }

  int get _validityDays => visaValidityDays(_type?.validity ?? '', fallback: 90);

  int get _stayDays => visaValidityDays(_type?.stay ?? '', fallback: _validityDays).clamp(1, _validityDays);

  Future<void> _pickType() async {
    if (_d.visaTypes.length < 2) return;
    final t = await showVisaSheet<VisaTypeEntity>(
      context,
      VisaOptionList<VisaTypeEntity>(options: _d.visaTypes, labelOf: (t) => t.title, selected: _type),
    );
    if (t != null) setState(() => _type = t);
  }

  Future<void> _pickEnter() async {
    final d = await showVisaSheet<DateTime>(
      context,
      VisaDatePickerSheet(
        initial: _enter,
        firstDate: DateUtils.dateOnly(_visaOn),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      ),
      showHandle: false,
    );
    if (d != null) setState(() => _enter = d);
  }

  void _openTracker(VisaPortalStatus portal) {
    showVisaSheet<void>(context, VisaTrackerSheet(country: _country, portal: portal));
  }

  void _start() {
    final type = _type;
    if (type == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VisaApplyFlowScreen(
          destination: _d,
          visaType: type,
          travellerCount: _travellers,
          travelDate: _enter,
          employment: _employmentStatus,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final portal = VisaPortalStatus.from(_d.appInsights, _country);
    final faqs = _allFaqs
        .where((f) =>
            _faqQuery.isEmpty ||
            f['q']!.toLowerCase().contains(_faqQuery) ||
            f['a']!.toLowerCase().contains(_faqQuery))
        .toList();

    return Scaffold(
      backgroundColor: context.tPage(Colors.white),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            _tabs(),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeyedSubtree(
                      key: _keys[_Tab.price],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _title('General info'),
                          _generalInfo(),
                          const SizedBox(height: 20),
                          _title('Price Details'),
                          _priceDetails(),
                          _priceIncludes(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    KeyedSubtree(
                      key: _keys[_Tab.document],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [_title('Required Document'), _documents()],
                      ),
                    ),
                    const SizedBox(height: 20),
                    KeyedSubtree(
                      key: _keys[_Tab.timeline],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _title("Your visa's timeline"),
                          _timeline(portal),
                          ..._intelligence(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    KeyedSubtree(
                      key: _keys[_Tab.faqs],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _title('Frequently asked questions'),
                          _faqSearch(),
                          const SizedBox(height: 10),
                          if (faqs.isEmpty)
                            Text('No matching questions', style: visaText(10, color: VisaColors.text))
                          else
                            for (final f in faqs) _faq(f['q']!, f['a']!),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back, color: context.tFg(VisaColors.title)),
            onPressed: () => Navigator.pop(context),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                VisaFlag(countryCode: _d.countryCode, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('$_country visa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.goblinOne(fontSize: 14, color: context.tFg(VisaColors.title), letterSpacing: 0.5)),
                ),
                GestureDetector(
                  onTap: _pickType,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.tBg(const Color(0xFF9BD8F3)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_purpose, style: visaText(9, weight: FontWeight.w600, color: Colors.white)),
                        if (_d.visaTypes.length > 1)
                          Icon(Icons.keyboard_arrow_down, size: 12, color: context.tFg(Colors.white)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _tabs() {
    // const labels = {_Tab.price: 'Price', _Tab.document: 'Document', _Tab.timeline: 'Timeline'};
    const labels = {_Tab.price: 'Price', _Tab.document: 'Document', _Tab.timeline: 'Timeline', _Tab.faqs: 'FAQs'};
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tLine(Color(0xFFE5E7EB)), width: 3)),
      ),
      child: Row(
        children: [
          for (final t in _Tab.values)
            Expanded(
              child: InkWell(
                onTap: () => _jump(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: context.tLine(t == _tab ? VisaColors.primary : Colors.transparent), width: 2),
                    ),
                  ),
                  child: Text(
                    labels[t]!,
                    textAlign: TextAlign.center,
                    style: visaText(10,
                        weight: t == _tab ? FontWeight.w600 : FontWeight.w500,
                        color: t == _tab ? VisaColors.primary : VisaColors.text),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: visaText(13, weight: FontWeight.w600, color: VisaColors.title)),
      );

  Widget _grey({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: context.tBg(VisaColors.surface), borderRadius: BorderRadius.circular(8)),
        child: child,
      );

  Widget _whiteBox({required Widget child, EdgeInsets padding = const EdgeInsets.all(10)}) => GlassCard(borderRadius: BorderRadius.circular(6), child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: context.tLine(const Color(0xFFE5E7EB))),
        ),
        child: child,
      ));

  Widget _generalInfo() {
    final type = _type;
    final kind = type == null ? VisaKind.eVisa : _d.kindOf(type);
    final validTill = _enter.add(Duration(days: _validityDays - 1));
    final returnOn = _enter.add(Duration(days: _stayDays - 1));
    final window = DateFormat("d MMM, ''yy");
    final fraction = (_stayDays / _validityDays).clamp(0.35, 1.0);

    return _grey(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _infoBox('VISA PROCESS', kind == VisaKind.sticker ? 'Embassy' : 'Digital')),
              const SizedBox(width: 8),
              Expanded(
                child: _infoBox(
                  'NUMBER OF ENTRIES',
                  (type?.entry.trim().isNotEmpty ?? false) ? type!.entry.trim() : 'Single',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('VISA VALID WINDOW', style: visaText(7.5, weight: FontWeight.w500, color: VisaColors.text)),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(window.format(_enter).toUpperCase(), style: visaText(8.5, color: VisaColors.text)),
              const Expanded(child: _DashedLine(label: 'TO')),
              Text(window.format(validTill).toUpperCase(), style: visaText(8.5, color: VisaColors.text)),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickEnter,
            child: Container(
              height: 30,
              decoration: BoxDecoration(color: context.tBg(const Color(0xFFCDEBF8)), borderRadius: BorderRadius.circular(6)),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction,
                  heightFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: context.tBg(const Color(0xFF4FA3D9)), borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: context.tBg(Colors.white.withOpacity(0.25)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Icon(Icons.arrow_forward, size: 12, color: context.tFg(Colors.white)),
                        ),
                        Expanded(
                          child: Text('$_stayDays Days Stay',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: visaText(8.5, weight: FontWeight.w500, color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              GestureDetector(
                onTap: _pickEnter,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: 'Enter ', style: visaText(9, color: VisaColors.text)),
                  TextSpan(
                      text: DateFormat('d MMM').format(_enter),
                      style: visaText(9, weight: FontWeight.w600, color: VisaColors.primary)),
                ])),
              ),
              const Spacer(),
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Return ', style: visaText(9, color: VisaColors.text)),
                TextSpan(
                    text: DateFormat('d MMM').format(returnOn),
                    style: visaText(9, weight: FontWeight.w600, color: VisaColors.primary)),
              ])),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoBox(String label, String value) => _whiteBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: visaText(7.5, weight: FontWeight.w500, color: VisaColors.text)),
            const SizedBox(height: 3),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: visaText(11, weight: FontWeight.w500, color: VisaColors.title)),
          ],
        ),
      );

  /// Every amount in the breakdown, worked out once so each row and the
  /// total come from the same numbers. Mirrors what checkout charges
  /// (VisaPricing.totalInr / VisaCheckoutScreen): visa services charge per
  /// traveller × travellers, plus the API's per-traveller tax (`taxInr`, in
  /// `taxCurrency`) × travellers. Insurance is optional and only chosen at
  /// checkout, so it is shown as an estimate and NOT added to the total.
  ///
  /// The per-traveller amount is converted and rounded first and the total
  /// is that rounded figure × travellers, so the rows always add up exactly
  /// to the total shown (no ±1 rounding drift).
  _VisaPriceBreakdown? get _breakdown {
    final type = _type;
    if (type == null) return null;
    final feeCurrency = type.feesCurrency.toUpperCase();
    final preferred = CurrencyConverter.getPreferredCurrency().toUpperCase();

    // 1 unit of the fee currency in the preferred currency. Both converters
    // return 1.0 when they have no rate — then stay in the fee's currency
    // rather than show a wrong symbol.
    double fx = 1;
    var displayCurrency = feeCurrency;
    if (feeCurrency != preferred) {
      final rate = CurrencyConverter.convert(amount: 1, fromCurrency: feeCurrency, toCurrency: preferred);
      if (rate != 1) {
        fx = rate;
        displayCurrency = preferred;
      }
    }

    final perTraveller = (type.feesInr.toDouble() * fx).roundToDouble();
    final serviceTotal = perTraveller * _travellers;

    // Tax per traveller, converted into the same currency as the charge so
    // it can be added to the total. With no rate between the two, it is
    // shown in its own currency and kept out of the total (never summed
    // across currencies).
    final taxCurrency = type.taxCurrency.trim().isEmpty ? 'INR' : type.taxCurrency.toUpperCase();
    final taxOriginal = type.taxInr.toDouble();
    var taxFx = 1.0;
    var taxCombined = true;
    if (taxOriginal > 0 && taxCurrency != displayCurrency) {
      final rate = CurrencyConverter.convert(amount: 1, fromCurrency: taxCurrency, toCurrency: displayCurrency);
      if (rate != 1) {
        taxFx = rate;
      } else {
        taxCombined = false;
      }
    }
    final taxRowCurrency = taxCombined ? displayCurrency : taxCurrency;
    final taxPerTraveller = (taxOriginal * taxFx).roundToDouble();
    final taxTotal = taxPerTraveller * _travellers;
    final total = serviceTotal + (taxCombined ? taxTotal : 0);

    // Insurance is priced in INR.
    final insFx = preferred == 'INR'
        ? 1.0
        : CurrencyConverter.convert(amount: 1, fromCurrency: 'INR', toCurrency: preferred);
    final insCurrency = (preferred == 'INR' || insFx != 1) ? preferred : 'INR';
    final insPerDay = (VisaInsurancePlan.perDayInr * (insCurrency == 'INR' ? 1 : insFx)).roundToDouble();
    final insEstimate = insPerDay * _stayDays * _travellers;

    return _VisaPriceBreakdown(
      isFree: type.isFree,
      feeCurrency: feeCurrency,
      feeOriginal: type.feesInr.toDouble(),
      fx: fx,
      currency: displayCurrency,
      perTraveller: perTraveller,
      travellers: _travellers,
      serviceTotal: serviceTotal,
      taxCurrency: taxRowCurrency,
      taxOriginalCurrency: taxCurrency,
      taxOriginal: taxOriginal,
      taxFx: taxFx,
      taxPerTraveller: taxPerTraveller,
      taxTotal: taxTotal,
      taxCombined: taxCombined,
      total: total,
      insuranceCurrency: insCurrency,
      insurancePerDay: insPerDay,
      insuranceDays: _stayDays,
      insuranceEstimate: insEstimate,
    );
  }

  String _fmt(double amount, String currency) => currency.toUpperCase() ==
          CurrencyConverter.getPreferredCurrency().toUpperCase()
      ? visaMoney(amount)
      : CurrencyConverter.format(amount, currency);

  Widget _priceRow(String label, String value,
      {String? sub, IconData? icon, bool muted = false, bool bold = false}) {
    final color = muted ? VisaColors.text : VisaColors.title;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 12, color: context.tFg(muted ? VisaColors.text : VisaColors.primary)),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: visaText(bold ? 11 : 9.5,
                        weight: bold ? FontWeight.w600 : FontWeight.w400, color: color)),
                if (sub != null) Text(sub, style: visaText(8, color: VisaColors.text)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(value,
              style: visaText(bold ? 12 : 10,
                  weight: bold ? FontWeight.w700 : FontWeight.w600,
                  color: bold ? VisaColors.green : color)),
        ],
      ),
    );
  }

  Widget _priceDetails() {
    final b = _breakdown;
    final travellerWord = _travellers == 1 ? 'traveller' : 'travellers';
    return _grey(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
            child: Row(
              children: [
                Icon(Icons.person, size: 16, color: context.tFg(VisaColors.title)),
                const SizedBox(width: 8),
                Text('Travellers', style: visaText(11, weight: FontWeight.w500, color: VisaColors.title)),
                const Spacer(),
                _stepButton(Icons.remove, _travellers > 1 ? () => setState(() => _travellers--) : null),
                SizedBox(
                  width: 24,
                  child: Text('$_travellers',
                      textAlign: TextAlign.center, style: visaText(10, weight: FontWeight.w600)),
                ),
                _stepButton(Icons.add, _travellers < 9 ? () => setState(() => _travellers++) : null),
              ],
            ),
          ),
          _whiteBox(
            child: b == null
                ? _priceRow('Total Amount', '—', bold: true)
                : Column(
                    children: [
                      // 1. Per-traveller charge, with its source currency when converted.
                      _priceRow(
                        'Visa services charge',
                        b.isFree ? 'Free' : _fmt(b.perTraveller, b.currency),
                        icon: Icons.account_balance,
                        sub: b.isFree
                            ? 'per traveller'
                            : (b.currency != b.feeCurrency
                                ? 'per traveller · ${CurrencyConverter.format(b.feeOriginal, b.feeCurrency)}'
                                    ' @ 1 ${b.feeCurrency} = ${CurrencyConverter.format(b.fx, b.currency)}'
                                : 'per traveller'),
                      ),
                      // 2. × travellers.
                      if (!b.isFree)
                        _priceRow(
                          '× $_travellers $travellerWord',
                          _fmt(b.serviceTotal, b.currency),
                          sub: '${_fmt(b.perTraveller, b.currency)} × $_travellers',
                          icon: Icons.groups_outlined,
                        ),
                      // 3. Tax per traveller × travellers.
                      if (b.taxOriginal > 0)
                        _priceRow(
                          'Taxes',
                          _fmt(b.taxTotal, b.taxCurrency),
                          icon: Icons.receipt_long_outlined,
                          sub: [
                            '${_fmt(b.taxPerTraveller, b.taxCurrency)} × $_travellers',
                            if (b.taxCombined && b.taxOriginalCurrency != b.taxCurrency)
                              '${CurrencyConverter.format(b.taxOriginal, b.taxOriginalCurrency)}'
                                  ' @ 1 ${b.taxOriginalCurrency} = ${CurrencyConverter.format(b.taxFx, b.taxCurrency)}',
                            if (!b.taxCombined) 'not added to total: no exchange rate',
                          ].join(' · '),
                        ),
                      // 4. Optional insurance — estimate only, not in the total.
                      _priceRow(
                        'Travel insurance (optional)',
                        'Not included',
                        icon: Icons.health_and_safety_outlined,
                        muted: true,
                        sub: '${_fmt(b.insurancePerDay, b.insuranceCurrency)}/day per traveller'
                            ' · ≈ ${_fmt(b.insuranceEstimate, b.insuranceCurrency)}'
                            ' for $_stayDays days × $_travellers · add at checkout',
                      ),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: _DashedLine()),
                      _priceRow(
                        'Total Amount',
                        b.total <= 0 ? 'Free' : _fmt(b.total, b.currency),
                        sub: b.total <= 0
                            ? null
                            : (b.taxOriginal > 0 && b.taxCombined
                                ? 'Visa services charge + taxes for $_travellers $travellerWord'
                                : 'Visa services charge for $_travellers $travellerWord'),
                        bold: true,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// "<Country> visa price includes:" — the admin's own list
  /// (`price_includes_items`) when set, otherwise the parts the Price
  /// Details card actually adds up, so it never lists a fee we don't charge.
  Widget _priceIncludes() {
    final b = _breakdown;
    final items = _d.priceIncludesItems.where((i) => i.trim().isNotEmpty).toList();
    if (items.isEmpty && b != null) {
      if (!b.isFree) items.add('Visa services charge');
      if (b.taxOriginal > 0 && b.taxCombined) items.add('Taxes');
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _whiteBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$_country visa price includes:',
                style: visaText(10.5, weight: FontWeight.w600, color: VisaColors.title)),
            const SizedBox(height: 6),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.check_circle, size: 11, color: context.tFg(VisaColors.green)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(item.trim(), style: visaText(9.5, color: VisaColors.title))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepButton(IconData icon, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: context.tBg(Colors.white),
            shape: BoxShape.circle,
            border: Border.all(color: context.tLine(const Color(0xFFE5E7EB))),
          ),
          child: Icon(icon, size: 11, color: context.tFg(onTap == null ? VisaColors.stroke : VisaColors.title)),
        ),
      );

  Widget _documents() {
    final user = di.sl<PreferencesManager>().getUserData() ?? {};
    final name = (user['name'] ?? '').toString().trim();
    // The chips pick the occupation; dashboard documents are tagged with one
    // (or "All"), so only that occupation's documents + the common ones show.
    // Destinations without tagged documents fall back to the plain list.
    final List<(String, String)> docs;
    if (_d.requiredDocuments.isNotEmpty) {
      docs = [
        for (final doc in _d.documentsFor(visaOccupationFor(_employmentStatus)))
          (doc.label, doc.description),
      ];
    } else {
      final items = _d.requirementsItems.isEmpty ? const ['Passport'] : _d.requirementsItems;
      docs = [for (final i in items) (i, '')];
    }

    return _grey(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
            child: Text(name.isEmpty ? 'Traveller 1' : name,
                style: visaText(11, weight: FontWeight.w600, color: VisaColors.title)),
          ),
          SizedBox(
            height: 26,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _employment.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final (label, icon, color) = _employment[i];
                final selected = label == _employmentStatus;
                return GestureDetector(
                  onTap: () => setState(() => _employmentStatus = label),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: context.tBg(selected ? VisaColors.primarySoft : Colors.white),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: context.tLine(selected ? VisaColors.primary : const Color(0xFFE5E7EB))),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, size: 11, color: context.tFg(color)),
                        const SizedBox(width: 4),
                        Text(label, style: visaText(8.5, weight: FontWeight.w500, color: VisaColors.title)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          _whiteBox(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                InkWell(
                  onTap: () => setState(() => _docsOpen = !_docsOpen),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Text('Required to apply',
                            style: visaText(10, weight: FontWeight.w500, color: VisaColors.title)),
                        const Spacer(),
                        Icon(_docsOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                            size: 18, color: context.tFg(VisaColors.text)),
                      ],
                    ),
                  ),
                ),
                if (_docsOpen)
                  if (docs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      child: Text('No documents listed for $_employmentStatus',
                          style: visaText(9, color: VisaColors.text)),
                    )
                  else
                    for (final (label, description) in docs) _docRow(label, description: description),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _docRow(String doc, {String description = ''}) {
    final ticked = _ticked.contains(doc);
    final isPassport = doc.toLowerCase().trim() == 'passport';
    return InkWell(
      onTap: () => setState(() => ticked ? _ticked.remove(doc) : _ticked.add(doc)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: context.tBg(ticked ? VisaColors.primary : Colors.white),
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: context.tLine(ticked ? VisaColors.primary : VisaColors.stroke)),
              ),
              child: ticked ? Icon(Icons.check, size: 10, color: context.tFg(Colors.white)) : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc, style: visaText(9.5, weight: FontWeight.w500, color: VisaColors.title)),
                  if (description.trim().isNotEmpty)
                    Text(description.trim(), style: visaText(8, color: VisaColors.text))
                  else if (isPassport)
                    Text('The page with your photo & personal details',
                        style: visaText(8, color: VisaColors.text)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeline(VisaPortalStatus? portal) {
    final visaOn = DateFormat('d MMM, h:mm a').format(_visaOn);
    return Column(
      children: [
        _step(1, 'Apply now', 'Only pay the visa services charge when you submit.'),
        _step(2, 'Your document are verified', 'Wander Nova performs extensive checks before submitting.'),
        _step(
          3,
          'Your visa gets processed',
          // 'We track government portals in real time',
          'We track status',
          // extra: Column(
          //   children: [
          //     if (portal != null && portal.uptimePercent != null) ...[
          //       const SizedBox(height: 10),
          //       GestureDetector(
          //         onTap: () => _openTracker(portal),
          //         child: Container(
          //           padding: const EdgeInsets.all(10),
          //           decoration: BoxDecoration(
          //             color: VisaColors.primarySoft,
          //             borderRadius: BorderRadius.circular(8),
          //           ),
          //           child: Row(
          //             children: [
          //               Expanded(
          //                 child: Column(
          //                   crossAxisAlignment: CrossAxisAlignment.start,
          //                   children: [
          //                     Row(
          //                       children: [
          //                         VisaFlag(countryCode: _d.countryCode, size: 12),
          //                         const SizedBox(width: 6),
          //                         Text(portal.name,
          //                             style: visaText(10, weight: FontWeight.w600, color: VisaColors.title)),
          //                       ],
          //                     ),
          //                     const SizedBox(height: 4),
          //                     Text(
          //                       '${visaPercent(portal.uptimePercent!)} uptime in last '
          //                       '${portal.daily.isEmpty ? 90 : portal.daily.length} days',
          //                       style: visaText(9,
          //                           weight: FontWeight.w500,
          //                           color: VisaColors.primary,
          //                           decoration: TextDecoration.underline),
          //                     ),
          //                   ],
          //                 ),
          //               ),
          //               const Icon(Icons.chevron_right, size: 18, color: VisaColors.primary),
          //             ],
          //           ),
          //         ),
          //       ),
          //     ],
          //     const SizedBox(height: 12),
          //     _TimelineCalendar(from: DateTime.now(), to: _visaOn),
          //   ],
          // ),
        ),
        _step(4, 'Visa Delivered', 'Once the authorities approve, your visa is sent to your inbox and app.\nHelpline support throughout.', last: true),
        // _step(4, 'Visa on $visaOn', 'Delivered straight to you', last: true),
        // _step(4, 'Visa on $visaOn', 'Delivered straight to your inbox and WhatsApp', last: true),
      ],
    );
  }

  Widget _step(int n, String title, String subtitle, {Widget? extra, bool last = false}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: context.tBg(VisaColors.primary), borderRadius: BorderRadius.circular(3)),
                  child: Text('$n', style: visaText(9, weight: FontWeight.w700, color: Colors.white)),
                ),
                if (!last)
                  // A painter, not a LayoutBuilder: this sits inside IntrinsicHeight.
                  const Expanded(child: CustomPaint(size: Size(1, double.infinity), painter: _VerticalDashPainter())),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: visaText(11, weight: FontWeight.w600, color: VisaColors.title)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: visaText(8.5, color: VisaColors.text)),
                  if (extra != null) extra,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Processing time intelligence": only from admin-entered stats.
  List<Widget> _intelligence() {
    final insights = _d.appInsights;
    final forecast = (insights['forecast'] as List?)
            ?.whereType<Map>()
            .map((f) => (
                  label: (f['label'] ?? '').toString(),
                  percent: (num.tryParse('${f['percent']}') ?? 0).toDouble().clamp(0, 100).toDouble(),
                ))
            .where((f) => f.label.isNotEmpty)
            .toList() ??
        const [];
    final bestDays = (insights['best_days'] as List?)
            ?.map((v) => (num.tryParse('$v') ?? 0).toDouble().clamp(0, 100).toDouble())
            .toList() ??
        const <double>[];
    if (forecast.isEmpty && bestDays.length != 7) return const [];
    final sample = insights['forecast_sample_size'];

    return [
      const SizedBox(height: 20),
      Text('Processing time intelligence', style: visaText(13, weight: FontWeight.w600, color: VisaColors.title)),
      if (sample != null)
        Text('Data across last ${NumberFormat.decimalPattern('en_IN').format(num.tryParse('$sample') ?? 0)} visas',
            style: visaText(8.5, color: VisaColors.text)),
      const SizedBox(height: 10),
      if (forecast.isNotEmpty)
        _whiteBox(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Visa Arrival Forecast', style: visaText(10, weight: FontWeight.w600, color: VisaColors.title)),
              const SizedBox(height: 10),
              for (var i = 0; i < forecast.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  decoration: BoxDecoration(
                    color: i == 0 ? VisaColors.primarySoft : null,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(forecast[i].label,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: visaText(8.5, weight: i == 0 ? FontWeight.w600 : FontWeight.w400)),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: forecast[i].percent / 100,
                            minHeight: 5,
                            backgroundColor: context.tBg(const Color(0xFFE5F3FA)),
                            valueColor: const AlwaysStoppedAnimation(Color(0xFF4FA3D9)),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text('${forecast[i].percent.round()}%',
                            textAlign: TextAlign.right, style: visaText(8.5, color: VisaColors.title)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      if (bestDays.length == 7) ...[
        const SizedBox(height: 10),
        _whiteBox(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Best time of the week to apply',
                  style: visaText(10, weight: FontWeight.w600, color: VisaColors.title)),
              Text('Days that yield the fastest turn-around time', style: visaText(7.5, color: VisaColors.text)),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Text(const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][i],
                              style: visaText(8.5, color: VisaColors.text)),
                          const SizedBox(height: 8),
                          _DayBar(value: bestDays[i] / 100),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ];
  }

  /// The admin's FAQs (`_d.faqs`) first, then the app's own general ones
  /// for any question the admin hasn't already covered. The app's answers
  /// are built only from this destination's data and deliberately never
  /// mention a price or a date — those live in Price Details and the
  /// bottom bar, so an FAQ can never contradict them.
  List<Map<String, String>> get _allFaqs {
    final type = _type;
    final kind = type == null ? VisaKind.eVisa : _d.kindOf(type);
    final isEvisa = kind != VisaKind.sticker;

    final commonDocs = _d.requiredDocuments.isNotEmpty
        ? [for (final d in _d.documentsFor('')) d.label]
        : _d.requirementsItems;
    final hasOccupationDocs = _d.requiredDocuments.any((d) => !d.forEveryone);
    final typeTitles = [
      for (final t in _d.visaTypes)
        if (t.title.trim().isNotEmpty) t.title.trim()
    ];

    final defaults = <Map<String, String>>[
      {
        'q': 'Do Indians need a visa for $_country?',
        'a': 'Yes. Indian passport holders can apply a visa to visit $_country. '
            '${isEvisa ? 'It is an e-visa, so you can apply online without visiting an embassy.' : 'It is a sticker visa, processed through the embassy, and we guide you through every step.'}',
      },
      if (typeTitles.length > 1)
        {
          'q': 'Which $_country visa types can I apply for?',
          'a': 'You can apply for: ${typeTitles.join(', ')}. '
              'Pick the one that matches your trip from the tag next to the country name at the top of this page.',
        },
      {
        'q': 'How long does the $_country visa take?',
        'a': 'Processing time is set by the $_country authorities and depends on the visa type. '
            'The estimated processing time for the visa you selected is shown at the bottom of this page before you apply.',
      },
      {
        'q': 'Which documents do I need for a $_country visa?',
        'a': [
          // commonDocs.isEmpty ? 'You need a valid passport.' : 'You need: ${commonDocs.join(', ')}.',
          // commonDocs.isEmpty ? 'You need a valid passport.' : 'You need: ${commonDocs.join(', ')}.',
          if (hasOccupationDocs)
            'Some documents depend on your employment. Select Employed, Self Employed, Not Working or Student in the Required Document section to see the full list for you.',
        ].join(' '),
      },
      {
        'q': 'How do I apply for a $_country visa?',
        'a': 'Tap Start Now, fill in your travel and traveller details, and upload your documents. '
            'Our team checks everything before it is submitted, then keeps you updated until your visa is delivered to your inbox and the app.',
      },
      {
        'q': 'Can I apply for my family or group together?',
        'a': 'Yes. Use the Travellers selector in Price Details to add up to 9 travellers to one application. '
            'Each traveller needs their own documents.',
      },
      {
        'q': 'Can I track my $_country visa application?',
        'a': 'Yes. After payment you can follow every step of your application from its status page and from My Bookings. ',
      },
    ];

    String norm(String v) => v.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final adminFaqs = _d.faqs
        .where((f) => (f['q'] ?? '').trim().isNotEmpty && (f['a'] ?? '').trim().isNotEmpty)
        .toList();
    final seen = {for (final f in adminFaqs) norm(f['q']!)};
    return [
      ...adminFaqs,
      for (final f in defaults)
        if (seen.add(norm(f['q']!))) f,
    ];
  }

  Widget _faqSearch() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.tBg(Colors.white),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.tLine(const Color(0xFFD1D5DB))),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 16, color: context.tFg(VisaColors.text)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => _faqQuery = v.trim().toLowerCase()),
              style: visaText(10, color: VisaColors.title),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                hintText: 'Search question',
                hintStyle: visaText(9.5, color: VisaColors.text),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _faq(String q, String a) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.tLine(const Color(0xFFE5E7EB)))),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: _FaqTile(question: q, answer: a),
      ),
    );
  }

  /// "Visa in 5 working days" from the visa type's processing time, or the
  /// destination's own processing text when it can't be parsed.
  String get _processingHeadline {
    final p = _processing;
    final raw = (_type?.processing ?? '').trim().isNotEmpty ? _type!.processing.trim() : _d.processingTime.trim();
    final est = visaProcessingEstimate(p, raw);
    if (est.isEmpty) return 'Processing time shared on apply';
    if (est == 'Instant') return 'Instant visa';
    return p != null ? 'Visa in $est' : 'Processing: $est';
  }

  Widget _bottomBar() {
    return SafeArea(
      top: false,
      child: GlassCard(borderRadius: BorderRadius.circular(8), margin: const EdgeInsets.fromLTRB(16, 4, 16, 12), child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: context.tBg(Colors.white),
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 12, offset: Offset(0, 2))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_processingHeadline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: visaText(11, weight: FontWeight.w700, color: VisaColors.title)),
                  Text('Estimated processing time',
                      style: visaText(9.5, weight: FontWeight.w600, color: VisaColors.primary)),
                ],
              ),
            ),
            SizedBox(
              width: 150,
              height: 38,
              child: ElevatedButton(
                onPressed: _type == null ? null : _start,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tBg(VisaColors.cta),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: Text('START NOW', style: visaText(12, weight: FontWeight.w700, color: Colors.white)),
              ),
            ),
          ],
        ),
      )),
    );
  }
}

/// Month of the processing window: days from applying to the visa date in
/// blue, the visa date as a filled circle ("Auto calculated").
class _TimelineCalendar extends StatelessWidget {
  final DateTime from;
  final DateTime to;
  const _TimelineCalendar({required this.from, required this.to});

  @override
  Widget build(BuildContext context) {
    final start = DateUtils.dateOnly(from);
    final end = DateUtils.dateOnly(to);
    final month = DateTime(end.year, end.month);
    final lead = month.weekday % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final rows = ((lead + days) / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final h in const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
              Expanded(child: Center(child: Text(h, style: visaText(8.5, color: VisaColors.text)))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(DateFormat('MMMM, yyyy').format(month),
                style: visaText(11, weight: FontWeight.w700, color: VisaColors.title)),
            const Spacer(),
            Text('Auto calculated', style: visaText(8, color: VisaColors.text)),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(child: _cell(r * 7 + c - lead + 1, days, month, start, end)),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day, int days, DateTime month, DateTime start, DateTime end) {
    if (day < 1 || day > days) return const SizedBox(height: 28);
    final d = DateTime(month.year, month.month, day);
    final isEnd = d == end;
    final inWindow = !d.isBefore(start) && d.isBefore(end);
    return SizedBox(
      height: 28,
      child: Center(
        child: Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: isEnd ? const BoxDecoration(color: VisaColors.primary, shape: BoxShape.circle) : null,
          child: Text(
            '$day',
            style: visaText(10,
                weight: isEnd || inWindow ? FontWeight.w600 : FontWeight.w400,
                color: isEnd ? Colors.white : (inWindow ? VisaColors.primary : VisaColors.title)),
          ),
        ),
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  final double value;
  const _DayBar({required this.value});

  @override
  Widget build(BuildContext context) {
    const height = 90.0;
    final dot = (height - 10) * (1 - value.clamp(0.0, 1.0));
    return SizedBox(
      width: 12,
      height: height,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: 8,
            decoration: BoxDecoration(color: context.tBg(const Color(0xFFE5F3FA)), borderRadius: BorderRadius.circular(4)),
          ),
          Positioned(
            top: dot + 5,
            bottom: 0,
            child: Container(
              width: 8,
              decoration: BoxDecoration(color: context.tBg(const Color(0xFFBFE2F5)), borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Positioned(
            top: dot,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: context.tBg(const Color(0xFF3B82F6)),
                shape: BoxShape.circle,
                border: Border.all(color: context.tLine(Colors.white), width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDashPainter extends CustomPainter {
  const _VerticalDashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = VisaColors.stroke
      ..strokeWidth = 1;
    for (double y = 4; y < size.height - 2; y += 6) {
      canvas.drawLine(Offset(size.width / 2, y), Offset(size.width / 2, y + 3), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DashedLine extends StatelessWidget {
  final String? label;
  const _DashedLine({this.label});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      final count = (c.maxWidth / 6).floor().clamp(0, 400);
      final dashes = List.generate(count, (_) => Container(width: 3, height: 1, color: context.tBg(VisaColors.stroke)));
      final line = Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: dashes);
      if (label == null) return Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: line);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Stack(
          alignment: Alignment.center,
          children: [
            line,
            Container(
              color: context.tBg(VisaColors.surface),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(label!, style: visaText(7, color: VisaColors.text)),
            ),
          ],
        ),
      );
    });
  }
}

/// One computed set of numbers behind the Price Details card.
class _VisaPriceBreakdown {
  final bool isFree;
  /// Currency the API quotes the fee in, and that raw amount.
  final String feeCurrency;
  final double feeOriginal;
  /// 1 [feeCurrency] in [currency] (1 when not converted).
  final double fx;
  /// Currency every amount below is shown in.
  final String currency;
  final double perTraveller;
  final int travellers;
  final double serviceTotal;
  /// Currency the tax row is shown in ([currency] when converted, else the
  /// tax's own currency), and the API's raw tax per traveller.
  final String taxCurrency;
  final String taxOriginalCurrency;
  final double taxOriginal;
  final double taxFx;
  final double taxPerTraveller;
  final double taxTotal;
  /// Whether [taxTotal] is part of [total] (false only with no exchange rate).
  final bool taxCombined;
  final double total;
  final String insuranceCurrency;
  final double insurancePerDay;
  final int insuranceDays;
  final double insuranceEstimate;

  const _VisaPriceBreakdown({
    required this.isFree,
    required this.feeCurrency,
    required this.feeOriginal,
    required this.fx,
    required this.currency,
    required this.perTraveller,
    required this.travellers,
    required this.serviceTotal,
    required this.taxCurrency,
    required this.taxOriginalCurrency,
    required this.taxOriginal,
    required this.taxFx,
    required this.taxPerTraveller,
    required this.taxTotal,
    required this.taxCombined,
    required this.total,
    required this.insuranceCurrency,
    required this.insurancePerDay,
    required this.insuranceDays,
    required this.insuranceEstimate,
  });
}

/// One FAQ row: question with a round "+" that turns into "×" while open.
class _FaqTile extends StatefulWidget {
  final String question;
  final String answer;
  const _FaqTile({required this.question, required this.answer});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      key: PageStorageKey('faq_${widget.question}'),
      dense: true,
      tilePadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      childrenPadding: const EdgeInsets.fromLTRB(2, 0, 40, 12),
      expandedAlignment: Alignment.centerLeft,
      onExpansionChanged: (v) => setState(() => _open = v),
      title: Text(widget.question, style: visaText(10.5, weight: FontWeight.w600, color: VisaColors.title)),
      trailing: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: context.tBg(const Color(0xFFE5F0FA)), shape: BoxShape.circle),
        child: AnimatedRotation(
          turns: _open ? 0.125 : 0,
          duration: const Duration(milliseconds: 200),
          child: Icon(Icons.add, size: 16, color: context.tFg(VisaColors.title)),
        ),
      ),
      children: [Text(widget.answer, style: visaText(9.5, color: VisaColors.text, height: 1.5))],
    );
  }
}
