// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Material, MaterialType;
import 'package:material_ui/material_ui.dart';

/// Ponte para os pacotes que ainda usam o Material do SDK — o
/// `reactive_forms`, o `skeletonizer`, o `fl_chart` e o `another_flushbar`.
///
/// O `material_ui` é uma cópia do Material, não um apelido: `Theme`,
/// `MaterialLocalizations` e `Material` dele são outras classes, e o widget
/// antigo não os enxerga. A `MaterialUiCompatibilityBridge` entrega o tema e as
/// traduções no formato antigo, e o `Material` transparente é o ancestral que o
/// `TextField` e o `DropdownButton` antigos exigem — sem ele, o campo do
/// `reactive_forms` quebra com "No Material widget found", com ponte ou sem.
///
/// A ponte só repassa `colorScheme`, `textTheme`, `visualDensity` e
/// `platform`. Os temas de componente do `AppTheme`, como o
/// `InputDecorationTheme`, não chegam ao widget antigo.
///
/// Temporário: quando o `reactive_forms` migrar para o `material_ui`, saem este
/// arquivo e os imports `legacy` dos campos.
class LegacyMaterialBridgeWidget extends StatelessWidget {
  const LegacyMaterialBridgeWidget({required this.child, super.key});

  /// No formato do `builder` do `MaterialApp`, e por ser tear-off estático
  /// cabe num `const MaterialApp(...)` — é o que os testes usam.
  static Widget builder(BuildContext context, Widget? child) =>
      LegacyMaterialBridgeWidget(child: child!);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // A própria ponte é `@Deprecated`: o pacote avisa que ela vai ser removida.
    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(
      child: legacy.Material(
        type: legacy.MaterialType.transparency,
        child: child,
      ),
    );
  }
}
