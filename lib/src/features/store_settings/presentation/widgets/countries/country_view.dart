import 'package:auto_route/auto_route.dart';
import 'package:flag/flag_widget.dart';
import 'package:flutter/material.dart';
import 'package:medusa_admin/src/core/extensions/context_extension.dart';
import 'package:medusa_admin/src/core/extensions/string_extension.dart';
import 'package:medusa_admin/src/features/search/presentation/widgets/search_text_field.dart';
import 'package:medusa_admin/src/features/regions/data/models/select_country_req.dart';
import 'package:medusa_admin/src/features/store_settings/presentation/widgets/countries/components/countries.dart';
import 'package:medusa_admin_dart_client/medusa_admin_dart_client_v2.dart';
import 'package:medusa_admin/src/core/extensions/text_style_extension.dart';

@RoutePage()
class SelectCountryView extends StatefulWidget {
  const SelectCountryView({super.key, this.selectCountryReq});
  final SelectCountryReq? selectCountryReq;

  @override
  State<SelectCountryView> createState() => _SelectCountryViewState();
}

class _SelectCountryViewState extends State<SelectCountryView> {
  final searchFocusNode = FocusNode();
  final searchCtrl = TextEditingController();
  List<Country> countriesList = [];
  List<Country> selectedCountries = [];
  late SelectCountryReq selectCountryOptions;
  List<String> get disabledCountriesIso =>
      selectCountryOptions.disabledCountriesIso2;
  bool get multipleSelect => selectCountryOptions.multipleSelect;
  @override
  void initState() {
    countriesList.addAll(countries);
    selectCountryOptions = widget.selectCountryReq ?? const SelectCountryReq();
    selectedCountries.addAll(selectCountryOptions.selectedCountries);
    countriesList.sort((a, b) => a.displayOnStore
        .toLowerCase()
        .compareTo(b.displayOnStore.toLowerCase()));
    searchCtrl.addListener(() => search());
    super.initState();
  }

  @override
  void dispose() {
    searchFocusNode.dispose();
    searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediumTextStyle = context.bodyMedium;
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: multipleSelect
            ? Text(
                'Select Countries ${selectedCountries.isNotEmpty ? '(${selectedCountries.length})' : ''}')
            : const Text('Select Country'),
        actions: [
          TextButton(
              onPressed: selectedCountries.isEmpty
                  ? null
                  : () => context.maybePop(selectedCountries),
              child: const Text('Done'))
        ],
        bottom: PreferredSize(
            preferredSize: selectCountryOptions.disabledCountriesIso2.isNotEmpty
                ? const Size.fromHeight(kToolbarHeight * 2)
                : const Size.fromHeight(kToolbarHeight),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  height: kToolbarHeight,
                  child: Row(
                    children: [
                      Expanded(
                          child: SearchTextField(
                        hintText:
                            'Search for country name, code, iso2, and iso3',
                        focusNode: searchFocusNode,
                        controller: searchCtrl,
                        fillColor: context.theme.scaffoldBackgroundColor,
                      )),
                      AnimatedCrossFade(
                          firstChild: TextButton(
                              onPressed: () {
                                searchFocusNode.unfocus();
                                searchCtrl.clear();
                                setState(() {});
                              },
                              child: const Text('Cancel')),
                          secondChild: const SizedBox(),
                          crossFadeState: searchFocusNode.hasFocus
                              ? CrossFadeState.showFirst
                              : CrossFadeState.showSecond,
                          duration: const Duration(milliseconds: 200))
                    ],
                  ),
                ),
                if (selectCountryOptions.disabledCountriesIso2.isNotEmpty)
                  Container(
                    height: kToolbarHeight,
                    color: context.theme.appBarTheme.backgroundColor,
                    padding: const EdgeInsets.symmetric(
                        vertical: 12.0, horizontal: 8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.warning_rounded, color: Colors.amber),
                        const SizedBox(width: 6.0),
                        Flexible(
                            child: Text(
                          'Greyed out countries are selected in other regions',
                          style: mediumTextStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )),
                      ],
                    ),
                  ),
              ],
            )),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView.separated(
          separatorBuilder: (_, __) => const Divider(height: 0, indent: 16.0),
          itemCount: countriesList.length,
          itemBuilder: (context, index) {
            final country = countriesList[index];
            return CheckboxListTile(
              value: selectedCountries
                  .any((e) => e.iso2.toLowerCase() == country.iso2.toLowerCase()),
              enabled: !disabledCountriesIso.contains(country.iso2),
              onChanged: (val) {
                if (multipleSelect) {
                  if (val == true) {
                    if (!selectedCountries.any((e) =>
                        e.iso2.toLowerCase() == country.iso2.toLowerCase())) {
                      selectedCountries.add(country);
                    }
                  } else if (val == false) {
                    selectedCountries.removeWhere((e) =>
                        e.iso2.toLowerCase() == country.iso2.toLowerCase());
                  }
                } else {
                  if (val == true) {
                    selectedCountries = [country];
                  } else if (val == false) {
                    selectedCountries.removeWhere((e) =>
                        e.iso2.toLowerCase() == country.iso2.toLowerCase());
                  }
                }
                setState(() {});
              },
              title: Row(
                children: [
                  Flag.fromString(country.iso2, height: 15, width: 30),
                  const SizedBox(width: 8),
                  Expanded(child: Text(country.displayOnStore)),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: context.theme.cardColor,
            border: Border(
              top: BorderSide(
                color: context.theme.dividerColor.withValues(alpha: 0.4),
              ),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: selectedCountries.isEmpty
                  ? null
                  : () => context.maybePop(selectedCountries),
              icon: const Icon(Icons.check_rounded),
              label: Text(
                selectedCountries.isEmpty
                    ? 'Select at least 1 country'
                    : 'Done (${selectedCountries.length} selected)',
              ),
            ),
          ),
        ),
      ),
    );
  }

  void sort() {
    countriesList.sort((a, b) {
      if (selectCountryOptions.selectedCountries.contains(a)) {
        return -1;
      }
      return 0;
    });
  }

  void search() {
    if (searchCtrl.text.removeAllWhitespace.isNotEmpty) {
      final q = searchCtrl.text.trim().toLowerCase();
      countriesList = countries
          .where(
            (element) =>
                element.displayOnStore.toLowerCase().contains(q) ||
                element.iso2.toLowerCase().contains(q) ||
                element.iso3.toLowerCase().contains(q) ||
                element.numCode == q,
          )
          .toList();
    } else {
      countriesList = List<Country>.from(countries)
        ..sort((a, b) => a.displayOnStore
            .toLowerCase()
            .compareTo(b.displayOnStore.toLowerCase()));
    }
    setState(() {});
  }
}
