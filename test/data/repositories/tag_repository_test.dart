import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:se_controle_ai/core/network/api_client.dart';
import 'package:se_controle_ai/core/network/dio_factory.dart';
import 'package:se_controle_ai/data/repositories/tag_repository.dart';

import '../../fixtures/tag_fixture.dart';

/// Os testes de controller e de tela de tags usam o repositório **mockado**,
/// então nenhum deles prova o que sai pela rede. É isto que este arquivo
/// guarda: a query do mês e o corpo de criar e editar, com o limite
/// (`docs/specs/06-tags.md`, TAG-18 a TAG-21).
///
/// Mesmo arranjo do `income_repository_test`: `ApiClient` real sobre um Dio
/// cujo adapter é mockado, e a rede nunca é tocada.
class MockHttpClientAdapter extends Mock implements HttpClientAdapter {}

ResponseBody _json(Object? body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

({TagRepository repository, MockHttpClientAdapter adapter}) _repoQueResponde(
  Object? body,
  int status,
) {
  final adapter = MockHttpClientAdapter();
  when(() => adapter.fetch(any(), any(), any()))
      .thenAnswer((_) async => _json(body, status));

  final dio = buildDio();
  dio.httpClientAdapter = adapter;
  return (repository: HttpTagRepository(ApiClient(dio)), adapter: adapter);
}

RequestOptions _ultimaRequisicao(MockHttpClientAdapter adapter) =>
    verify(() => adapter.fetch(captureAny(), any(), any())).captured.last
        as RequestOptions;

void main() {
  setUpAll(() => registerFallbackValue(RequestOptions()));

  group('list', () {
    test('com o mês, manda ?month e lê o limite e o gasto', () async {
      final (repository: repository, adapter: adapter) = _repoQueResponde([
        tagComLimiteJson,
      ], 200);

      final result = await repository.list(month: '2026-10');

      final request = _ultimaRequisicao(adapter);
      expect(request.method, 'GET');
      expect(request.path, '/tags');
      expect(request.queryParameters, {'month': '2026-10'});

      final tag = result.tryGetSuccess()!.single;
      expect(tag.spendingLimitCents, 150000);
      expect(tag.spendingAlertPercent, 80);
      expect(tag.spentCents, 132000);
    });

    // O seletor de tag do formulário de gasto não manda mês, e o backend
    // devolve o gasto nulo.
    test('sem o mês, não manda query e o gasto vem nulo', () async {
      final (repository: repository, adapter: adapter) = _repoQueResponde(
        tagListJson,
        200,
      );

      final result = await repository.list();

      expect(_ultimaRequisicao(adapter).queryParameters, isEmpty);
      expect(
        result.tryGetSuccess()!.map((tag) => tag.spentCents),
        everyElement(isNull),
      );
    });
  });

  group('create', () {
    // TAG-18: o normal é tag sem limite.
    test('sem limite, manda os dois campos nulos', () async {
      final (repository: repository, adapter: adapter) = _repoQueResponde(
        tagCriadaJson,
        201,
      );

      await repository.create(name: 'Mercado', color: '#66BB6A');

      final request = _ultimaRequisicao(adapter);
      expect(request.method, 'POST');
      expect(request.path, '/tags');
      expect(request.data, {
        'name': 'Mercado',
        'color': '#66BB6A',
        'spendingLimitCents': null,
        'spendingAlertPercent': null,
      });
      expect(request.queryParameters, isEmpty);
    });

    test('com limite e mês, manda os dois e o ?month', () async {
      final (repository: repository, adapter: adapter) = _repoQueResponde(
        tagCriadaJson,
        201,
      );

      await repository.create(
        name: 'Mercado',
        color: '#66BB6A',
        spendingLimitCents: 80000,
        spendingAlertPercent: 90,
        month: '2026-10',
      );

      final request = _ultimaRequisicao(adapter);
      expect(request.data, {
        'name': 'Mercado',
        'color': '#66BB6A',
        'spendingLimitCents': 80000,
        'spendingAlertPercent': 90,
      });
      expect(request.queryParameters, {'month': '2026-10'});
    });
  });

  group('update', () {
    // Substituição: `null` no limite é "sem limite", e precisa ir no corpo —
    // sem o campo, o backend responde 400.
    test('manda os quatro campos, null inclusive', () async {
      final (repository: repository, adapter: adapter) = _repoQueResponde(
        tagListJson.first,
        200,
      );

      await repository.update(
        'abc',
        name: 'Casa',
        color: '#4CAF50',
        spendingLimitCents: null,
        spendingAlertPercent: null,
        month: '2026-10',
      );

      final request = _ultimaRequisicao(adapter);
      expect(request.method, 'POST');
      expect(request.path, '/tags/abc');
      expect(request.data, {
        'name': 'Casa',
        'color': '#4CAF50',
        'spendingLimitCents': null,
        'spendingAlertPercent': null,
      });
      expect(request.queryParameters, {'month': '2026-10'});
    });

    test('lê a tag do 200 com o limite novo', () async {
      final (repository: repository, adapter: _) = _repoQueResponde(
        tagComLimiteJson,
        200,
      );

      final result = await repository.update(
        tagComLimiteJson['id'] as String,
        name: 'Moradia',
        color: '#4CAF50',
        spendingLimitCents: 150000,
        spendingAlertPercent: 80,
      );

      expect(result.tryGetSuccess()!.spendingLimitCents, 150000);
    });
  });
}
