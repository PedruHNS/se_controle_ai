/// Onde o gasto de uma tag está em relação ao limite dela (TAG-18 a TAG-20).
enum TagLimitStatus {
  /// Abaixo do alerta, ou sem alerta e abaixo do limite.
  under,

  /// Chegou ao percentual de alerta da tag, e ainda não ao limite.
  near,

  /// Chegou ao limite ou passou dele. O backend deixa 100% fora do alerta
  /// justamente porque chegar ao limite já é este aviso.
  over,
}

/// A conta do limite fica aqui, e não no `TagModel` (regra dos models): a lista
/// de tags pinta a barra com ela, e o formulário de gasto decide com ela se
/// pede confirmação antes de salvar.
abstract final class TagLimitUtils {
  /// Em centavos inteiros, sem divisão: `spent * 100 >= limit * percent` não
  /// arredonda, e 79,99% não vira 80%.
  static TagLimitStatus status({
    required int spentCents,
    required int limitCents,
    int? alertPercent,
  }) {
    if (spentCents >= limitCents) return TagLimitStatus.over;
    if (alertPercent != null && spentCents * 100 >= limitCents * alertPercent) {
      return TagLimitStatus.near;
    }
    return TagLimitStatus.under;
  }

  /// O quanto do limite já foi, de 0 a 1, para a barra. Passou do limite, a
  /// barra fica cheia — quem diz "passou" é a cor.
  static double progress({required int spentCents, required int limitCents}) =>
      (spentCents / limitCents).clamp(0, 1).toDouble();
}
