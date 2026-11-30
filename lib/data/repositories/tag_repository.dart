import 'package:multiple_result/multiple_result.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/failure.dart';
import '../../core/errors/serialization_failure.dart';
import '../../core/network/api_client.dart';
import '../models/tag_model.dart';

/// As quatro operações de `/tags`.
///
/// Como o cartão, a tag não tem vigência nem histórico: renomear muda o rótulo
/// em todo o passado, e isso é intencional (TAG-03). Por isso aqui não existe o
/// par reajuste/correção que os ganhos têm.
/// O que a exclusão fez: `true` quando a tag foi arquivada por estar em uso,
/// `false` quando foi apagada de verdade. A tela diz coisas diferentes para
/// cada caso, e sem isto teria que adivinhar comparando listas.
typedef TagDeleteOutcome = ({bool archived});

abstract interface class TagRepository {
  /// Com [month], cada tag vem com o `spentCents` daquela competência
  /// (TAG-21). Sem ele o gasto vem nulo — é o que o seletor de tag do
  /// formulário de gasto pede.
  Future<Result<List<TagModel>, Failure>> list({String? month});

  /// O limite e o alerta são opcionais: o normal é tag sem limite (TAG-18).
  Future<Result<TagModel, Failure>> create({
    required String name,
    required String color,
    int? spendingLimitCents,
    int? spendingAlertPercent,
    String? month,
  });

  /// Substitui a tag inteira: o limite e o alerta vêm sempre, e `null` neles é
  /// "sem limite", não "não mexe" (TAG-18). Por isso são `required` mesmo
  /// anuláveis — quem esquecesse de passar apagaria o limite sem querer.
  Future<Result<TagModel, Failure>> update(
    String id, {
    required String name,
    required String color,
    required int? spendingLimitCents,
    required int? spendingAlertPercent,
    String? month,
  });

  Future<Result<TagDeleteOutcome, Failure>> delete(String id);
}

class HttpTagRepository implements TagRepository {
  const HttpTagRepository(this._api);

  final ApiClient _api;

  @override
  Future<Result<List<TagModel>, Failure>> list({String? month}) async {
    try {
      final response = await _api.get(
        '/tags',
        queryParameters: {'month': month},
      );
      return Success(Decode.listOf(response.data, TagModel.fromJson));
    } on AppException catch (exception) {
      return Error(Failure.fromException(exception));
    } catch (error, stackTrace) {
      return Error(serializationFailure(error, stackTrace));
    }
  }

  @override
  Future<Result<TagModel, Failure>> create({
    required String name,
    required String color,
    int? spendingLimitCents,
    int? spendingAlertPercent,
    String? month,
  }) async {
    try {
      final response = await _api.post(
        '/tags',
        data: {
          'name': name,
          'color': color,
          'spendingLimitCents': spendingLimitCents,
          'spendingAlertPercent': spendingAlertPercent,
        },
        queryParameters: {'month': month},
      );
      // O `201` traz a tag pronta. O `restored` também vem no corpo e é
      // ignorado aqui: nenhuma tela distingue "criada" de "restaurada" ainda, e
      // o que ela precisaria dizer não muda o que a lista mostra.
      return Success(TagModel.fromJson(Decode.object(response.data)));
    } on AppException catch (exception) {
      return Error(Failure.fromException(exception));
    } catch (error, stackTrace) {
      return Error(serializationFailure(error, stackTrace));
    }
  }

  @override
  Future<Result<TagModel, Failure>> update(
    String id, {
    required String name,
    required String color,
    required int? spendingLimitCents,
    required int? spendingAlertPercent,
    String? month,
  }) async {
    try {
      final response = await _api.post(
        '/tags/$id',
        data: {
          'name': name,
          'color': color,
          'spendingLimitCents': spendingLimitCents,
          'spendingAlertPercent': spendingAlertPercent,
        },
        queryParameters: {'month': month},
      );
      // O `200` traz a tag pronta, com o `usageCount` de verdade — é ela que
      // substitui a linha da lista, sem um novo `GET`.
      return Success(TagModel.fromJson(Decode.object(response.data)));
    } on AppException catch (exception) {
      return Error(Failure.fromException(exception));
    } catch (error, stackTrace) {
      return Error(serializationFailure(error, stackTrace));
    }
  }

  @override
  Future<Result<TagDeleteOutcome, Failure>> delete(String id) async {
    try {
      final response = await _api.delete('/tags/$id');
      final archived = Decode.object(response.data)['archived'] as bool;
      return Success((archived: archived));
    } on AppException catch (exception) {
      return Error(Failure.fromException(exception));
    } catch (error, stackTrace) {
      return Error(serializationFailure(error, stackTrace));
    }
  }
}
