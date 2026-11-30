import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:multiple_result/multiple_result.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:se_controle_ai/core/errors/failure.dart';
import 'package:se_controle_ai/core/shared/view_state.dart';
import 'package:se_controle_ai/data/models/tag_model.dart';
import 'package:se_controle_ai/data/services/selected_month_service.dart';
import 'package:se_controle_ai/features/tags/controller/tag_list_controller.dart';

import '../../fixtures/mocks.dart';
import '../../fixtures/tag_fixture.dart';

/// A criação sem refresh, no nível do controller.
///
/// Sem widget: o que está em jogo é a lista que o `POST` deixa em memória, e um
/// teste de tela faria a mesma pergunta passando por diálogo, FAB e navegação.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockTagRepository repository;
  late MockNavigationService nav;
  late SelectedMonthService month;
  late TagListController controller;

  /// As tags do estado carregado. Estoura se a tela não estiver em [Loaded] —
  /// que é o que se quer, porque aí a asserção seguinte não teria sentido.
  List<TagModel> carregadas() =>
      (controller.state.value as Loaded<List<TagModel>>).data;

  setUp(() async {
    repository = MockTagRepository();
    nav = navigationServiceMock();
    stubTagList(repository);
    stubTagCreate(repository);
    stubTagDelete(repository);
    stubTagUpdate(repository);
    month = SelectedMonthService();

    controller = TagListController(
      repository: repository,
      nav: nav,
      selectedMonth: month,
    );
    // O `onInit` do BaseController dispara o primeiro `GET` no construtor, e
    // ele precisa terminar antes de a criação ter uma lista onde entrar.
    await controller.refresh();
    // O `GET` da abertura já aconteceu; daqui para a frente não deve haver
    // outro.
    clearInteractions(repository);
  });

  tearDown(() {
    controller.dispose();
    month.dispose();
  });

  /// Cria como a tela cria. A cor entra sempre: virou obrigatória (TAG-02), e
  /// sem ela o `create` sai antes de chamar o repositório.
  Future<void> criar(String nome, {String cor = '#66BB6A'}) async {
    controller.form.control('title').updateValue(nome);
    controller.setColorSelected = cor;
    await controller.create();
  }

  test('a tag criada entra na lista sem um novo GET', () async {
    await criar('Mercado');

    expect(carregadas().map((tag) => tag.name), contains('Mercado'));
    expect(
      carregadas().firstWhere((tag) => tag.name == 'Mercado').id,
      criadaTagId,
    );
    verifyNever(() => repository.list(month: any(named: 'month')));
  });

  // A ordem é a do `compareTo`: a tag criada não fica no topo nem no fim.
  test('entra na posição alfabética', () async {
    stubTagCreate(
      repository,
      result: Success(TagModel.fromJson({...tagCriadaJson, 'name': 'Aluguel'})),
    );

    await criar('Aluguel');

    expect(carregadas().map((tag) => tag.name), [
      'Aluguel',
      'Moradia',
      'Outros',
      'Transporte',
    ]);
  });

  // O diálogo se fecha sozinho no sucesso: quem confirmou já viu a tag entrar
  // na lista atrás, e deixar a folha aberta pediria um segundo toque para dizer
  // a mesma coisa. Fecha com a tag como resultado, que é como o formulário de
  // gasto fica sabendo qual selecionar.
  test('fecha o diálogo devolvendo a tag criada', () async {
    await criar('Mercado');

    final devolvida =
        verify(() => nav.pop<TagModel>(captureAny())).captured.single
            as TagModel;
    expect(devolvida.id, criadaTagId);
  });

  test('criação recusada fecha o diálogo sem tag', () async {
    stubTagCreate(
      repository,
      result: const Error(
        ConflictFailure(message: 'Já existe uma tag chamada "Moradia"'),
      ),
    );

    await criar('Moradia');

    verify(() => nav.pop()).called(1);
    verifyNever(() => nav.pop<TagModel>(any()));
  });

  // Quem chama `clearText` é o `initState` do diálogo, não o `create` — o
  // formulário é zerado na abertura, e não no fechamento. Assim o estado está
  // certo qualquer que tenha sido o desfecho anterior: criou, cancelou ou saiu
  // pelo botão de voltar do sistema.
  group('clearText', () {
    test('limpa o campo para a próxima tag', () {
      // Sem isto, reabrir o diálogo traz o nome da tag anterior escrito — e
      // confirmar sem prestar atenção daria 409 (TAG-01).
      controller.form.control('title').updateValue('Mercado');

      controller.clearText();

      expect(controller.form.control('title').value, isNull);
    });

    test('o campo limpo não fica marcado como inválido', () {
      // `reset()` e não `updateValue(null)`: o segundo zera o valor mas mantém
      // o controle *touched*, e aí o `required` dispara na hora — a pessoa
      // reabre o diálogo e vê "campo obrigatório" em vermelho sem ter digitado
      // nada.
      controller.form.control('title').markAsTouched();

      controller.clearText();

      expect(controller.form.control('title').touched, isFalse);
    });

    // Limpar era só do texto: o sinal da cor ficava com o hex da tag anterior,
    // e reabrir o diálogo mostrava um círculo já marcado.
    test('leva a cor embora, não só o nome', () {
      controller.setColorSelected = '#EF5350';

      controller.clearText();

      expect(controller.getColorSelected.value, isNull);
    });
  });

  // TAG-17: criar com o nome de uma arquivada ressuscita aquela tag, então o
  // `POST` pode devolver uma linha que a lista já conhece.
  //
  // A escolha é inserir assim mesmo, sem checar id: a lista local recebe o que
  // o servidor devolveu, e ponto. Uma linha repetida só aparece com a lista
  // desatualizada — a tag foi arquivada em outra sessão e esta tela ainda a
  // mostra — e some no `GET` seguinte, sem sujar nada no servidor.
  test('a ressuscitada entra na lista, como qualquer outra', () async {
    stubTagCreate(
      repository,
      result: Success(
        TagModel.fromJson({
          ...tagCriadaJson,
          'id': moradiaTagId,
          'name': 'moradia',
          'usageCount': 3,
          'restored': true,
        }),
      ),
    );

    await criar('moradia');

    expect(carregadas().map((tag) => tag.name), contains('moradia'));
    expect(
      carregadas().firstWhere((tag) => tag.name == 'moradia').usageCount,
      3,
    );
    verifyNever(() => repository.list(month: any(named: 'month')));
  });

  // O formulário de gasto cria tag por este controller, e ele nasce na hora do
  // toque — com o `GET` da lista ainda a caminho. A criação vai assim mesmo, e
  // só a lista, que ninguém está vendo, fica para o `GET` trazer.
  test('sem lista carregada, cria e devolve a tag', () async {
    final nuncaVolta = Completer<void>();
    stubTagList(repository, pendenteAte: nuncaVolta.future);
    final emAberto = TagListController(
      repository: repository,
      nav: nav,
      selectedMonth: month,
    );
    addTearDown(emAberto.dispose);
    emAberto.form.control('title').updateValue('Mercado');
    emAberto.setColorSelected = '#66BB6A';

    await emAberto.create();

    expect(emAberto.state.value, isA<Loading<List<TagModel>>>());
    verify(
      () => repository.create(
        name: 'Mercado',
        color: '#66BB6A',
        month: month.month.value,
      ),
    ).called(1);
    verify(() => nav.pop<TagModel>(any())).called(1);
  });

  // TAG-08: excluir tem dois desfechos — sem uso apaga, em uso arquiva. A tela
  // só lista ativas, então nos dois casos a linha sai daqui.
  group('delete', () {
    final moradia = TagModel.fromJson(tagListJson.first);

    test('tira a linha da lista sem um novo GET', () async {
      await controller.delete(moradia);

      expect(carregadas().map((tag) => tag.name), ['Outros', 'Transporte']);
      verifyNever(() => repository.list(month: any(named: 'month')));
    });

    // O predicado errado — `(tag) => tag.id == tag.id`, com o parâmetro
    // sombreando o de fora — compara cada item consigo mesmo e é sempre
    // verdadeiro: a lista inteira ia embora junto.
    test('tira só a que foi apontada', () async {
      await controller.delete(moradia);

      expect(carregadas(), hasLength(2));
    });

    // Mutar a lista de dentro do `Loaded` deixaria o sinal com o mesmo objeto,
    // e sem objeto novo o `SignalBuilder` não repinta: a tag sumia da memória e
    // continuava na tela.
    test(
      'publica um estado novo, e não a mesma lista mexida por dentro',
      () async {
        final antes = controller.state.value;

        await controller.delete(moradia);

        expect(controller.state.value, isNot(same(antes)));
        expect((antes as Loaded<List<TagModel>>).data, hasLength(3));
      },
    );

    test('arquivada também sai da lista', () async {
      stubTagDelete(repository, archived: true);

      await controller.delete(moradia);

      expect(carregadas().map((tag) => tag.name), isNot(contains('Moradia')));
    });

    test('falha não mexe na lista', () async {
      stubTagDelete(
        repository,
        result: const Error(NetworkFailure(message: 'Sem conexão.')),
      );

      await controller.delete(moradia);

      expect(carregadas(), hasLength(3));
    });

    test('fecha a confirmação', () async {
      await controller.delete(moradia);

      verify(() => nav.pop()).called(1);
    });
  });

  // A edição devolve a tag pronta, como a criação. Sem isso a tela teria que
  // pedir a lista de novo só para ver um nome trocado.
  group('update', () {
    final moradia = TagModel.fromJson(tagListJson.first);

    /// Edita como a tela edita: `update` lê nome e cor do mesmo formulário que
    /// a criação usa, então o teste preenche o formulário em vez de passar os
    /// campos como argumento. Só o `id` viaja por parâmetro.
    Future<void> editar(
      String id, {
      required String nome,
      String cor = '#4CAF50',
    }) async {
      controller.form.control('title').updateValue(nome);
      controller.setColorSelected = cor;
      await controller.update(id);
    }

    test('troca a linha sem um novo GET', () async {
      await editar(moradia.id, nome: 'Casa', cor: '#4CAF50');

      expect(carregadas().map((tag) => tag.name), isNot(contains('Moradia')));
      expect(carregadas().map((tag) => tag.name), contains('Casa'));
      expect(carregadas(), hasLength(3));
      verifyNever(() => repository.list(month: any(named: 'month')));
    });

    // Espelha o mesmo teste do `delete`. O `update` publicava `current.data`
    // direto, então o `[]=` e o `sort` reescreviam a lista do estado anterior.
    test(
      'publica um estado novo, e não a mesma lista mexida por dentro',
      () async {
        final antes = controller.state.value as Loaded<List<TagModel>>;
        final listaAntiga = antes.data;

        await editar(moradia.id, nome: 'Zebra');

        expect(controller.state.value, isNot(same(antes)));
        expect(listaAntiga.map((tag) => tag.name), [
          'Moradia',
          'Outros',
          'Transporte',
        ]);
      },
    );

    // Renomear muda o lugar na lista: `update` reordena depois de substituir,
    // como a criação faz. "Moradia" vira "Zebra" e a linha vai para o fim, em
    // vez de ficar onde estava.
    test('reordena depois de renomear', () async {
      await editar(moradia.id, nome: 'Zebra');

      expect(carregadas().map((tag) => tag.name), [
        'Outros',
        'Transporte',
        'Zebra',
      ]);
    });

    // Editar rótulo não mexe em quantos lançamentos usam a tag, e a linha
    // precisa do número para avisar que excluir vai arquivar (TAG-08).
    test('mantém o usageCount que voltou do servidor', () async {
      await editar(moradia.id, nome: 'Casa');

      final casa = carregadas().firstWhere((tag) => tag.name == 'Casa');
      expect(casa.usageCount, 3);
      expect(casa.color, '#4CAF50');
    });

    test('falha não mexe na lista', () async {
      stubTagUpdate(
        repository,
        result: const Error(ConflictFailure(message: 'Já existe.')),
      );

      await editar(moradia.id, nome: 'Outros');

      expect(carregadas().map((tag) => tag.name), contains('Moradia'));
    });
  });

  // TAG-21: a lista é a do mês selecionado, porque o gasto de cada tag é o
  // daquela competência.
  group('competência', () {
    test('busca a lista do mês selecionado', () async {
      await controller.refresh();

      verify(() => repository.list(month: month.month.value)).called(1);
    });

    test('trocar o mês busca de novo, no mês novo', () async {
      month.goToNext();
      await Future<void>.delayed(Duration.zero);

      verify(() => repository.list(month: month.month.value)).called(1);
    });

    // Sem o cleanup do efeito, a inscrição viveria a sessão inteira, buscando
    // com a tela fechada.
    test('depois do dispose, trocar o mês não busca mais', () async {
      final outroMes = SelectedMonthService();
      addTearDown(outroMes.dispose);
      final fechado = TagListController(
        repository: repository,
        nav: nav,
        selectedMonth: outroMes,
      );
      await fechado.refresh();
      fechado.dispose();
      clearInteractions(repository);

      outroMes.goToNext();
      await Future<void>.delayed(Duration.zero);

      verifyNever(() => repository.list(month: any(named: 'month')));
    });

    test('a edição manda o mês selecionado', () async {
      controller.loadTag(TagModel.fromJson(tagListJson.first));

      await controller.update(moradiaTagId);

      verify(
        () => repository.update(
          moradiaTagId,
          name: 'Moradia',
          color: '#4CAF50',
          spendingLimitCents: null,
          spendingAlertPercent: null,
          month: month.month.value,
        ),
      ).called(1);
    });
  });

  // TAG-18 e TAG-20. O interruptor liga e desliga os dois campos, e campo
  // desligado não conta na validação nem vai no corpo.
  group('limite de gasto', () {
    final comLimite = TagModel.fromJson(tagComLimiteJson);

    AbstractControl<Object?> limite() =>
        controller.form.control('spendingLimitCents');
    AbstractControl<Object?> alerta() =>
        controller.form.control('spendingAlertPercent');

    setUp(() => controller.clearText());

    test('nasce desligado, e o nome sozinho deixa o form válido', () {
      controller.form.control('title').updateValue('Mercado');

      expect(controller.hasLimit.value, isFalse);
      expect(limite().disabled, isTrue);
      expect(alerta().disabled, isTrue);
      expect(controller.form.valid, isTrue);
    });

    test('ligado, exige o limite e sugere o alerta em 80%', () {
      controller.form.control('title').updateValue('Mercado');

      controller.setHasLimit = true;

      expect(limite().enabled, isTrue);
      expect(alerta().value, TagListController.defaultAlertPercent);
      expect(controller.form.valid, isFalse);

      limite().updateValue(50000);
      expect(controller.form.valid, isTrue);
    });

    test('alerta fora de 1% a 99% deixa o form inválido', () {
      controller.setHasLimit = true;

      alerta().updateValue(100);

      expect(alerta().invalid, isTrue);
    });

    test('cria com o limite e o alerta', () async {
      controller.setHasLimit = true;
      limite().updateValue(50000);

      await criar('Lazer');

      verify(
        () => repository.create(
          name: 'Lazer',
          color: '#66BB6A',
          spendingLimitCents: 50000,
          spendingAlertPercent: 80,
          month: month.month.value,
        ),
      ).called(1);
    });

    // Limite sem alerta é válido: avisa só ao passar (TAG-20).
    test('alerta apagado vai nulo, e o limite vai sozinho', () async {
      controller.setHasLimit = true;
      limite().updateValue(50000);
      alerta().updateValue(null);

      await criar('Lazer');

      verify(
        () => repository.create(
          name: 'Lazer',
          color: '#66BB6A',
          spendingLimitCents: 50000,
          spendingAlertPercent: null,
          month: any(named: 'month'),
        ),
      ).called(1);
    });

    // O valor digitado fica no campo desligado, para voltar se religarem — mas
    // não vai no corpo.
    test('desligar depois de digitar manda os dois nulos', () async {
      controller.setHasLimit = true;
      limite().updateValue(50000);
      controller.setHasLimit = false;

      await criar('Lazer');

      verify(
        () => repository.create(
          name: 'Lazer',
          color: '#66BB6A',
          spendingLimitCents: null,
          spendingAlertPercent: null,
          month: any(named: 'month'),
        ),
      ).called(1);
    });

    test('abrir a edição de uma tag com limite liga e preenche', () {
      controller.loadTag(comLimite);

      expect(controller.hasLimit.value, isTrue);
      expect(limite().enabled, isTrue);
      expect(limite().value, 150000);
      expect(alerta().value, 80);
    });

    test('tag com limite e sem alerta abre com o alerta vazio', () {
      controller.loadTag(
        TagModel.fromJson({...tagComLimiteJson, 'spendingAlertPercent': null}),
      );

      expect(alerta().value, isNull);
    });

    test('abrir a edição de uma tag sem limite deixa desligado', () {
      controller.loadTag(TagModel.fromJson(tagListJson.first));

      expect(controller.hasLimit.value, isFalse);
      expect(limite().disabled, isTrue);
      expect(alerta().value, TagListController.defaultAlertPercent);
    });

    // O diálogo chama `clearText` ao abrir para criar: o limite da tag editada
    // antes não pode vir junto.
    test('clearText desliga o limite e volta o alerta sugerido', () {
      controller.loadTag(comLimite);

      controller.clearText();

      expect(controller.hasLimit.value, isFalse);
      expect(limite().value, isNull);
      expect(limite().disabled, isTrue);
      expect(alerta().value, TagListController.defaultAlertPercent);
    });

    test('a edição troca o limite', () async {
      controller.loadTag(comLimite);
      limite().updateValue(200000);

      await controller.update(comLimite.id);

      verify(
        () => repository.update(
          comLimite.id,
          name: 'Moradia',
          color: '#4CAF50',
          spendingLimitCents: 200000,
          spendingAlertPercent: 80,
          month: any(named: 'month'),
        ),
      ).called(1);
    });

    // Substituição: desligar o interruptor na edição é como se tira o limite.
    test('a edição com o interruptor desligado tira o limite', () async {
      controller.loadTag(comLimite);
      controller.setHasLimit = false;

      await controller.update(comLimite.id);

      verify(
        () => repository.update(
          comLimite.id,
          name: 'Moradia',
          color: '#4CAF50',
          spendingLimitCents: null,
          spendingAlertPercent: null,
          month: any(named: 'month'),
        ),
      ).called(1);
    });
  });
}
