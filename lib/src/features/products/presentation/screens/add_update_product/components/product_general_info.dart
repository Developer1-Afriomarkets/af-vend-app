import 'dart:io';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import 'package:medusa_admin/src/core/constants/colors.dart';
import 'package:medusa_admin/src/core/extensions/context_extension.dart';
import 'package:medusa_admin/src/core/utils/custom_text_field.dart';
import 'package:medusa_admin_dart_client/medusa_admin_dart_client_v2.dart';
import 'package:flex_expansion_tile/flex_expansion_tile.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:medusa_admin/src/core/extensions/text_style_extension.dart';

class ProductGeneralInformation extends StatefulWidget {
  const ProductGeneralInformation({
    super.key,
    this.onSaved,
    this.controller,
    this.product,
  });
  final void Function(Product product)? onSaved;
  final FlexExpansionTileController? controller;
  final Product? product;

  @override
  State<ProductGeneralInformation> createState() =>
      _ProductGeneralInformationState();
}

class _ProductGeneralInformationState extends State<ProductGeneralInformation> {
  final titleCtrl = TextEditingController();
  final subtitleCtrl = TextEditingController();
  final handleCtrl = TextEditingController();
  final materialCtrl = TextEditingController();
  final descriptionCtrl = TextEditingController();
  bool discountable = false;
  ProductStatus status = ProductStatus.draft;
  final key = GlobalKey();

  @override
  void initState() {
    if (widget.product != null) {
      titleCtrl.text = widget.product!.title;
      subtitleCtrl.text = widget.product!.subtitle ?? '';
      handleCtrl.text = widget.product!.handle;
      materialCtrl.text = widget.product!.material ?? '';
      descriptionCtrl.text = widget.product!.description ?? '';
      discountable = widget.product!.discountable ?? false;
      status = widget.product!.status;
    }
    super.initState();
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    subtitleCtrl.dispose();
    handleCtrl.dispose();
    materialCtrl.dispose();
    descriptionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const manatee = ColorManager.manatee;
    final smallTextStyle = context.bodySmall;
    final largeTextStyle = context.bodyLarge;
    const space = Gap(12);
    return FlexExpansionTile(
      controller: widget.controller,
      key: key,
      title: const Text('General Information'),
      maintainState: true,
      onExpansionChanged: (expanded) async {
        if (expanded) {
          await key.currentContext.ensureVisibility();
        }
      },
      child: Column(
        children: [
          Text('To start selling, all you need is a name and a price.',
              style: smallTextStyle!.copyWith(color: manatee)),
          space,
          DropdownButtonFormField<ProductStatus>(
            value: status,
            style: context.bodyMedium,
            decoration: InputDecoration(
              labelText: 'Status',
              labelStyle: context.bodyMedium?.copyWith(color: manatee),
              enabledBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: Colors.grey),
              ),
              filled: true,
              fillColor: Theme.of(context).scaffoldBackgroundColor,
            ),
            items: ProductStatus.values
                .map((e) => DropdownMenuItem<ProductStatus>(
                      value: e,
                      child: Text(e.name.capitalize),
                    ))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => status = val);
              }
            },
          ),
          space,
          LabeledTextField(
            label: 'Title',
            hintText: 'Winter Jacket',
            controller: titleCtrl,
            onSaved: (title) {
              final cleanTitle = titleCtrl.text.trim().replaceAll(RegExp(r'\s+'), ' ');
              final cleanHandle = handleCtrl.text
                  .trim()
                  .toLowerCase()
                  .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
                  .replaceAll(RegExp(r'^-+|-+$'), '');
              widget.onSaved?.call(Product(
                title: cleanTitle,
                subtitle: subtitleCtrl.text.trim().isEmpty ? null : subtitleCtrl.text.trim(),
                handle: cleanHandle.isEmpty ? null : cleanHandle,
                material: materialCtrl.text.trim().isEmpty ? null : materialCtrl.text.trim(),
                description:
                    descriptionCtrl.text.trim().isEmpty ? null : descriptionCtrl.text.trim(),
                discountable: discountable,
                status: status,
                id: '',
                isGiftcard: false,
              ));
            },
            required: true,
            validator: (value) {
              if (value != null && value.isEmpty) {
                return 'Title is required';
              }
              return null;
            },
          ),
          LabeledTextField(
              label: 'Subtitle',
              hintText: 'Warm and cozy...',
              controller: subtitleCtrl),
          Text(
              'Give your product a short and clear title.\n50-60 characters is the recommended length for search engines.',
              style: smallTextStyle.copyWith(color: manatee)),
          space,
          LabeledTextField(
              label: 'Handle',
              hintText: '/winter-jacket',
              controller: handleCtrl),
          LabeledTextField(
              label: 'Material',
              hintText: '100% cotton',
              controller: materialCtrl),
          LabeledTextField(
            label: 'Description',
            hintText: 'A warm and cozy jacket...',
            minLines: 4,
            maxLines: null,
            controller: descriptionCtrl,
            textInputAction: TextInputAction.done,
          ),
          Text(
              'Give your product a short and clear description.\n120-160 characters is the recommended length for search engines.',
              style: smallTextStyle.copyWith(color: manatee)),
          space,
          SwitchListTile.adaptive(
            value: discountable,
            activeColor: Theme.of(context).platform == TargetPlatform.iOS
                ? ColorManager.primary
                : null,
            onChanged: (val) {
              setState(() => discountable = val);
            },
            contentPadding: EdgeInsets.zero,
            title: Text('Discountable', style: largeTextStyle),
            subtitle: Text(
                'When unchecked promotions will not be applied to this product.',
                style: smallTextStyle.copyWith(color: manatee)),
          ),
        ],
      ),
    );
  }
}
