import 'package:flutter/material.dart';

import '../theme.dart';

class CarFormResult {
  final String type;
  final String number;
  const CarFormResult(this.type, this.number);
}

/// 차량 추가 / 수정 바텀시트
Future<CarFormResult?> showCarForm(BuildContext context,
    {String? initialType, String? initialNumber}) {
  return showModalBottomSheet<CarFormResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        _CarForm(initialType: initialType, initialNumber: initialNumber),
  );
}

class _CarForm extends StatefulWidget {
  const _CarForm({this.initialType, this.initialNumber});
  final String? initialType;
  final String? initialNumber;

  @override
  State<_CarForm> createState() => _CarFormState();
}

class _CarFormState extends State<_CarForm> {
  static const _typeSuggestions = ['승용차', 'SUV', '경차', '전기차', '승합차'];

  late final _typeCtrl = TextEditingController(text: widget.initialType ?? '');
  late final _numberCtrl =
      TextEditingController(text: widget.initialNumber ?? '');
  String? _error;

  bool get _isEdit => widget.initialNumber != null;

  @override
  void dispose() {
    _typeCtrl.dispose();
    _numberCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final number = _numberCtrl.text.trim();
    if (number.isEmpty) {
      setState(() => _error = '차량 번호를 입력해 주세요');
      return;
    }
    final type = _typeCtrl.text.trim().isEmpty ? '차량' : _typeCtrl.text.trim();
    Navigator.of(context).pop(CarFormResult(type, number));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(_isEdit ? '차량 정보 수정' : '차량 추가',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 20),
          TextField(
            controller: _typeCtrl,
            textInputAction: TextInputAction.next,
            decoration: fieldDecoration(context,
                hint: '차량 종류 (예: SUV)', icon: Icons.category_outlined),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in _typeSuggestions)
                ActionChip(
                  label: Text(t),
                  onPressed: () => setState(() => _typeCtrl.text = t),
                  side: BorderSide(color: AppColors.border(context)),
                  backgroundColor: AppColors.card(context),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _numberCtrl,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: fieldDecoration(context,
                    hint: '차량 번호 (예: 12가 3456)', icon: Icons.pin_outlined)
                .copyWith(errorText: _error),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.selected,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(_isEdit ? '수정 완료' : '추가하기',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }
}
