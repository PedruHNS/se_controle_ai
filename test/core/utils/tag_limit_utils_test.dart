import 'package:flutter_test/flutter_test.dart';
import 'package:se_controle_ai/core/utils/tag_limit_utils.dart';

void main() {
  // Limite de R$ 500,00 com alerta em 80%: o alerta começa em R$ 400,00.
  TagLimitStatus status(int spentCents, {int? alertPercent = 80}) =>
      TagLimitUtils.status(
        spentCents: spentCents,
        limitCents: 50000,
        alertPercent: alertPercent,
      );

  group('status', () {
    test('abaixo do alerta', () {
      expect(status(0), TagLimitStatus.under);
      expect(status(39999), TagLimitStatus.under);
    });

    // Conta inteira, sem divisão: 79,998% não arredonda para 80%.
    test('o alerta começa exatamente no percentual', () {
      expect(status(40000), TagLimitStatus.near);
      expect(status(49999), TagLimitStatus.near);
    });

    // Chegar ao limite já é o aviso de "passou": é por isso que o backend
    // deixa 100% fora do alerta (TAG-20).
    test('chegar ao limite ou passar dele', () {
      expect(status(50000), TagLimitStatus.over);
      expect(status(80000), TagLimitStatus.over);
    });

    test('sem alerta, só avisa no limite', () {
      expect(status(49999, alertPercent: null), TagLimitStatus.under);
      expect(status(50000, alertPercent: null), TagLimitStatus.over);
    });
  });

  group('progress', () {
    test('é a fração do limite', () {
      expect(
        TagLimitUtils.progress(spentCents: 12500, limitCents: 50000),
        0.25,
      );
    });

    // Quem diz "passou" é a cor, e não uma barra maior que o trilho.
    test('passou do limite, a barra fica cheia', () {
      expect(TagLimitUtils.progress(spentCents: 80000, limitCents: 50000), 1);
    });
  });
}
