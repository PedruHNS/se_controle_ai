// Resposta real de `/tags`, capturada do backend em Docker em 21/08/2026 —
// são as tags que a migration 005 criou a partir das categorias que já
// existiam.
const tagListJson = <Map<String, dynamic>>[
  {
    'id': '1519d248-272f-407c-9853-87fcfb7ff789',
    'name': 'Moradia',
    'color': '#4CAF50',
    'archived': false,
    'usageCount': 3,
  },
  {
    'id': '5fa6134c-35e7-4341-8db0-54f00256c8bc',
    'name': 'Outros',
    // Cinza neutro: era a tag sem cor da fixture, e é o valor que a migration
    // 010 deu a quem não tinha escolhido nenhuma.
    'color': '#78909C',
    'archived': false,
    'usageCount': 0,
  },
  {
    'id': '2aa154c8-9549-4ed4-bdd6-3254d91cca84',
    'name': 'Transporte',
    'color': '#42A5F5',
    'archived': false,
    'usageCount': 1,
  },
  // Aposentada: continua nos lançamentos antigos, fora das escolhas novas.
  {
    'id': '9c1f2e40-0f2a-4d61-9f6d-6d2f7a5b1c33',
    'name': 'Assinaturas',
    'color': '#8D6E63',
    'archived': true,
    'usageCount': 2,
  },
];

/// A tag arquivada da fixture.
const arquivadaTagId = '9c1f2e40-0f2a-4d61-9f6d-6d2f7a5b1c33';

/// A tag do aluguel — a que as fixtures de gasto usam.
const moradiaTagId = '1519d248-272f-407c-9853-87fcfb7ff789';

/// Uma segunda tag, para os testes que trocam a tag de um gasto.
const outraTagId = '2aa154c8-9549-4ed4-bdd6-3254d91cca84';

/// A resposta de `POST /tags`: a tag inteira, no formato de um item da lista,
/// mais o `restored`. Nasce com `usageCount: 0` — nenhum lançamento pode
/// apontar para ela ainda.
const tagCriadaJson = <String, dynamic>{
  'id': 'c4f8d1b6-5e0a-4c7f-9b32-8a1d6e40f275',
  'name': 'Mercado',
  'color': '#66BB6A',
  'archived': false,
  'usageCount': 0,
  'restored': false,
};

/// A tag que o `create` do mock devolve.
const criadaTagId = 'c4f8d1b6-5e0a-4c7f-9b32-8a1d6e40f275';

/// Um item de `GET /tags?month=2026-10` com limite (TAG-18 a TAG-21): R$ 1.320
/// gastos de R$ 1.500, com alerta em 80% — já passou do alerta, e ainda não
/// do limite.
const tagComLimiteJson = <String, dynamic>{
  'id': '1519d248-272f-407c-9853-87fcfb7ff789',
  'name': 'Moradia',
  'color': '#4CAF50',
  'archived': false,
  'usageCount': 12,
  'spendingLimitCents': 150000,
  'spendingAlertPercent': 80,
  'spentCents': 132000,
};
