import 'package:reactive_forms/reactive_forms.dart';
import 'package:se_controle_ai/core/shared/mixin/message_mixin.dart';
import 'package:se_controle_ai/data/services/navigation_service.dart';
import 'package:signals/signals.dart';

import '../../../core/shared/view_state.dart';
import '../../../core/utils/base_controller.dart';
import '../../../data/models/tag_model.dart';
import '../../../data/repositories/tag_repository.dart';
import '../../../data/services/selected_month_service.dart';

class TagListController extends BaseController with MessageMixin {
  final TagRepository _repository;
  final NavigationService _nav;
  final SelectedMonthService _selectedMonth;
  TagListController({
    required this._repository,
    required this._nav,
    required this._selectedMonth,
  });

  static const defaultAlertPercent = 80;

  EffectCleanup? _watchingMonth;

  final _state = signal<ViewState<List<TagModel>>>(const Loading());
  ReadonlySignal<ViewState<List<TagModel>>> get state => _state;

  final _colorSelected = signal<String?>(null);
  ReadonlySignal<String?> get getColorSelected => _colorSelected;
  set setColorSelected(String? hex) => _colorSelected.value = hex;

  final _hasLimit = signal<bool>(false);
  ReadonlySignal<bool> get hasLimit => _hasLimit;
  set setHasLimit(bool value) {
    _hasLimit.value = value;
    _syncLimitFields();
  }

  // O limite e o alerta nascem desabilitados: tag sem limite é o normal
  // (TAG-18), e controle desabilitado não conta no `form.valid` nem entra no
  // `form.value` — é isso que faz o interruptor desligado mandar `null`.
  final form = FormGroup({
    'title': FormControl<String>(
      validators: [Validators.maxLength(200), Validators.required],
    ),
    'spendingLimitCents': FormControl<int>(
      validators: [Validators.required, Validators.min(1)],
      disabled: true,
    ),
    // Opcional: limite sem alerta avisa só ao passar (TAG-20).
    'spendingAlertPercent': FormControl<int>(
      value: defaultAlertPercent,
      validators: [Validators.min(1), Validators.max(99)],
      disabled: true,
    ),
  });

  @override
  void onInit() {
    super.onInit();

    _watchingMonth = effect(() {
      _selectedMonth.month.value;

      untracked(_load);
    });
  }

  @override
  void dispose() {
    _watchingMonth?.call();
    super.dispose();
    _state.dispose();
    _colorSelected.dispose();
    _hasLimit.dispose();
    form.dispose();
  }

  Future<void> _load() async {
    _state.value = const Loading();

    // O gasto de cada tag é o do mês selecionado (TAG-21), para a lista
    // comparar com o limite.
    final result = await _repository.list(month: _selectedMonth.month.value);

    result.when(
      (success) => _state.value = Loaded(success),
      (err) => _state.value = Failed(err),
    );
  }

  void clearText() {
    form.control('title').reset();
    form.control('spendingLimitCents').reset(disabled: true);
    form
        .control('spendingAlertPercent')
        .reset(value: defaultAlertPercent, disabled: true);
    _colorSelected.value = null;
    _hasLimit.value = false;
  }

  void loadTag(TagModel tag) {
    final limit = tag.spendingLimitCents;

    form.control('title').updateValue(tag.name);
    form.control('spendingLimitCents').updateValue(limit);
    // Tag sem limite abre com o alerta sugerido, para quando ligarem o
    // interruptor; com limite, o alerta é o que ela tem — nulo inclusive.
    form
        .control('spendingAlertPercent')
        .updateValue(
          limit == null ? defaultAlertPercent : tag.spendingAlertPercent,
        );
    _colorSelected.value = tag.color;
    _hasLimit.value = limit != null;
    _syncLimitFields();
  }

  void _syncLimitFields() {
    for (final name in ['spendingLimitCents', 'spendingAlertPercent']) {
      final control = form.control(name);
      _hasLimit.value ? control.markAsEnabled() : control.markAsDisabled();
    }
  }

  Future<void> refresh() => _load();

  Future<void> create() async {
    final color = _colorSelected.value;
    if (color == null) return toastError('Escolha uma cor para a tag.');

    final result = await _repository.create(
      name: form.control('title').value,
      color: color,
      spendingLimitCents: form.value['spendingLimitCents'] as int?,
      spendingAlertPercent: form.value['spendingAlertPercent'] as int?,
      month: _selectedMonth.month.value,
    );

    result.when(
      (tag) {
        final current = _state.value;
        if (current is Loaded<List<TagModel>>) {
          final newList = [...current.data, tag]
            ..sort((a, b) => a.name.compareTo(b.name));

          _state.value = Loaded(newList);
        }

        _nav.pop<TagModel>(tag);
        Future.delayed(
          Duration(milliseconds: 300),
          () => toastSucess('tag adicionada com sucesso.'),
        );
      },
      (err) {
        _nav.pop();
        Future.delayed(
          Duration(milliseconds: 300),
          () => toastError(err.message),
        );
      },
    );
  }

  Future<void> update(String id) async {
    final current = _state.value;
    if (current is! Loaded<List<TagModel>>) return;

    final color = _colorSelected.value;
    if (color == null) return toastError('Escolha uma cor para a tag.');

    // Com o interruptor desligado os dois vão nulos, e é assim que a edição
    // tira o limite (TAG-18).
    final result = await _repository.update(
      id,
      name: form.control('title').value,
      color: color,
      spendingLimitCents: form.value['spendingLimitCents'] as int?,
      spendingAlertPercent: form.value['spendingAlertPercent'] as int?,
      month: _selectedMonth.month.value,
    );

    result.when(
      (tag) {
        final index = current.data.indexWhere((item) => item.id == tag.id);
        if (index == -1) return;

        final newList = [...current.data];
        newList[index] = tag;
        newList.sort((a, b) => a.name.compareTo(b.name));

        _state.value = Loaded(newList);
      },
      (err) => Future.delayed(
        Duration(milliseconds: 300),
        () => toastError(err.message),
      ),
    );
    _nav.pop();
  }

  Future<void> delete(TagModel tag) async {
    final current = _state.value;
    if (current is! Loaded<List<TagModel>>) return;

    final result = await _repository.delete(tag.id);

    result.when(
      (outcome) {
        _state.value = Loaded(
          current.data.where((item) => item.id != tag.id).toList(),
        );

        Future.delayed(
          Duration(milliseconds: 300),
          () => toastSucess(
            outcome.archived
                ? '${tag.name} foi arquivada e continua nos lançamentos antigos.'
                : '${tag.name} foi excluída.',
          ),
        );
      },
      (err) => Future.delayed(
        Duration(milliseconds: 300),
        () => toastError(err.message),
      ),
    );
    _nav.pop();
  }
}
